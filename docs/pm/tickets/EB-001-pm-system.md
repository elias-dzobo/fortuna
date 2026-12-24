---
id: EB-001
title: Adopt repo-native PM system and 90-day roadmap
status: in-review
priority: P0
size: S
milestone: M0
labels: [docs, repo]
depends_on: []
owner: elias-dzobo
---

## Context/why
There is a phase map (`docs/PROJECT_PHASES.md`) but no backlog, status, or cadence. The Arm
ambassador goal adds Teach/Enable work that will crowd out Build unless it is planned.

## Scope
- `docs/pm/` README, VISION, ROADMAP, STATUS, BOARD, tickets, `tools/board.py`.
- One pointer line at the top of `docs/PROJECT_PHASES.md`.

## Acceptance criteria
- [ ] Owner has read ROADMAP decisions D1 to D5 and answered or deferred OD1 to OD8 (answers written into ROADMAP).
- [ ] `python3 docs/pm/tools/board.py` regenerates `BOARD.md` with no diff on a clean tree.
- [ ] Every ticket file has all frontmatter keys and the six body sections.

## Out of scope
Changing code; re-planning beyond 2027-02-12.

## Verification steps
1. `python3 docs/pm/tools/board.py && git diff --exit-code docs/pm/BOARD.md`
2. Read ROADMAP "Open decisions"; each row has an answer or a new date.

## Notes/links
Created 2026-11-14 by the PM pass. Commit when accepted: `pm: adopt PM system`.
