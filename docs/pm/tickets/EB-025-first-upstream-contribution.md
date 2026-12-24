---
id: EB-025
title: File first upstream contribution (repro issue or docs PR) from a real finding
status: backlog
priority: P1
size: S
milestone: M5
labels: [enable]
depends_on: [EB-012]
owner: elias-dzobo
---

## Context/why
Enable pillar. The cheapest credible contribution is a docs fix or a reproducible
performance/repro issue drawn from something edgebench actually hit. Not kernel code.

## Scope
Pick one, after checking it is not already documented or reported upstream (search issues
and docs; record the searches):
- ExecuTorch iOS docs: the `-all_load` linker requirement (an unregistered backend shows as `Error::NotFound (0x20)`), if missing.
- ExecuTorch LLM export: the fused SDPA custom op silently missing in a mismatched torch env leads to flat ~1.9 tok/s decode (Run 1/2 vs Run 3), with the clean-venv fix.
- A llama.cpp or KleidiAI docs gap found in EB-018.

## Acceptance criteria
- [ ] Notes list the upstream searches done (queries plus links) showing it is new.
- [ ] Issue or PR contains a minimal repro or exact steps and links to edgebench records.
- [ ] Owner submits it (posting is the owner's action); link recorded.

## Out of scope
Kernel or performance code contributions.

## Verification steps
1. Link resolves; content matches the notes.

## Notes/links
Candidates come from commits `0862d24` (-all_load) and `ef5ee19`/`852a534` (fused SDPA).
