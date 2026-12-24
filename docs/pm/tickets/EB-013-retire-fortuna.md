---
id: EB-013
title: Retire Fortuna leftovers and stale docs
status: backlog
priority: P1
size: M
milestone: M3
labels: [repo, docs]
depends_on: [EB-002]
owner: elias-dzobo
---

## Context/why
A visitor today lands on a README for a finance app. `fortuna-ios/` (102 tracked files, a
React Native smoke test the spec says to drop), `docs/PRD.md`, `docs/DESIGN_SYSTEM.md`,
`docs/AI_DESIGN_PROMPT.md`, `docs/INIT.md`, and the fine-tune notebook all describe the
pre-pivot product. This blocks clarity and public launch.

## Scope
- Tag the current state `archive/fortuna-pre-pivot` (keeps history; nothing is lost).
- Remove from `main`: `fortuna-ios/`, `docs/PRD.md`, `docs/DESIGN_SYSTEM.md`, `docs/AI_DESIGN_PROMPT.md`, `docs/INIT.md`, `notebooks/Fortuna_Training_Pipeline.ipynb`. Keep `Qwen3_(0_6B)_Phone_Deployment.ipynb` only if the community-tier artifact entry still references it; otherwise move it under `archive/` notes.
- Move the local model files out of `fortuna-ios/model_server/` into the EB-004 directory first.
- Review `docs/EXECUTORCH_GUIDE.md` and `EXECUTORCH_INTEGRATION_SUMMARY.md`: keep if accurate for the native engine, otherwise remove.
- Mark `docs/LEARNING_ROADMAP.md` Phase 0 as done.
- Apply OD4 (rename repo) after removal.

## Acceptance criteria
- [ ] `git ls-files | grep -ci fortuna` returns only intentional references (listed in the ticket).
- [ ] Tag `archive/fortuna-pre-pivot` exists and points to the pre-removal commit.
- [ ] No doc on `main` describes the finance app.
- [ ] The iOS app still builds and loads Qwen3 after the move (models no longer under `fortuna-ios/`).

## Out of scope
Rewriting git history (no force-push, no filter-repo).

## Verification steps
1. `git ls-files | grep -i fortuna`
2. Build + load on device.

## Notes/links
Check that no tracked file contains secrets before the repo goes public (`fortuna-ios/.env.local` is untracked; confirm with `git ls-files`).
