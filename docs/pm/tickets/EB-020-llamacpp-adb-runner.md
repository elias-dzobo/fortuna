---
id: EB-020
title: Host-driven llama.cpp adb runner emitting schema v1 records
status: backlog
priority: P0
size: L
milestone: M4
labels: [android, runtime, harness, results]
depends_on: [EB-018, EB-019, EB-008]
owner: elias-dzobo
---

## Context/why
The second adapter (spec §3.1 Tier 2), as a host script, not an app (roadmap D1). Produces
the first Android results.

## Scope
- `scripts/android/run_llamacpp.py`: pushes binary and GGUF, verifies the GGUF sha256 on device (`sha256sum` over adb) against the registry, runs the 2x2 workload equivalent (same prompt classes and target token counts, greedy, N=5 plus 1 warm-up), applies the cooldown gate using EB-019's thermal reading, parses output per EB-018's metric mapping, writes v1 records to `results/android/...`.
- Registry: add GGUF artifact entries for Qwen3-0.6B (and one more model if time allows) with `runtime: llama.cpp`, pinned commit, quant labelled (for example `Q4_0`), `compute_unit: cpu`, provenance tier (`gold` if converted by our recipe, `community` if downloaded).
- `harness.version` = edgebench git sha + llama.cpp commit.

## Acceptance criteria
- [ ] At least one v1 record from a physical Arm Android phone in `results/android/`; `tools/validate.py` passes.
- [ ] sha256 verified on device and recorded as `weights_sha256_verified: true`.
- [ ] Metrics llama.cpp cannot provide per spec definition are null with reasons (none estimated).
- [ ] A rerun on the same device gives decode p50 within 10% (repeatability check recorded).

## Out of scope
Android app; ExecuTorch on Android; GPU/NPU.

## Verification steps
1. `python3 tools/validate.py`
2. Rerun and compare p50s.

## Notes/links
If EB-018 sizes this above L, split into "runner" and "registry + recipe".
