---
id: EB-021
title: KleidiAI on/off controlled comparison in llama.cpp (design, run, write-up)
status: backlog
priority: P0
size: M
milestone: M4
labels: [android, methodology, arm, results]
depends_on: [EB-018, EB-020, EB-009]
owner: elias-dzobo
---

## Context/why
The most Arm-relevant question edgebench can answer this quarter: what does KleidiAI change
for small-LLM prefill and decode on a real phone? It is only meaningful as a controlled
experiment, so the design comes before the numbers.

## Scope
- Proceed only per EB-018's verdict. If KleidiAI cannot be isolated, deliver the write-up of *why*, with evidence. That is a valid outcome.
- Design (written before running): two builds from the same llama.cpp commit differing only in the KleidiAI setting (diff the build configs to prove it); same GGUF (sha256), same device, same thread count, same workloads; interleave A/B runs; cooldown gate; N at least 5 per arm; record `runtime_flags.kleidiai`.
- Hypothesis from first principles before running (which of prefill or decode should move, and why, given compute-bound vs bandwidth-bound).
- Results: v1 records for both arms, and `docs/results/kleidiai-onoff-<device>.md` with p50/p90, delta with spread, and the explanation.

## Acceptance criteria
- [ ] Build-config diff shows exactly one difference (or the doc lists every difference).
- [ ] Both arms' records validate and carry the same `weights_sha256`.
- [ ] Write-up states the hypothesis, the result, and whether the delta exceeds run-to-run spread.
- [ ] No claim about which kernels ran without build or runtime evidence cited.

## Out of scope
Multiple devices; SME2-specific claims unless the device reports SME2 and evidence shows it is used.

## Verification steps
1. Owner reruns one arm and lands within the reported p90 band.

## Notes/links
Depends on R2 in the risk register.
