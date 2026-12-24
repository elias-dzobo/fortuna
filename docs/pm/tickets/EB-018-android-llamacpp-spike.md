---
id: EB-018
title: "Spike: llama.cpp on an Arm Android phone via adb (metrics and KleidiAI controllability)"
status: backlog
priority: P0
size: M
milestone: M4
labels: [android, runtime, spike, arm]
depends_on: [EB-007]
owner: elias-dzobo
---

## Context/why
Roadmap D1 makes Android + llama.cpp the second platform. Three facts are **unverified** and
decide the rest of M4: (1) which spec metrics llama.cpp's tools expose and how they are
defined; (2) whether KleidiAI is integrated in llama.cpp's CPU backend, how it is enabled
(build option and/or runtime), and whether it can be switched off with everything else
held constant; (3) which CPU features the target phone reports (dotprod, i8mm, SVE, SME2).
Timebox: 10 h.

## Scope
- Blocked on OD1 (a physical Arm Android phone with USB debugging).
- Cross-compile llama.cpp for `arm64-v8a` with the Android NDK on the dev Mac; pin the llama.cpp commit.
- Push a GGUF of **Qwen3-0.6B from the same `source@revision`** as the iOS build; run `llama-bench` and `llama-cli` (or whatever the pinned commit provides) over adb.
- Read llama.cpp's build docs and the KleidiAI docs at the pinned commit for the KleidiAI option; record exact URLs and lines. Check the build output and runtime log for evidence that KleidiAI kernels are compiled in and used.
- Map each spec §5 metric to a source in llama.cpp output, or `null` plus reason, and note definitional differences (for example pp/tg throughput vs our TTFT).

## Acceptance criteria
- [ ] Findings written in this ticket: pinned llama.cpp commit, NDK version, device model, `/proc/cpuinfo` Features line, `getprop ro.soc.model` (or null).
- [ ] Metric mapping table (spec metric -> llama.cpp source -> same definition? yes/no/how).
- [ ] KleidiAI verdict, one of: "toggle-able in isolation via X (evidence)", "always on when built for this CPU (evidence)", "not used on this CPU (evidence)", or "could not determine". Each verdict cites docs and build/runtime evidence.
- [ ] Go/no-go for EB-020 and EB-021 with revised sizes.

## Out of scope
An Android app; GPU/NPU backends; schema emission (EB-020).

## Verification steps
1. Owner re-runs one `llama-bench` command from the notes and gets numbers within 10%.

## Notes/links
Findings: (fill in)
