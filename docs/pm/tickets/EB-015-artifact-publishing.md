---
id: EB-015
title: Document artifact reproduction and publish artifacts where licences allow
status: backlog
priority: P1
size: M
milestone: M3
labels: [registry, repo]
depends_on: [EB-005, EB-006]
owner: elias-dzobo
---

## Context/why
All `file.hf_repo` fields are `TODO`. Reproducibility today means "rerun the recipe on
Colab". Fine, if documented. Redistributing Llama/Gemma-derived files has licence
conditions that are **unverified** here.

## Scope
- Read the licence of each source model (Qwen3, Llama 3.2, 3rd family) at its pinned revision; record in `models.yaml` a `licence` field and whether derived-artifact redistribution is permitted and under what conditions (quote the clause location, not memory).
- Per OD6: create an HF repo for permitted artifacts and fill `hf_repo`; for the others, set `hf_repo: null` with `redistribution: recipe-only` and a reason.
- `docs/REPRODUCE.md`: Colab steps per recipe, expected sha256, and the honest note that bit-identical rebuilds are expected only with the pinned environment (verify by rebuilding one artifact and comparing sha256).

## Acceptance criteria
- [ ] Every model has a `licence` field with a source link.
- [ ] No artifact is published whose licence check is incomplete.
- [ ] One artifact rebuilt from its recipe: sha256 matches, or the mismatch is documented as "recipe reproducible, not bit-identical".

## Out of scope
A standard model set beyond the 3 models.

## Verification steps
1. `python3 tools/validate.py` (extend it to require `licence`).
2. Download a published artifact and `shasum -a 256` it.

## Notes/links
Old Phase 2 tasks 3 to 4, reduced.
