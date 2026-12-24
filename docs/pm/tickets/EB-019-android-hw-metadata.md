---
id: EB-019
title: Capture Android hardware metadata into the schema v1 hardware block
status: backlog
priority: P0
size: S
milestone: M4
labels: [android, schema, arm]
depends_on: [EB-007, EB-018]
owner: elias-dzobo
---

## Context/why
The advisor's plan rightly asks for SoC, core configuration, Arm features, RAM, thermal,
OS. Android exposes most of it via adb without root. This is the metadata that makes
Arm-feature results interpretable.

## Scope
- `scripts/android/device_info.py` (stdlib): over adb collect `ro.product.model`, `ro.soc.manufacturer`/`ro.soc.model` (null if absent), `/proc/cpuinfo` (per-core `CPU part`, `Features`), per-core max freq from `/sys/devices/system/cpu/cpu*/cpufreq/cpuinfo_max_freq`, `MemTotal`, Android version and API level, a thermal reading (`dumpsys thermalservice` status if available), battery and charging state.
- Emit the v1 `device` object; raw strings kept verbatim; no mapping of CPU part numbers to marketing names unless from a cited table.

## Acceptance criteria
- [ ] Output validates as the `device` sub-schema of v1.
- [ ] `cpu_features` equals the device's `Features` line verbatim (diff it).
- [ ] Missing properties produce null with a reason, never a guess.

## Out of scope
Root-only data; power measurement.

## Verification steps
1. `adb shell cat /proc/cpuinfo | grep Features | head -1` compared with the JSON.

## Notes/links
Thermal-state semantics differ from iOS `ProcessInfo.thermalState`; METHODOLOGY must say how they map (or that they do not).
