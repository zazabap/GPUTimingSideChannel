// Educational cache-timing demo (Flush+Reload-style measurement primitive).
//
// What information can be extracted (in principle)?
// - Any value that can be made to select a cache line (often a *byte* 0..255),
//   e.g., a secret character, a key byte, an index, a flag.
// - In real Spectre, the "victim" transiently computes such a value from a
//   protected secret and touches probe[value * stride]. The attacker then
//   times loads to recover 'value' (byte-by-byte).
//
// This program is intentionally SAFE: it does NOT implement speculative
// bounds-check bypass or read protected memory. Instead, it simulates the
// final step: encode a byte into the cache and recover it via timing.
//
// Safety note: This does NOT implement speculative bounds-check bypass or
// secret extraction. It only measures cache-hit vs cache-miss timings.

#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(__x86_64__) || defined(__i386__)
#include <x86intrin.h>
#define HAS_X86_TIMERS 1
#else
#define HAS_X86_TIMERS 0
#endif

static volatile uint8_t sink;

static inline uint64_t median_u64(uint64_t* a, size_t n) {
  // Simple in-place sort (n is small in this demo).
  for (size_t i = 0; i < n; i++) {
    for (size_t j = i + 1; j < n; j++) {
      if (a[j] < a[i]) {
        uint64_t t = a[i];
        a[i] = a[j];
        a[j] = t;
      }
    }
  }
  return a[n / 2];
}

#if HAS_X86_TIMERS
static inline uint64_t rdtscp_u64(void) {
  unsigned aux = 0;
  return __rdtscp(&aux);
}

static inline void clflush_ptr(const void* p) { _mm_clflush(p); }

static inline uint64_t timed_load_u8(const uint8_t* p) {
  // Serialize a bit to reduce noise.
  _mm_mfence();
  _mm_lfence();
  uint64_t t0 = rdtscp_u64();
  sink ^= *p;
  _mm_lfence();
  uint64_t t1 = rdtscp_u64();
  return t1 - t0;
}
#endif

#if HAS_X86_TIMERS
static inline void flush_probe(uint8_t* probe, size_t nslots, size_t stride) {
  for (size_t i = 0; i < nslots; i++) clflush_ptr(&probe[i * stride]);
  _mm_mfence();
}

// Simulated victim gadget: encode a byte by touching a byte-indexed cache line.
// In Spectre PoCs, the victim ends up executing something morally equivalent to
// this on a transient path, where `secret_byte` is derived from secret memory.
static inline void victim_encode_byte(uint8_t* probe, size_t stride,
                                      uint8_t secret_byte) {
  sink ^= probe[(size_t)secret_byte * stride];
}

// Attacker decoding: probe all lines once and increment per-line hit counters.
// Caller is expected to repeat: flush -> encode -> probe_once, then pick max.
static inline void attacker_probe_once(uint8_t* probe, size_t nslots,
                                       size_t stride, uint64_t threshold,
                                       uint32_t hits_count[256]) {
  // Probe in a pseudo-random permutation to reduce prefetch/stride effects.
  for (size_t i = 0; i < nslots; i++) {
    size_t mix_i = ((i * 167u) + 13u) & 255u;
    const uint8_t* p = &probe[mix_i * stride];
    uint64_t t = timed_load_u8(p);
    if (t < threshold) hits_count[mix_i]++;
  }
}

static inline uint8_t attacker_pick_best(const uint32_t hits_count[256],
                                         uint32_t* out_best_hits) {
  size_t best_i = 0;
  uint32_t best_hits = 0;
  for (size_t i = 0; i < 256; i++) {
    if (hits_count[i] > best_hits) {
      best_hits = hits_count[i];
      best_i = i;
    }
  }
  if (out_best_hits) *out_best_hits = best_hits;
  return (uint8_t)best_i;
}
#endif

int main(void) {
  if (!HAS_X86_TIMERS) {
    fprintf(stderr,
            "This demo currently supports x86/x86_64 only (needs rdtscp + "
            "clflush).\n");
    return 2;
  }

  // 256 * 4096 separates indices across pages/lines to reduce prefetch noise.
  const size_t stride = 4096;
  const size_t nslots = 256;
  const size_t bytes = nslots * stride;

  uint8_t* probe = NULL;
  if (posix_memalign((void**)&probe, 4096, bytes) != 0) {
    perror("posix_memalign");
    return 1;
  }
  for (size_t i = 0; i < bytes; i++) probe[i] = 1;

  // Touch to fault pages in (reduce major noise).
  for (size_t i = 0; i < nslots; i++) sink ^= probe[i * stride];

  const uint8_t chosen = 42;  // public value: we encode it into cache on purpose
  const uint8_t* chosen_ptr = &probe[(size_t)chosen * stride];

  // Calibrate rough hit/miss medians.
  const size_t samples = 201;
  uint64_t* hit = (uint64_t*)calloc(samples, sizeof(uint64_t));
  uint64_t* miss = (uint64_t*)calloc(samples, sizeof(uint64_t));
  if (!hit || !miss) {
    perror("calloc");
    free(hit);
    free(miss);
    free(probe);
    return 1;
  }

  // MISS samples: flush then time load.
  for (size_t i = 0; i < samples; i++) {
    clflush_ptr(chosen_ptr);
    miss[i] = timed_load_u8(chosen_ptr);
  }

  // HIT samples: load once then time subsequent load.
  for (size_t i = 0; i < samples; i++) {
    sink ^= *chosen_ptr;  // bring into cache
    hit[i] = timed_load_u8(chosen_ptr);
  }

  uint64_t med_hit = median_u64(hit, samples);
  uint64_t med_miss = median_u64(miss, samples);
  uint64_t threshold = (med_hit + med_miss) / 2;

  printf("Cache timing demo (x86 rdtscp + clflush)\n");
  printf("Median HIT cycles : %" PRIu64 "\n", med_hit);
  printf("Median MISS cycles: %" PRIu64 "\n", med_miss);
  printf("Suggested threshold (midpoint): %" PRIu64 "\n\n", threshold);

  // Demonstration: "extract" information (a byte / a string) from cache state.
  //
  // We simulate the Spectre pattern:
  // - Victim encodes a secret byte by touching probe[secret_byte * stride].
  // - Attacker recovers that secret byte by timing which probe line is cached.

  const size_t rounds = 200;  // rounds per recovered byte (trade speed vs confidence)

  printf("\nByte extraction demo (SIMULATED victim encoding; not Spectre):\n");
  uint32_t hits_count[256];
  for (size_t i = 0; i < 256; i++) hits_count[i] = 0;
  for (size_t r = 0; r < rounds; r++) {
    flush_probe(probe, nslots, stride);
    victim_encode_byte(probe, stride, chosen);
    attacker_probe_once(probe, nslots, stride, threshold, hits_count);
  }
  uint32_t hits = 0;
  uint8_t recovered = attacker_pick_best(hits_count, &hits);
  printf("- Recovered byte: %u (expected=%u), confidence=%u/%zu rounds\n",
         recovered, chosen, hits, rounds);

  // Now "extract" a short string, byte-by-byte.
  const char* secret = "SPECTRE?";
  printf("\nString extraction demo (SIMULATED):\n");
  printf("- Secret (ground truth): \"%s\"\n", secret);
  printf("- Recovered            : \"");
  for (size_t i = 0; secret[i] != '\0'; i++) {
    uint8_t b = (uint8_t)secret[i];
    for (size_t k = 0; k < 256; k++) hits_count[k] = 0;
    for (size_t r = 0; r < rounds; r++) {
      flush_probe(probe, nslots, stride);
      victim_encode_byte(probe, stride, b);
      attacker_probe_once(probe, nslots, stride, threshold, hits_count);
    }
    uint32_t bh = 0;
    uint8_t rb = attacker_pick_best(hits_count, &bh);
    char out_c = (rb >= 32 && rb <= 126) ? (char)rb : '?';
    putchar(out_c);
  }
  printf("\"\n");

  printf("\nInterpretation:\n");
  printf("- This is the *information extraction* step: recover a secret-dependent byte from cache timing.\n");
  printf("- Real Spectre differs in the trigger: speculation makes the victim encode bytes it should not reveal.\n");

  free(hit);
  free(miss);
  free(probe);
  return 0;
}


