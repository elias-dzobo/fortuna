# edgebench methodology

Which numbers may be compared, and which may be quoted as a headline. Definitions live in
[the spec](EDGEBENCH_SPEC.md) (§5 metrics, §6 protocol); field and label names are those of
[`schema/result.v1.json`](../schema/result.v1.json). A rule marked **manual** has no field or
automatic check yet. The validator (`python3 tools/validate.py`) enforces only the label rules
marked **checked**.

## 1. What is measured

| Metric | What the harness actually does |
|---|---|
| `ttft_ms` | submit → first *real* token. ExecuTorch emits a priming callback before prefill; any callback within 5 ms of submit is dropped (`Benchmark.swift`). |
| `decode_tok_per_sec` | `(n − 1) / (t_last − t_first)` over real tokens; prefill excluded. |
| `prefill_tok_per_sec` | `prompt_tokens / ttft`; needs the real prompt length, which comes from ExecuTorch's own telemetry and is `null` when not captured. |
| `peak_rss_mb` | max resident memory sampled at each token callback (a sampling lower bound on the true peak). |
| `et_*` | the runtime's own numbers, recorded for cross-checking; a large disagreement with ours is a harness bug. |

Per runtime, definitions can differ (what counts as "first token", whether sampling is in the
timed window). A cross-runtime comparison is only made after the two harnesses' definitions have
been read and found equal; until the llama.cpp path exists (EB-018/020) there is nothing to
compare, and no claim is made. **Energy is `null`** unless a verified source exists. Quality is
not measured (spec §10.3).

## 2. Protocol for a publishable run

1. **Physical device, Release build.** No simulators, no Debug. `build.build_type` must be `release`;
   `unknown` is not eligible. (`debug` adds the `debug_build` label.)
2. **Artifact verified.** The measured `weights_sha256` matches the registry (`weights_sha256_verified`
   true), else `sha_unverified`.
3. **Cooldown gate.** Each workload starts at thermal state `nominal`; if not, wait. Recorded per
   workload as `thermal_state_start`/`thermal_state_end`. **Manual:** the app only warns; it does
   not block. A workload that starts anywhere else gets `throttled`.
4. **Power state recorded** (`power_source`, `low_power_mode`); publish on a stated state, low-power
   mode off. **Manual** (no gate).
5. **N = 5 measured runs after 1 discarded warm-up** per workload (`runs` in each stat); KV cache reset
   between runs; **greedy decoding** (temperature 0). Harness constants, not record fields.
6. **Decode length.** The harness caps new tokens (`max_new_tokens`); ExecuTorch 1.5.0's Swift API cannot
   force past EOS. A workload whose median `generated_tokens` is under 90% of the cap carries
   `output_length_short` (**checked**): its decode window is shorter than intended.
7. **Prompt format** is the model's own chat template (`chat_template` id per workload), so numbers
   reflect real use. Prompts are text, not token-pinned; `prompt_tokens` says what was actually fed.

## 3. Labels

| Label | Set when | Headline-eligible? |
|---|---|---|
| `debug_build` | `build_type` is `debug` | no (**checked**) |
| `throttled` | a workload's `thermal_state_start` is not `nominal` | no (**checked**) |
| `sha_unverified` | `weights_sha256_verified` is false | no (**checked**) |
| `output_length_short` | median generated tokens < 90% of `max_new_tokens` | no (**checked**) |
| `community_tier_artifact` | `provenance_tier` is `community` | not for quality or provenance claims (**checked**) |
| `single_unit` | one physical device unit measured | yes, but say so: one unit is not a model of the device |

A **headline number** is a workload with none of `debug_build`, `throttled`, `sha_unverified`,
`output_length_short`, with `build_type: release`, a recorded (not `null`) thermal start of `nominal`,
and an artifact in the registry with a pinned revision. Everything else is still published, with its
labels, never in a summary line.

## 4. Comparability

- Compare across models or runtimes only at the same `source_model@revision` and with the quant labelled
  (`8da4w` group 128 and group 32, or GGUF `Q4_K_M`, are different schemes).
- **CPU, GPU and NPU results never share an axis** (`build.compute_unit`; `npu` and `mixed` are never
  grouped with `cpu`). An NPU result is not evidence of Arm CPU optimization.
- An iPhone/XNNPACK result is an Arm-architecture CPU result. It says nothing about KleidiAI or other
  Arm IP unless `runtime_flags.kleidiai` records it (it is `null` today). Hardware fields
  (`device.hardware.*`) are as reported by the OS, never inferred from a marketing name.
- Different `hw_id`, OS version or thermal/power state means a different row; no averaging across them.
- Compare only records with the same `schemaVersion` line; pre-v1 (`0.1.0-draft`) records are legacy
  history.

## 5. Explaining a number

Before quoting a decode figure, run the bandwidth check (`docs/LEARNING_ROADMAP.md`, eq. 1):
`tok/s ≲ memory_bandwidth / bytes streamed per token`. Bandwidth for a given phone is an estimate (the
roadmap uses about 60 GB/s for the A18, not a measured value), so treat the ceiling as ±30%. A figure
above it points to a harness or workload error, not a fast phone; a figure far below it needs an
explanation (KV-cache behavior, thermal state, thread count) before publication. Long contexts should
decode slower than short ones; a flat curve is the signature of a missing KV cache (Run 2).

## 6. Run 3 under these rules

Records: [`results/ios/iPhone17,4/qwen3-0.6b.8da4w.executorch.gold/`](../results/README.md), file
`2026-10-15T23-11-27Z.json`, as converted in `schema/examples/run3.v1.json`.

| Row | Decode tok/s | Why it is not headline-eligible |
|---|---|---|
| sp-sr | 126 | `output_length_short` (16 of 32 tokens); build type and per-workload thermal state not recorded |
| sp-lr | 59 | build type and per-workload thermal state not recorded; the roadmap notes the suite drifted to `serious` |
| lp-sr | 64 | same; the same workload read 84 tok/s in the cooler earlier suite (23:06) |
| lp-lr | 43 | same |

**None of the four rows is headline-eligible.** The ticket expected sp-sr to qualify; the record
shows it decoded only 16 tokens (so its window is half the target) and does not say whether the build
was Release or what the thermal state was when it started. Run 3 is evidence that the fused-SDPA fix works
(about 65× over Run 2, and decode now falls with context), not a publishable headline. A headline needs
the EB-012 re-run on a schema-v1 harness.
