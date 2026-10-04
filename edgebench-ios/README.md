# edgebench-ios

The **Tier-1 native measurement engine** (ExecuTorch / iOS) — a standalone SwiftUI app,
intentionally separate from the Expo app in `../fortuna-ios` (which is a throwaway smoke
test; this native path is the real engine per `../docs/EDGEBENCH_SPEC.md` §3.1).

## Files

| File | Role |
|---|---|
| `EdgebenchEngine.swift` | drives ExecuTorch `TextLLMRunner`, runs the 2×2 matrix with forced decode length, emits a spec-compliant `RunRecord` |
| `Benchmark.swift` | per-run recorder: TTFT, decode tok/s (prefill excluded), peak RSS |
| `EdgebenchApp.swift` | minimal SwiftUI harness: load bundled model → Run → save JSON |

## What it produces

A JSON run record (spec §8) written to the app's `Documents/edgebench_runs/`, with
per-workload `{p50, p90}` for TTFT / decode tok/s / total / peak RSS, plus device
environment (hw id, RAM, thermal state, power source, low-power mode) — nothing faked.

## Build (Xcode)

See the step-by-step in the chat / `../docs/EDGEBENCH_SPEC.md`. In short:

1. New Xcode **iOS App** (SwiftUI), add these 3 `.swift` files.
2. Add the ExecuTorch Swift package (SPM): `https://github.com/pytorch/executorch`,
   pin a `swiftpm-<version>` branch. Link `executorch`, the LLM runner product,
   `backend_xnnpack`, and the quantized/LLM kernels (over-link if unsure — a missing
   kernel is a runtime "operator not found").
3. Add the model + tokenizer to the app bundle (**Copy Bundle Resources**):
   `qwen3_0_6b_8da4w_et150.pte` (from `../fortuna-ios/model_server/`) and `tokenizer.json`.
4. **REQUIRED:** app target → Build Settings → **Other Linker Flags** → add `-all_load`.
   ExecuTorch backends/kernels register via C++ static initializers; without
   force-loading, the linker dead-strips them and model load fails at runtime with
   `Error::NotFound (0x20)` — an *unregistered backend*, not a model problem.
   (If `-all_load` causes duplicate-symbol errors, use `-force_load` per ET lib.)
5. Run on a **physical device** (simulator numbers are void — spec §2).

## Known caveats (honest)

- Baseline artifact is a **fine-tune**, community tier — perf-representative, not a
  quality baseline (registry `qwen3-0.6b-ft.8da4w.executorch`).
- It was exported with `max_context_length 1024`, so long workloads are capped at 1024
  total tokens.
- `specialTokens` in `EdgebenchApp.swift` must match the shipped `tokenizer.json` or
  generation may not stop correctly — verify before trusting results.
