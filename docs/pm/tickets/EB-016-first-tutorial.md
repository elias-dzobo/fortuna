---
id: EB-016
title: Publish first tutorial "Benchmarking an LLM on a phone, honestly"
status: backlog
priority: P1
size: M
milestone: M3
labels: [teach, docs]
depends_on: [EB-009, EB-012]
owner: elias-dzobo
---

## Context/why
Teach pillar, built from real material: the Run 1 to 3 story (flat 1.9 tok/s, diagnosed
as the missing fused SDPA/KV cache, fixed to 126 tok/s, explained by the bandwidth
ceiling) is a strong first-principles lesson and it is already measured.

## Scope
- A tutorial (in-repo `docs/tutorials/01-honest-phone-benchmark.md`, cross-posted wherever the owner chooses) covering: prefill vs decode, the bandwidth ceiling, the debugging story with the real records, thermal confounds, and how to reproduce with edgebench.
- Every number links to a committed record.

## Acceptance criteria
- [ ] Every number in the tutorial appears in a committed record or the LEARNING_ROADMAP log (spot-check 5).
- [ ] Reviewed by one other person for clarity (name in notes).
- [ ] Published by the owner (link in notes).

## Out of scope
Arm Learning Path format (EB-023).

## Verification steps
1. Grep each number in the tutorial against `results/`.

## Notes/links
Publishing is the owner's action.
