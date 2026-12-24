---
id: EB-012
title: Run the full matrix on 3 models on iPhone and audit for structural change
status: backlog
priority: P0
size: M
milestone: M2
labels: [results, ios, methodology]
depends_on: [EB-003, EB-005, EB-006, EB-009, EB-011]
owner: elias-dzobo
---

## Context/why
This is the old Phase 1 exit (M1 in PROJECT_PHASES): at least 3 models, at least 2 sizes, at
least 2 families, through the same harness, each a schema-valid record.

## Scope
- Release build, per METHODOLOGY: each workload starts at `nominal` (cool down between), on battery or charger as declared, N=5 plus 1 warm-up.
- Run all 4 workloads for Qwen3-0.6B, Llama-3.2-1B, 3rd family. Commit records to `results/`.
- Write `docs/pm/notes/M2-generality-audit.md`: every file changed per model since `42cf2e9`, classified as data-only (catalog entry, registry, recipe) or structural (engine/schema code). Each structural change is either fixed generically or listed as a known limitation.
- Add the three sp-sr numbers, each with a one-line bandwidth-ceiling explanation, to the LEARNING_ROADMAP results log.

## Acceptance criteria
- [ ] 3 v1 records committed; `tools/validate.py` exits 0.
- [ ] Every workload in every record has `thermal_state_start: nominal`, or the record carries `throttled` and is excluded from the headline.
- [ ] Audit note exists, and states "zero structural change" or lists exceptions.
- [ ] Each model's sp-sr decode number is explained against eq. 1 (model bytes / bandwidth).

## Out of scope
Cross-device or cross-runtime comparisons.

## Verification steps
1. `python3 tools/validate.py`
2. `git diff 42cf2e9 --stat -- edgebench-ios/` reviewed against the audit note.

## Notes/links
The audit note is the one allowed exception to "PM files only under docs/pm".
