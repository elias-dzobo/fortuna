# Fortuna — On-Device Inference Learning Roadmap

Project-based, first-principles study of deploying LLMs on constrained devices.
Vehicle: Qwen3-0.6B running locally inside the Fortuna iOS app.
Device: A17/M-class iPhone (has a real Neural Engine — matters from Phase 2 on).

## The two equations that drive every decision

1. **Decode is memory-bandwidth-bound.** Each generated token streams the *whole*
   model from RAM. So `tokens/sec ≈ memory_bandwidth / model_size_bytes`.
   → Shrinking the model (quantization) is the biggest decode-speed lever.
2. **Prefill ≠ decode.** Prefill (processing the prompt) is parallel/compute-bound
   and sets **TTFT**. Decode (generating) is serial/bandwidth-bound and sets **tok/s**.
   Different bottlenecks, different fixes, different metrics.

## Method: measure first, optimize second

Every change is an experiment: change ONE thing, rerun the harness, explain the
delta from the two equations above. Metrics tracked for every build:

| Metric | What it measures | First-principles meaning |
|---|---|---|
| Model size (MB) | bytes on disk / in RAM | sets decode ceiling (eq. 1) |
| Load time (ms) | mmap + init | startup UX |
| TTFT (ms) | submit → first token | prefill latency (eq. 2) |
| Decode tok/s | steady-state generation | bandwidth utilization (eq. 1) |
| Peak memory (MB) | RSS during gen | fits-in-budget? OOM risk |
| Energy | Instruments Energy Log | battery cost per response |
| Quality | perplexity + Fortuna task evals | did optimization break it? |

## Phases (each = one concept + one measurable artifact)

- **Phase 0 — Baseline + harness** ← WE ARE HERE
  Get the current `.pte` onto the device, wire in `Benchmark.swift`, produce the
  first full metrics row. Deliverable: a results table with one honest baseline.

- **Phase 1 — Quantization**
  Produce a *true* FP16 baseline, then INT8, then INT4 groupwise. Plot
  size/latency/perplexity. Explain why INT4 ≈ 4× decode speed and what quality costs.
  NOTE: current notebook hides quantization inside `save_pretrained_torchao` — the
  472MB `.pte` is already ~INT8. Phase 1 makes the quantization explicit and varied.

- **Phase 2 — Compilation / backends**
  Current export uses `-X` (XNNPACK = CPU only). Add a CoreML lowering to put the
  Neural Engine to work. Compare CPU vs ANE on identical weights.

- **Phase 3 — Systems squeeze**
  KV cache sizing (`max_context_length`), prefill chunking, thread count, mmap.
  Each win traced to TTFT or tok/s.

- **Phase 4 — Agentic loop**
  Local model → tool call → iOS App Intents (reminders, notes, email). Tool-calling
  as a control loop; measure end-to-end latency of a tool-using turn.

- **Phase 5 — Runtime comparison (capstone)**
  Same model on ExecuTorch vs llama.cpp vs MLX. Explain the divergence.

## Current export command (reference baseline)

```
python -m executorch.examples.models.llama.export_llama \
  --model qwen3_0_6b --checkpoint pytorch_model_converted.bin --params 0.6B_config.json \
  --output_name qwen3_0.6B_model.pte \
  -kv --use_sdpa_with_kv_cache -X --xnnpack-extended-ops \
  --max_context_length 1024 --max_seq_length 128 --dtype fp32
```
Levers visible here for later phases: backend (`-X` → CoreML), context length (KV
cache), seq length (prefill), dtype/quantization (hidden in torchao save step).

## Results log

| Date | Build | Backend | Size MB | Load ms | TTFT ms | decode tok/s | Peak MB | Device | Notes |
|---|---|---|---|---|---|---|---|---|---|
| 2026-10-04 | qwen3-0.6b 8da4w gold (ET1.5.0, no-sdpa) | xnnpack | 451 | 1273 | ~0 (broken) | ~1.8 | ~1626 | iPhone 16 Plus (A18) | Run 1. Debug build + thermal=serious. TTFT mis-measured. |
| 2026-10-04 | qwen3-0.6b 8da4w gold (ET1.5.0, no-sdpa) | xnnpack | 451 | 1247 | 818 / 2930 (short/long prompt) | 1.85–1.91 flat | ~1655 | iPhone 16 Plus (A18) | Run 2. **Release**, thinking off, thermal=serious. TTFT fixed (scales with prompt). Decode FLAT across context → KV-cache bottleneck confirmed. |
| 2026-10-15 | qwen3-0.6b 8da4w gold (ET1.5.0, **FUSED SDPA**) | xnnpack | 447 | 1035 | 95 / ~700–825 (short/long prompt) | **126 / 59 / 64 / 43** (sp-sr/sp-lr/lp-sr/lp-lr) | ~1074 | iPhone 16 Plus (A18) | Run 3. Fused SDPA+KV cache. Decode **~65× faster** and now **varies with context** (peak ≈ bandwidth ceiling). thermal drifted nominal→serious mid-suite; sha256 verified. Raw record: `results/ios/iPhone17,4/qwen3-0.6b.8da4w.executorch.gold/2026-10-15T23-11-27Z.json` (see `results/README.md`; sp-sr decoded 16 of 32 tokens). |

**RESOLVED — the fused SDPA+KV cache fixed it (Run 3):**
- Peak decode (sp-sr, small context) ≈ **126 tok/s ≈ ~85–95% of the eq.1 bandwidth
  ceiling** (~0.45 GB / ~60 GB/s ≈ 130–150 tok/s). At minimal context, decode is
  bandwidth-bound exactly as eq.1 says.
- Decode now **decreases with context length** — sp-sr 126 > lp-sr 64 > sp-lr 59 >
  lp-lr 43 — because a working KV cache means per-token attention cost grows with
  sequence length (the broken flat-1.9 version recomputed full 2048-ctx attention
  every step).
- TTFT scales with prompt (95 ms short vs ~700–825 ms long) — prefill is compute-bound.
- Thermal confound now visible IN the data: lp-sr read 84 tok/s (Run A, cooler) vs
  64 tok/s (Run B, 3rd workload, thermal=fair) — same workload, ~24% slower when hot.
  → must run each workload at thermal=nominal (the per-workload + cooldown flow).
- peak RSS dropped ~1.6 GB → ~1.07 GB with the fused path.

**The lesson (confirmed across two runs):**
- Decode is **~1.9 tok/s, flat** across all four workloads and **~17× slower than
  prefill** — the signature of full-context attention every decode step, i.e. the
  fused `use_sdpa_with_kv_cache` we had to disable on Colab is the bottleneck. NOT the
  build (Release unchanged it), NOT measurement (TTFT now scales correctly:
  short-prompt ~820 ms vs long-prompt ~2900 ms), NOT thinking.
- Eq.1 ceiling for ~0.45 GB on ~60 GB/s ≈ **130 tok/s**; realistic ≈ 25–50. We're ~15×
  under purely from the broken KV cache.
- Confound still present: thermal=serious (phone grinding ~1 h matrices) — drags the
  absolute number but cannot cause the flat-across-context structure.
- TTFT harness bug fixed by excluding the runner's priming callback (<5 ms).
- Next: re-export WITH fused SDPA (`scripts/export_qwen3_xnnpack_8da4w.sh`, fresh-venv
  fix), on a cooled device. Expect decode to jump to the 20–50 tok/s range.
