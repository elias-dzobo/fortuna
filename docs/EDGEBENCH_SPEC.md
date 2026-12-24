# edgebench specification

**Status:** `v0.1.0-draft` · subject to change · open items flagged in [§10](#10-open-questions).

edgebench measures on-device LLM inference **honestly and reproducibly**. The code is
replaceable; *this spec* — the definitions, the protocol, the registry, and the result
schema — is the durable artifact. A number that doesn't follow this spec is not an
edgebench result.

---

## 1. Purpose & scope

Answer one question credibly: *for a given model build on a given device, what is the
real inference performance?* — where "real" means reproducible by a stranger and not
gameable.

In scope: latency, throughput, memory, energy/thermal behaviour, and a quality proxy,
for decoder LLMs running on a physical mobile device (iOS **and** Android).

Out of scope (for now): cloud inference, training, non-LLM models.

## 2. Core principles (the honesty tenets)

1. **Prefill and decode are measured separately.** Different physical regimes; a single
   "latency" number hides which one is the bottleneck.
2. **Decode throughput excludes prefill.** tok/s is computed over the decode window only
   (tokens *after* the first).
3. **Report distributions, not single shots.** N runs, report median + p90; discard
   warm-up runs.
4. **Record the environment or the number is void.** Thermal state, power source,
   low-power mode, and whether the measurement is a burst or sustained run.
5. **A model is a tuple, never a name.** See [§3](#3-the-unit-a-build) and
   [§4](#4-model-sourcing--registry).
6. **Never fake a field.** Anything the runtime can't expose is recorded as `null`
   with a reason, not estimated.
7. **Physical device only.** Simulators/emulators have no NPU and use host memory
   bandwidth; their numbers are void.
8. **Provenance is graded, not assumed.** Every artifact declares how it was produced
   (see [§4](#4-model-sourcing--registry) tiers); comparisons disclose the tier.

## 3. The unit: a "build"

The thing being benchmarked is a **build**: a specific source model, converted to a
specific device artifact, run on a specific runtime/backend.

```
build = (source_model@revision, weights_sha256, quant, runtime, runtime_version, backend)
```

`weights_sha256` is mandatory — it pins exactly which file was run and is verified
before every run. A build maps 1:1 to an entry in the artifact registry ([§4](#4-model-sourcing--registry)).

### 3.1 Supported runtimes & measurement path

**Supported ≠ "can run the model."** A runtime is *supported* only when edgebench can
drive it **natively** with forced output length, per-token timing, and the
[§5](#5-metrics-precise-definitions) metrics. Adding a runtime therefore means writing a
native adapter that satisfies the [§6](#6-the-workload-matrix--protocol) protocol — a
real maintenance and credibility cost, so the set stays narrow and deep.

**Measurement path (decided).** The measurement core is **native per platform, unified
by the result schema** ([§8](#8-result-schema)) — not one cross-platform runtime that
measures badly everywhere. `react-native-executorch` is a throwaway smoke test only; it
cannot force output length or expose SoC/thermal/power/RSS, and is dropped once the
native iOS engine emits its first spec-compliant result.

**Runtime tiers (decided):**

| Tier | Runtime | Format | Platforms | Rationale |
|---|---|---|---|---|
| **1 (now)** | ExecuTorch | `.pte` | iOS (ANE via Core ML backend) | target device (A17), PyTorch-native, native precision |
| **2 (next)** | llama.cpp | GGUF | iOS **+** Android + desktop | cross-platform (unlocks Android contribution); fed by HF GGUFs; adds iOS-vs-Android *and* ExecuTorch-vs-llama.cpp axes at once |
| 3 (on demand) | LiteRT-LM, Core ML/Core AI, MLX | — | Android / iOS depth | added only when demand justifies the adapter cost |
| skip | ONNX Runtime Mobile, MLC-LLM | — | — | insufficient LLM-decode momentum for the maintenance cost |

**Fairness caveat.** Cross-runtime results are comparable only at the **same
`source_model@revision`** with quant explicitly labelled — a GGUF `Q4_K_M` and an
ExecuTorch `8da4w` are different schemes. The model→artifact split ([§4](#4-model-sourcing--registry))
enforces this; the leaderboard must respect it.

## 4. Model sourcing & registry

### 4.1 Model ≠ artifact

A **source model** (`Qwen3-0.6B@<revision>`) is one thing; the device-ready files are
many (`.pte` for ExecuTorch, GGUF for llama.cpp, `.tflite`/`.task` for LiteRT). The
registry is therefore two linked tables, not one — this split is what keeps
cross-runtime comparison honest (same source → fair comparison) and enables
cross-platform coverage from one model.

`models/models.yaml` — the source of truth (what the thing *is*):

```yaml
- id: qwen3-0.6b
  name: Qwen3-0.6B
  params: 596_000_000
  family: qwen3
  source: { hf_repo: Qwen/Qwen3-0.6B, revision: <commit-sha> }
  proposed_by: <github-user>
```

`models/artifacts.yaml` — device-ready builds (one model → many artifacts):

```yaml
- id: qwen3-0.6b.8da4w.executorch
  model: qwen3-0.6b                 # FK → models.yaml
  runtime: { name: executorch, version: "1.x", backend: xnnpack }
  format: pte
  quant:   { method: 8da4w, group_size: 32, type: PTQ }   # type: PTQ | QAT | none
  provenance:
    tier: gold                      # see §4.2
    recipe: scripts/export_qwen3_8da4w.sh
  file: { hf_repo: edgebench/artifacts, filename: qwen3_0_6b_8da4w.pte,
          size_bytes: 944034688, sha256: <hash> }
```

### 4.2 Provenance tiers

Lets edgebench be open (accept community files) without pretending they're equally
reproducible.

| Tier | Meaning | Reproducible from source? |
|---|---|---|
| **gold** | produced by edgebench's own PTQ/QAT pipeline with a pinned, re-runnable `recipe` | yes — anyone can rebuild it |
| **community** | pre-converted file ingested from HF (record `prebuilt_from: hf_repo@revision`); recipe may be unknown | no — origin recorded, flagged lower-trust, still useful for coverage |

Leaderboards default to **gold**; community-tier is opt-in and labelled.

### 4.3 The two producers feeding the registry

- **HF pre-converted ingest** → `community` tier. Pull an existing `.pte`/GGUF from HF,
  record its origin + sha256.
- **edgebench PTQ/QAT pipeline** → `gold` tier. Convert canonical source weights with a
  pinned recipe (lives in `scripts/`), publish the artifact to the `edgebench/artifacts`
  HF repo, reference it by repo + sha256.

### 4.4 Cross-platform by construction

Artifacts are keyed by runtime/format, so iOS and Android fall out of the same model:
`.pte`/Core ML (iOS), `.tflite`/`.task` (Android), and **GGUF (llama.cpp) runs on both**
— the natural shared artifact for cross-device comparison. Cross-runtime results are
only comparable when they trace to the **same `source_model@revision`** and their quant
is labelled (a GGUF `Q4_K_M` and an ExecuTorch `8da4w` are different schemes).

### 4.5 Community contribution surfaces

1. **Propose a model** → PR adding a `models.yaml` entry (source + revision).
2. **Contribute an artifact** → PR adding an `artifacts.yaml` entry (`gold` if a recipe
   is included, else `community`).
3. **Submit device results** → via the official app (the device-diversity flywheel,
   iOS **and** Android). Trust model in [§7](#7-result-trust-model).

## 5. Metrics (precise definitions)

| Metric | Definition | Unit |
|---|---|---|
| `ttft` | submit → first generated token | ms |
| `decode_tok_per_sec` | `(gen_tokens − 1) / (total − ttft)` | tok/s |
| `prefill_tok_per_sec` | `prompt_tokens / ttft` | tok/s |
| `total` | submit → last token | ms |
| `peak_rss` | max resident memory during run | MB |
| `model_size` | weights on disk | MB |
| `load_time` | mmap + backend init | ms |
| `energy_per_1k_tok` | energy over decode / tokens × 1000 | mWh |
| `sustained_decode_tok_per_sec` | decode tok/s after N minutes of continuous load | tok/s |
| quality proxy | see [§10](#10-open-questions) — unresolved | — |

All timing metrics are reported as `{p50, p90, runs}`.

## 6. The workload matrix & protocol

A 2×2 over prompt length × response length, isolating the two cost centers:

| | short response | long response |
|---|---|---|
| **short prompt** | overhead floor | sustained decode |
| **long prompt** | prefill / TTFT | end-to-end split |

- Prompt length drives **prefill** (→ TTFT, KV-cache fill).
- Response length drives **decode** (→ tok/s, thermal drift).

**Token counts must be pinned and exact** (target: prompt ∈ {64, 1024}, response ∈
{32, 512} tokens), which requires forcing output length ([§10](#10-open-questions)). A
fifth **sustained** workload (long response repeated for N minutes) captures thermal
throttling — the metric cloud benchmarks structurally cannot have.

Data-quality and comparability rules (labels, headline eligibility, cooldown gate) are in
[METHODOLOGY](METHODOLOGY.md).

Protocol: load build (record `load_time`, `model_size`, verify `sha256`) → discard ≥1
warm-up → run each workload N≥5 times with KV/chat state reset between runs → greedy /
temperature 0 → gate on charging state, low-power mode, thermal state (flag if not the
declared baseline) → report p50/p90.

## 7. Result trust model

Community-submitted results ([§4.5](#45-community-contribution-surfaces)) are only
credible with anti-gaming controls:

- Results must be emitted by the **official app build**, not hand-written.
- **Sanity cross-checks**: measured decode tok/s implies a memory bandwidth; flag
  results inconsistent with the claimed SoC.
- **Clustering**: many submissions for the same build+device should agree; outliers are
  flagged, not published.
- **Tiers**: `unverified` (single submission) → `clustered` (agrees across devices) →
  `maintainer-reproduced`. Never one undifferentiated leaderboard.
- **Radical transparency**: every raw record is published. For a solo OSS project
  without a consortium, transparency *is* the governance.

## 8. Result schema

Versioned JSON. The contract is the JSON Schema [`schema/result.v1.json`](../schema/result.v1.json)
(draft 2020-12, `schemaVersion: "1.0.0"`); a converted real record is in
[`schema/examples/run3.v1.json`](../schema/examples/run3.v1.json). Records written before v1
carry `0.1.0-draft`; they are legacy (kept, never edited), not invalid. Rule for every
nullable field: it is `null` only with an entry in `null_reasons` (principle 6: never fake a
field). Hardware and Arm fields are **as reported by the device**, never derived or inferred.

Existing fields (`build.*`, `device.*`, `thinking`, per-workload `ttft_ms`, `decode_tok_per_sec`,
`total_ms`, `et_*`, `thermal_state_*`, `generatedAt`) keep their meaning; v1 adds:

| Field | Meaning |
|---|---|
| `harness.{name,version,platform}` | harness name, its git sha (nullable), platform adapter id (`ios-executorch`) |
| `build.compute_unit` | `cpu \| gpu \| npu \| mixed \| unknown`; required; NPU/mixed never grouped with CPU |
| `build.build_type` | `debug \| release \| unknown`, of the harness binary |
| `build.runtime_flags.kleidiai` | `true`/`false` only if verified for this build, else `null` |
| `build.revision`, `build.runtime_version` | source-model commit (spec §3 `source_model@revision`); runtime version |
| `device.hardware.soc`, `soc_source` | SoC name as the OS reports it (null if it does not, e.g. iOS), and how it was obtained |
| `device.hardware.cpu_cores` | CPU clusters as reported: `count`, optional `name`/`part`/`max_freq_mhz` |
| `device.hardware.cpu_features`, `cpu_features_source` | feature strings exactly as the OS reports them (`/proc/cpuinfo` Features, `sysctl hw.optional.arm.*`), and the source |
| `device.hardware.{ram_gb,os,os_version,hw_id}` | RAM, OS, OS version, hardware id (`iPhone17,4`) |
| `labels` (record and per workload) | closed enum: `debug_build`, `throttled`, `single_unit`, `community_tier_artifact`, `sha_unverified`, `output_length_short` (rules in [METHODOLOGY](METHODOLOGY.md)) |
| `null_reasons` | map of field path to reason (record level: dotted path; per workload: field name) |
| workload `chat_template`, `max_new_tokens` | prompt template id used (EB-003); forced decode target |
| workload `prompt_tokens`, `prefill_tok_per_sec` | real prompt length (observer), `prompt_tokens / ttft`; nullable |
| workload `generated_tokens`, `peak_rss_mb` | `{p50,p90,runs}` (replaces `generated_tokens_median`) |

Deviation from EB-007's wording: `load_time_ms` stays on `build` (a per-load event, not a
per-workload one). `prompt_tokens` is a number, not a stat (it is the same on every run).

**Validation:** each run also captures ExecuTorch's `PyTorchObserver` telemetry and
records `et_*` alongside our own measurement. When both are present they should agree;
a divergence means our harness (or the observer) is wrong — the benchmark checks itself.
`tools/validate.py` checks records against the schema and the registry.

## 9. Current implementation vs. spec (honest gap table)

What the native iOS engine (`edgebench-ios/`, `EdgebenchEngine.swift`) emits today
(`schemaVersion: 0.1.0-draft`) vs. the v1 target:

| Spec item | Implemented? | Note |
|---|---|---|
| Prefill/decode separation (TTFT, decode tok/s) | ✅ | per-token timestamps, priming callback filtered |
| 2×2 workload matrix | ✅ | prompts, not token-pinned |
| N runs + p50/p90, warm-up discard | ✅ | 5 runs + 1 warm-up |
| `weights_sha256` measured + verified at load | ✅ | `sha256OfFile` |
| Environment gating (thermal/power/LPM) | ⚠️ | recorded per workload (start/end); not enforced as a gate (METHODOLOGY: manual) |
| `peak_rss` | ✅ | |
| Per-model chat template, `prompt_tokens` | ✅ | catalog `ChatTemplate`; observer `prompt_tokens`, null if not captured (EB-003; device-unverified) |
| Forced output length | ❌ | `ignore_eos` is not exposed by the Swift `Config` at ET 1.5.0; early stop is flagged, not prevented (EB-010) |
| Registry (models/artifacts split, tiers) | ⚠️ | files in `models/`; app catalog mirrors them by hand; Llama hash/revisions TODO |
| Schema v1 fields (`hardware`, `compute_unit`, `labels`, `null_reasons`, `harness`) | ❌ | schema exists; engine does not emit v1 yet (EB-011) |
| Pinned exact token counts | ❌ | text prompts only |
| Energy, sustained/thermal workload | ❌ | |
| Result trust model (verification tiers) | ❌ | design only |
| Quality proxy | ❌ | approach unresolved |

## 10. Open questions

### 10.1 Runtimes to support — DECIDED → see [§3.1](#31-supported-runtimes--measurement-path)
Tier 1 ExecuTorch/iOS, Tier 2 llama.cpp/GGUF (cross-platform), rest on demand.

### 10.2 Measurement approach — DECIDED → see [§3.1](#31-supported-runtimes--measurement-path)
Native core per platform, unified by the result schema; `react-native-executorch` is a
throwaway smoke test, dropped once the native iOS engine emits its first spec-compliant
result.

### 10.3 Quality proxy — OPEN
Perf without quality is half a benchmark, but the right on-device quality signal
(perplexity? task evals? which sets?) is unresolved.

## 11. Versioning

This spec is versioned independently (`vMAJOR.MINOR.PATCH-draft`). `schemaVersion` in
result records tracks it. Breaking changes to metric definitions or the schema bump
MINOR while in draft, MAJOR after `v1.0.0`.
