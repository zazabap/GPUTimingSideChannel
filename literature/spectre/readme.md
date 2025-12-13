## Spectre (2018) — fast understanding guide (for beginners)

Paper you’re reading: `https://spectreattack.com/spectre.pdf`

This note is optimized for **speed**: a mental model, the minimum architecture you need, how the attack works, and a small **safe** code demo that builds the core primitive Spectre relies on (cache-timing), without turning into a copy‑paste exploit.

---

## 1) The one-sentence idea

**Spectre tricks the CPU into *speculatively* executing code that accesses data the program shouldn’t reveal, and then reads the “shadow” left behind in the CPU cache to infer that data.**

Key punchline: **the CPU eventually “undoes” the wrong-path architectural effects, but it does *not* fully undo microarchitectural side effects (like caching).**

---

## 2) What you need to know (tiny architecture primer)

### 2.1 Architectural vs. microarchitectural state

- **Architectural state**: registers + memory values defined by the ISA (what a correct program “officially” changes).
- **Microarchitectural state**: internal performance machinery (caches, branch predictor state, TLBs, pipelines).

Spectre is about **microarchitectural state leaking information**.

### 2.2 Caches in one minute

If a value is in cache, reading it is **fast**; if not, it’s **slow**.  
If an attacker can measure time precisely, they can often distinguish **cache hit vs cache miss** and infer something about what the victim touched.

Classic “read the cache” technique: **Flush+Reload**

- **Flush** a cache line (evict it).
- Let victim run.
- **Reload** and time it; fast ⇒ victim used it.

### 2.3 Speculative execution in one minute

Modern CPUs guess the future to go fast:

- **Branch prediction**: guess which way an `if` goes.
- **Speculation**: start executing down the guessed path *before* the condition is known.

If the guess is wrong, the CPU rolls back architectural state — but **some microarchitectural traces remain**.

---

## 3) The “cartoon” Spectre pattern

Victim code shape (simplified):

```c
// victim-controlled by attacker inputs x
if (x < array1_size) {
    uint8_t y = array1[x];          // (A) should be safe due to bounds check
    tmp = array2[y * 4096];         // (B) cache footprint encodes y
}
```

Attack idea:

- **Train** the branch predictor so the CPU expects `x < array1_size` to be true.
- Then provide a malicious `x` that is **out of bounds**.
- CPU may **speculate** into the `if` body anyway and do (A) and (B) transiently.
- (B) touches `array2[y*4096]`, leaving a cache footprint that depends on secret `y`.
- Attacker times accesses to `array2[0*4096], array2[1*4096], ...` and learns `y`.

This is why the attack is often described as:

- **Transient execution** leaks a secret into…
- **Cache side channel**, which is then measured by the attacker.

---

## 4) How to connect this to Onur Mutlu’s lectures (fast mapping)

Use these lecture topics as your “scaffold” while reading Spectre:

- **Caches / locality / hit vs miss timing** → Spectre’s measurement channel  
  This corresponds to cache fundamentals and management (see the ETH “Computer Architecture” course schedule).  
  Link: [SAFARI Computer Architecture (Fall 2024) schedule](https://safari.ethz.ch/architecture/fall2024/doku.php?id=schedule)

- **Speculation + branch prediction** → Spectre’s *trigger* mechanism  
  In that same schedule, there is a dedicated lecture on **speculation**, which is exactly the machinery Spectre abuses.  
  Link: [SAFARI Computer Architecture (Fall 2024) schedule](https://safari.ethz.ch/architecture/fall2024/doku.php?id=schedule)

- **Virtual memory / isolation intuition** → why Spectre feels “impossible” at first  
  Normally we think memory protection prevents reads. Spectre doesn’t “read” secrets architecturally; it **infers** them from timing signals.

- **GPU angle (your repo theme)**  
  Your `GPUSideChannel` survey already notes that CPU techniques like Flush+Reload/Prime+Probe are the “template” to adapt to other hierarchies. Spectre is an example of:  
  **(1) create microarchitectural footprint → (2) measure timing → (3) infer hidden info**.

If you want the broader Mutlu context (research/teaching hub):  
[Onur Mutlu’s page](https://people.inf.ethz.ch/omutlu/)

---

## 5) Reading Spectre quickly: what to focus on in the PDF

While skimming, search for these anchors and make sure you can answer them in plain words:

- **Threat model**: What can attacker control? (usually inputs + timing measurements)
- **Gadget**: What small victim code sequence is abused? (often bounds-check + dependent load)
- **Covert channel**: Which microarchitectural structure carries the signal? (cache is the classic one)
- **Amplification**: Why `*4096` / page-sized strides? (reduces noise by separating cache lines/pages)
- **Mitigations**:
  - Stop speculation from touching secrets (e.g., speculation barriers, data-dependent masking)
  - Reduce timer precision / reduce shared state (hard in practice)
  - Compiler/OS/hardware changes

---

## 6) Hands-on: minimal **cache timing** demo (safe, educational)

This demo shows the *measurement primitive* Spectre relies on: **distinguishing cached vs non-cached memory with timing**.

### 6.1 Files added

- `literature/spectre_cache_timing_demo.c`
- `literature/spectre_safe_pipeline_demo.c`
- `literature/Makefile`

### 6.2 Build and run

From repo root:

```bash
cd literature
make
./spectre_cache_timing_demo
```

Expected output: it prints typical cycle counts for cache hits vs misses, a simple classification threshold, and a “voting” probe result that should recover the encoded slot (e.g., `expected=42`).

### 6.4 “Spectre-shaped” SAFE pipeline demo (still not an exploit)

This second program is **closer to the cartoon Spectre structure**, but remains **non-exploitative**:

- It shows **branch predictor training effects** as timing differences.
- It shows a “victim encodes → attacker decodes” cache pipeline, but only for bytes that are already **in-bounds and explicitly provided**.
- It does **not** implement speculative bounds-check bypass and does **not** read out-of-bounds/protected memory.

Build and run:

```bash
cd literature
make
./spectre_safe_pipeline_demo
```

If decoding is noisy on your machine, increase voting rounds / encoding strength:

```bash
cd literature
./spectre_safe_pipeline_demo --rounds 4000 --encode-reps 10
```

### 6.3 Why this matters

Spectre’s “secret extraction” step is basically:

1. Somehow make the CPU cache encode a secret-dependent choice (which cache line is hot).
2. Run a probe loop like this to identify the hot line.

This demo gives you (2). The PDF’s core novelty is how speculation enables (1) even when code *looks* safe.

---

## 7) Where this fits your GPU-side-channel repo

Your project is already doing the GPU analog of this workflow:

- **Timing microbenchmarks** (`src/cuda/test_timing.cu`, `src/utilities/timing_utils.hpp`)  
- **Characterize hierarchy behavior**  
- **Turn timing into inference**

Spectre is the CPU case study showing how performance features (speculation + caching) can break security assumptions.


