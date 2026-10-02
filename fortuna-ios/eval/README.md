# edgebench workload matrix

On-device benchmark workloads for comparing model builds (runtime × quant × device).

## The 2×2 matrix

Workloads live in [`benchmarkWorkloads.ts`](./benchmarkWorkloads.ts) and isolate the
two cost centers of LLM inference:

| | short response | long response |
|---|---|---|
| **short prompt** | overhead floor | sustained decode (tok/s) |
| **long prompt** | prefill / TTFT | end-to-end split |

- **Prompt length** stresses **prefill** → shows up in **TTFT**.
- **Response length** stresses **decode** → shows up in **tok/s** (and thermal drift).

## What's measured (per workload)

- `ttftMs` — prefill latency (submit → first token)
- `decodeTokPerSec` — tokens *after* the first, over the decode window only
  (prefill excluded, so this is the bandwidth-bound number)
- `totalMs`, `generatedTokens`

## Run it

Launch the app on a **physical device** (the simulator has no Neural Engine and
uses the Mac's memory bandwidth — its numbers lie), open the benchmark screen, and
tap **Run benchmark matrix**. A structured run record is saved to app documents:

```
.../edgebench_runs/<model>_<timestamp>.json
```

## Known limitations (honest, by design)

- **`react-native-executorch@0.6.0` cannot force output length** (no
  `max_new_tokens`), so "response length" is *requested* via the prompt, not
  guaranteed. True fixed-length decode needs a runtime path that can cap tokens.
- **RN does not expose SoC / RAM / thermal state / power source** — the run record
  logs these as gaps rather than faking them. Capturing them requires the native
  (Swift) measurement path (`Swift/FortunaModelService.swift` + `Benchmark.swift`).
- Single run per workload for now; percentiles over N runs come with the spec
  (`docs/EDGEBENCH_SPEC.md`, TODO).
