---
id: EB-022
title: Static results page generated from results/ (maintainer-run only)
status: backlog
priority: P1
size: M
milestone: M5
labels: [results, repo]
depends_on: [EB-012, EB-020]
owner: elias-dzobo
---

## Context/why
The advisor asks for a public dashboard. Per D2 it shows maintainer-run data only, with
labels visible, not a community leaderboard.

## Scope
- `tools/build_site.py` (stdlib): reads every valid v1 record and writes one static `site/index.html` (inline JS, no framework) with a table filterable by device, SoC, model, quant, runtime, compute unit, and labels; each row links to its raw JSON and sha256.
- CPU, GPU, NPU rows are never merged into one ranking; throttled or debug rows hidden by default with a toggle.
- Publish via GitHub Pages (owner enables it).

## Acceptance criteria
- [ ] Every row's numbers equal its source record (script self-check: round-trip assert).
- [ ] Filters work for each listed dimension (manual check, recorded).
- [ ] Page states "maintainer-run results; community submissions not yet open".

## Out of scope
Submissions, accounts, verification tiers.

## Verification steps
1. `python3 tools/build_site.py && open site/index.html`

## Notes/links
Invalid records are skipped with a printed warning, never shown.
