---
id: EB-011
title: iOS engine emits schema v1 records (hardware block, compute unit, labels)
status: backlog
priority: P0
size: M
milestone: M2
labels: [harness, ios, schema, arm]
depends_on: [EB-007, EB-008, EB-010]
owner: elias-dzobo
---

## Context/why
Schema v1 is only useful once the real harness emits it.

## Scope
- Update `RunRecord`/`DeviceInfo`/`BuildInfo` to v1 field names.
- `soc`: from a small checked-in table `hw_id -> SoC` (for example `iPhone17,4 -> A18`), with `soc_source: "maintainer table"`; unknown ids give null with a reason.
- `cpu_features`: read the `hw.optional.arm.*` sysctl keys available to an app on device; record exactly what is returned. If the sandbox blocks them, `null` with a reason.
- `compute_unit: "cpu"` for XNNPACK builds; `build_type` from `#if DEBUG`; `harness.version` = git sha baked at build time.
- Compute labels automatically (`debug_build`, `throttled`, `sha_unverified`, `output_length_short`, `single_unit`).

## Acceptance criteria
- [ ] A record produced on the iPhone validates with `tools/validate.py` as v1.
- [ ] A Debug build record carries `debug_build`; a run started at `fair` carries `throttled` (test by running right after a long workload).
- [ ] `cpu_features` contains values read on device, or null with a reason. Nothing hardcoded.

## Out of scope
Android (EB-019/020).

## Verification steps
1. Run sp-sr in Release and in Debug; validate both; inspect labels.

## Notes/links
Which sysctl keys exist on iOS 18 is **unverified**; this ticket verifies it.
