# edgebench PM system

Plain markdown in the repo. No external tools. Git history is the audit log.

## Layout

```
docs/pm/
  README.md      this file: how the system works
  VISION.md      mission, positioning, what edgebench is / is not, success metrics
  ROADMAP.md     milestones, dates, exit criteria, Now/Next/Later, risks, open decisions
  STATUS.md      honest current state + gap analysis (update weekly)
  BOARD.md       GENERATED from tickets/ — never edit by hand
  tickets/       one file per ticket: EB-###-slug.md
  tools/board.py regenerates BOARD.md (stdlib only): python3 docs/pm/tools/board.py
```

Ticket ids are assigned in intended execution order. New tickets take the next free id;
ids are never reused.

## Ticket frontmatter

```yaml
---
id: EB-012
title: Short imperative title
status: backlog        # see lifecycle
priority: P1
size: M
milestone: M2
labels: [harness, ios]
depends_on: [EB-003, EB-005]
owner: elias-dzobo
---
```

Body sections: Context/why, Scope, Acceptance criteria, Out of scope, Verification steps,
Notes/links.

## Lifecycle (status values)

| Status | Meaning |
|---|---|
| `backlog` | captured, not yet ready to start |
| `ready` | meets the Definition of Ready; can be picked up now |
| `in-progress` | being worked; keep at most 2 at once |
| `blocked` | cannot progress; the body says on what (a ticket, a device, a decision) |
| `in-review` | work done; waiting on the owner's check against the acceptance criteria |
| `done` | meets the Definition of Done |

## Priority

- **P0**: the milestone fails without it.
- **P1**: needed for the milestone to be credible; can slip a week.
- **P2**: valuable; first thing cut under time pressure.
- **P3**: nice to have; parked unless free time appears.

## Size (part-time hours, rough)

- **S**: up to 4 h (one sitting)
- **M**: 4 to 12 h (a few evenings)
- **L**: 12 to 30 h (one to two weeks part-time). Anything bigger is split, or starts with a spike.

## Labels

`harness`, `ios`, `android`, `runtime`, `schema`, `methodology`, `results`, `registry`,
`repo`, `docs`, `teach`, `enable`, `outreach`, `spike`, `arm`.

## Definition of Ready

- Context says why now, and which milestone it serves.
- Acceptance criteria are testable by someone other than the author.
- Dependencies are `done`, or the ticket says what it can do without them.
- Any fact it relies on that is not verified in this repo is marked **unverified**, with
  a verification step.
- Fits in L or smaller.

## Definition of Done

- Every acceptance criterion is checked and the check is written in the ticket (command,
  file, commit).
- Any result produced is **schema-valid** (`tools/validate.py` passes once EB-008 lands).
- Any performance number was **measured on a physical device**, with its labels intact
  (debug, throttled, thermal state). No simulator or emulator numbers.
- Claims are **verified against the real artifact**: the sha256 of the file actually run,
  the record actually emitted, the doc page actually read. Not memory, not a proxy.
- Docs touched by the change are updated (registry, STATUS, README if user-facing).
- Status set to `done`; `BOARD.md` regenerated.

## Weekly cadence (about 30 minutes, Sunday)

1. Update the status of each ticket you touched; write blockers into the ticket body.
2. Run `python3 docs/pm/tools/board.py`.
3. Update `STATUS.md`: what moved, what is blocked, whether the current milestone date
   still holds. If it does not, change the date in `ROADMAP.md` and record why.
4. Pick the next week's tickets (at most 2 `in-progress`) and promote the next
   `backlog` tickets that meet the Definition of Ready to `ready`.
5. Commit: `pm: week of YYYY-MM-DD`.

At each milestone date: check the exit criteria in `ROADMAP.md`, write a three-line
retro in `STATUS.md`, and re-plan the next milestone.
