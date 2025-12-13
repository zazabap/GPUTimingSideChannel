// Spectre-shaped educational demo (SAFE).
//
// This program demonstrates *components* commonly discussed in Spectre writeups:
// - Branch predictor training / misprediction behavior (timing only)
// - Cache-based encoding + decoding (Flush+Reload-style timing)
//
// Safety boundary:
// - It does NOT perform speculative bounds-check bypass to read out-of-bounds or
//   protected memory.
// - It only encodes bytes that are already legitimately accessible and in-bounds.
//
// If you need a real exploit PoC, consult vendor advisories and academic
// publications in an appropriately controlled lab environment. This repo keeps
// code examples non-exploitative by design.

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

#if HAS_X86_TIMERS
static inline uint64_t rdtscp_u64(void) {
  unsigned aux = 0;
  return __rdtscp(&aux);
}

static inline void clflush_ptr(const void *p) { _mm_clflush(p); }

static inline uint64_t timed_load_u8(const uint8_t *p) {
  // Serialize a bit to reduce noise.
  _mm_mfence();
  _mm_lfence();
  uint64_t t0 = rdtscp_u64();
  sink ^= *p;
  _mm_lfence();
  uint64_t t1 = rdtscp_u64();
  return t1 - t0;
}

static inline void flush_probe(uint8_t *probe, size_t nslots, size_t stride) {
  for (size_t i = 0; i < nslots; i++) clflush_ptr(&probe[i * stride]);
  _mm_mfence();
}
#endif

static inline uint64_t median_u64(uint64_t *a, size_t n) {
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

static size_t parse_size_arg(const char *s, size_t fallback) {
  if (!s || !*s) return fallback;
  char *end = NULL;
  unsigned long v = strtoul(s, &end, 10);
  if (!end || *end != '\0') return fallback;
  if (v == 0) return fallback;
  return (size_t)v;
}

static void usage(const char *argv0) {
  printf("Usage: %s [--rounds N] [--encode-reps N]\n", argv0);
  printf("  --rounds N   voting rounds per recovered byte (default: 2000)\n");
  printf("  --encode-reps N  repeated encodes per round to strengthen signal (default: 5)\n");
}

// ---------------------------------------------------------------------------
// Part 1: Branch predictor training / mispredict timing demo.
//
// This is purely a performance observation. It does *not* leak secrets.
// ---------------------------------------------------------------------------

static inline uint64_t timed_branch(size_t x, size_t size, volatile uint8_t *arr,
                                   size_t stride) {
  // Similar "shape" to Spectre-v1 victim gadgets, but our x is always in-bounds
  // when used for indexing. The mispredict we measure is from control flow only.
  _mm_lfence();
  uint64_t t0 = rdtscp_u64();
  if (x < size) {
    sink ^= arr[x * stride];
  }
  _mm_lfence();
  uint64_t t1 = rdtscp_u64();
  return t1 - t0;
}

__attribute__((noinline)) static uint64_t
time_train_then_test(size_t train_loops, size_t reps, size_t test_x, size_t size,
                     volatile uint8_t *arr, size_t stride) {
  _mm_mfence();
  _mm_lfence();
  volatile size_t v_size = size;
  volatile size_t v_test_x = test_x;
  const uint64_t t0 = rdtscp_u64();
  for (size_t r = 0; r < reps; r++) {
    // Train predictor toward the taken path.
    for (size_t k = 0; k < train_loops; k++) {
      // Use a data dependency so compiler can't fully collapse the loop.
      size_t x = (size_t)(sink & (uint8_t)(v_size - 1));
      if (x < v_size) sink ^= arr[x * stride];
    }
    // Single test: change the branch direction relative to training.
    if (v_test_x < v_size) sink ^= arr[v_test_x * stride];
  }
  _mm_lfence();
  const uint64_t t1 = rdtscp_u64();
  return t1 - t0;
}

// ---------------------------------------------------------------------------
// Part 2: Cache encoding + decoding (same idea as spectre_cache_timing_demo.c).
// ---------------------------------------------------------------------------

static inline void victim_encode_byte(uint8_t *probe, size_t stride,
                                      uint8_t byte) {
  sink ^= probe[(size_t)byte * stride];
}

static inline void attacker_probe_once(uint8_t *probe, size_t nslots,
                                       size_t stride, uint64_t threshold,
                                       uint32_t hits_count[256]) {
  for (size_t i = 0; i < nslots; i++) {
    size_t mix_i = ((i * 167u) + 13u) & 255u;
    const uint8_t *p = &probe[mix_i * stride];
    uint64_t t = timed_load_u8(p);
    if (t < threshold) hits_count[mix_i]++;
  }
}

static inline uint8_t attacker_pick_best(const uint32_t hits_count[256],
                                         uint32_t *out_best_hits) {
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

int main(int argc, char **argv) {
  size_t rounds = 2000;
  size_t encode_reps = 5;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "--rounds") == 0 && i + 1 < argc) {
      rounds = parse_size_arg(argv[i + 1], rounds);
      i++;
      continue;
    }
    if (strcmp(argv[i], "--encode-reps") == 0 && i + 1 < argc) {
      encode_reps = parse_size_arg(argv[i + 1], encode_reps);
      i++;
      continue;
    }
    if (strcmp(argv[i], "--help") == 0 || strcmp(argv[i], "-h") == 0) {
      usage(argv[0]);
      return 0;
    }
    fprintf(stderr, "Unknown arg: %s\n", argv[i]);
    usage(argv[0]);
    return 2;
  }

  if (!HAS_X86_TIMERS) {
    fprintf(stderr,
            "This demo currently supports x86/x86_64 only (needs rdtscp + "
            "clflush).\n");
    return 2;
  }

  // Parameters: keep consistent with the other demo to reduce surprises.
  const size_t nslots = 256;
  const size_t stride = 4096;

  // -------------------------------------------------------------------------
  // Calibrate cache hit/miss threshold using one chosen slot.
  // -------------------------------------------------------------------------
  const size_t bytes = nslots * stride;
  uint8_t *probe = NULL;
  if (posix_memalign((void **)&probe, 4096, bytes) != 0) {
    perror("posix_memalign");
    return 1;
  }
  memset(probe, 1, bytes);
  for (size_t i = 0; i < nslots; i++) sink ^= probe[i * stride];  // fault in

  const uint8_t chosen = 42;
  const uint8_t *chosen_ptr = &probe[(size_t)chosen * stride];

  const size_t samples = 201;
  uint64_t *hit = (uint64_t *)calloc(samples, sizeof(uint64_t));
  uint64_t *miss = (uint64_t *)calloc(samples, sizeof(uint64_t));
  if (!hit || !miss) {
    perror("calloc");
    free(hit);
    free(miss);
    free(probe);
    return 1;
  }

  for (size_t i = 0; i < samples; i++) {
    clflush_ptr(chosen_ptr);
    miss[i] = timed_load_u8(chosen_ptr);
  }
  for (size_t i = 0; i < samples; i++) {
    sink ^= *chosen_ptr;
    hit[i] = timed_load_u8(chosen_ptr);
  }

  const uint64_t med_hit = median_u64(hit, samples);
  const uint64_t med_miss = median_u64(miss, samples);
  const uint64_t threshold = (med_hit + med_miss) / 2;

  printf("Spectre-shaped SAFE demo (x86 rdtscp + clflush)\n");
  printf("Cache timing calibration:\n");
  printf("- Median HIT cycles : %" PRIu64 "\n", med_hit);
  printf("- Median MISS cycles: %" PRIu64 "\n", med_miss);
  printf("- Threshold midpoint: %" PRIu64 "\n\n", threshold);

  // -------------------------------------------------------------------------
  // Part 1 output: branch training + direction-change timing (amplified).
  // -------------------------------------------------------------------------
  // We amplify the cost of "train → test" by repeating it many times and timing
  // the whole block, since single-branch timing is usually too noisy at user
  // level (rdtscp+fences dominate).
  const size_t arr_size = 16;
  const size_t arr_stride = 64;  // spread across cache lines
  volatile uint8_t *arr = NULL;
  if (posix_memalign((void **)&arr, 64, arr_size * arr_stride) != 0) {
    perror("posix_memalign(arr)");
    free(hit);
    free(miss);
    free(probe);
    return 1;
  }
  for (size_t i = 0; i < arr_size * arr_stride; i++) ((uint8_t *)arr)[i] = 1;

  const size_t train_loops = 32;
  const size_t reps = 20000;

  const uint64_t t_taken =
      time_train_then_test(train_loops, reps, 1, arr_size, arr, arr_stride);
  const uint64_t t_flip =
      time_train_then_test(train_loops, reps, arr_size + 1, arr_size, arr,
                           arr_stride);

  printf("Branch predictor behavior (timing only; repeated train→test):\n");
  printf("- Total time with trained TAKEN test : %" PRIu64 " cycles\n", t_taken);
  printf("- Total time with direction FLIP test: %" PRIu64 " cycles\n", t_flip);
  if (t_flip > t_taken) {
    printf("- Direction-change overhead (approx): %" PRIu64 " cycles over %zu reps (~%" PRIu64
           " /rep)\n\n",
           (t_flip - t_taken), reps, (t_flip - t_taken) / reps);
  } else {
    printf("- Note: no clear slowdown observed here (system noise / CPU behavior can vary).\n\n");
  }

  // -------------------------------------------------------------------------
  // Part 2 output: cache encoding/decoding pipeline (safe “victim”).
  // -------------------------------------------------------------------------
  const char *public_secret = "SPECTRE (SAFE DEMO)";

  printf("Cache-based decoding pipeline (SAFE; encodes in-bounds bytes only):\n");
  printf("- Ground truth: \"%s\"\n", public_secret);
  printf("- Recovered   : \"");

  uint32_t hits_count[256];
  for (size_t i = 0; public_secret[i] != '\0'; i++) {
    const uint8_t b = (uint8_t)public_secret[i];
    for (size_t k = 0; k < 256; k++) hits_count[k] = 0;
    for (size_t r = 0; r < rounds; r++) {
      flush_probe(probe, nslots, stride);
      for (size_t e = 0; e < encode_reps; e++) victim_encode_byte(probe, stride, b);
      attacker_probe_once(probe, nslots, stride, threshold, hits_count);
    }
    uint32_t best_hits = 0;
    uint8_t rb = attacker_pick_best(hits_count, &best_hits);
    char out_c = (rb >= 32 && rb <= 126) ? (char)rb : '?';
    putchar(out_c);
  }
  printf("\"\n");
  printf("- Rounds/byte : %zu\n\n", rounds);
  printf("- Encodes/round: %zu\n\n", encode_reps);

  printf("Notes:\n");
  printf("- This is a SAFE demo. It does not speculatively read out-of-bounds or protected memory.\n");
  printf("- It shows how a byte can be encoded into cache state and recovered by timing (the measurement primitive).\n");
  printf("- It also shows branch predictor training effects as timing differences, without any secret-dependent access.\n");

  free((void *)arr);
  free(hit);
  free(miss);
  free(probe);
  return 0;
}


