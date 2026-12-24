---
id: EB-007
title: Define result schema v1 as a JSON Schema with hardware and Arm metadata
status: in-review
priority: P0
size: M
milestone: M1
labels: [schema, methodology, arm]
depends_on: []
owner: elias-dzobo
---

## Context/why
The schema today is implicit in Swift structs (`schemaVersion: "0.1.0-draft"`). A second
platform (Android) and any public results need a portable, machine-checkable contract.
It must carry the metadata that makes Arm comparisons honest.

## Scope
Write `schema/result.v1.json` (JSON Schema draft 2020-12) and update spec §8. Add, keeping
existing fields:
- `device.hardware`: `soc` (string or null), `soc_source` (how it was obtained), `cpu_cores` (list of clusters: count, part/name if reported, max freq if reported), `cpu_features` (list of strings **exactly as the OS reports them**, for example `/proc/cpuinfo` Features or `sysctl hw.optional.arm.*`), `ram_gb`, `os`, `os_version`, `hw_id`.
- `build.compute_unit`: enum `cpu | gpu | npu | mixed | unknown`. Required. NPU or mixed records must never be grouped with CPU records.
- `build.runtime_flags`: object, for example `{ "kleidiai": true | false | null }`, plus `build_type` (`debug | release`) of the harness.
- `labels`: list from a closed enum: `debug_build`, `throttled` (any workload not starting at `nominal`), `single_unit`, `community_tier_artifact`, `sha_unverified`, `output_length_short` (EB-010).
- Per workload: `prompt_tokens`, `generated_tokens`, `prefill_tok_per_sec`, `load_time_ms` and `peak_rss_mb` as `{p50,p90,runs}` or null with `null_reasons`.
- `null_reasons`: map of field to reason string (spec principle 6).
- `harness`: `name`, `version` (git sha), `platform` adapter id.
- `schemaVersion: "1.0.0"`.

## Acceptance criteria
- [ ] `schema/result.v1.json` exists and is valid JSON Schema (validated by the `jsonschema` package's meta-schema check).
- [ ] A hand-converted copy of one existing record (Run 3, or Run 2 if Run 3 is lost) validates against it.
- [ ] Spec §8 points to the file and documents each new field in one line; spec §9 gap table updated to describe the native engine, not `BenchmarkScreen.tsx`.
- [ ] Every Arm feature or SoC field is defined as "as reported by the device", with no derived claims.

## Out of scope
Emitting v1 from the app (EB-011) or Android (EB-020); a quality metric.

## Verification steps
1. `python3 -c "import json,jsonschema; s=json.load(open('schema/result.v1.json')); jsonschema.Draft202012Validator.check_schema(s)"`
2. Validate the converted example record (EB-008 tool once it exists).

## Notes/links
Which `sysctl hw.optional.arm.FEAT_*` keys iOS exposes to apps is **unverified**. Check on device in EB-011 before relying on it.

## Result
Done (agent, 2026-11-14).

Files: `schema/result.v1.json` (draft 2020-12; closed label enum; every nullable field requires a `null_reasons` entry via `if/then`), `schema/examples/run3.v1.json` (Run 3 record converted by a script that only maps fields and writes explicit `null` + reason where the old record had no data), `docs/EDGEBENCH_SPEC.md` §8 rewritten (points to the schema; one line per new field) and §9 rewritten for the native engine.

Verified:
- `jsonschema.Draft202012Validator.check_schema` passes.
- Example validates with zero errors; a copy with an invalid `compute_unit` and a missing null reason fails with both messages.
- Every Arm/SoC field is defined "as reported by the device" in the schema descriptions and spec; `soc` is `null` for iPhone17,4 with reason (iOS does not report an SoC name; no mapping from `hw_id` is made).

Decisions and deviations (please review):
- `load_time_ms` stays on `build` (one per load), not per workload. `prompt_tokens` is a number (same every run). `generated_tokens` is `{p50,p90,runs}` and `p90` may be `null` only for converted legacy records, because Run 3 kept only the median; I did not invent a p90.
- `build.build_type` added as a field of `build` (enum `debug|release|unknown`); `unknown` exists because no pre-v1 record says which it was. `max_new_tokens` added per workload (needed to compute `output_length_short`).
- Labels exist at record and per-workload level; the validator (EB-008) enforces that forced labels are present.
- Example conversion facts taken from the registry, not the record: `runtime_version` "1.5.0", `compute_unit` "cpu" (XNNPACK is the CPU backend). `revision`, `harness.version`, `kleidiai`, `cpu_*` are null with reasons.
- `sysctl hw.optional.arm.*` keys visible to iOS apps remain **unverified** (EB-011 device check).
