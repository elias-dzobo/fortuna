---
id: EB-002
title: Recover Run 3 raw record and create committed results/ layout
status: in-review
priority: P0
size: S
milestone: M0
labels: [results, methodology]
depends_on: []
owner: elias-dzobo
---

## Context/why
The only good number (Run 3, 2026-10-15, decode 126 tok/s sp-sr) exists only as a row in
`docs/LEARNING_ROADMAP.md`. Its raw JSON is not in git and not on disk; the only records on
disk are the broken Run 1/2 files inside gitignored `.xcappdata` dumps. "Never fake a
field" requires every published number to trace to a raw record.

## Scope
- Create `results/ios/<hw_machine>/<artifact_id>/<generatedAt>.json` (one file per run record) and a short `results/README.md` describing the layout.
- Pull the Run 3 JSON from the iPhone (Xcode, Devices and Simulators, Download Container, `Documents/edgebench_runs/`). If it is gone, say so in `results/README.md` and mark the LEARNING_ROADMAP row "raw record lost; superseded by EB-012".
- Commit the Run 1/2 records too, under `results/ios/.../superseded/`, labelled as broken-KV-cache builds (sha `f9c4c451…`). They are honest history.

## Acceptance criteria
- [ ] `results/` exists in git with the layout documented.
- [ ] Either the Run 3 record (sha256 `07786b55…` in `build.weights_sha256`) is committed, or its loss is documented in two places (results README and the LEARNING_ROADMAP row).
- [ ] No `.xcappdata` container is committed (only extracted JSON).

## Out of scope
Schema changes (EB-007); re-running benchmarks (EB-012).

## Verification steps
1. `git ls-files results/`
2. `python3 -c "import json,sys; r=json.load(open(sys.argv[1])); print(r['build']['weights_sha256'], r['generatedAt'])" <run3.json>` shows `07786b55…` and a 2026-10-15 timestamp.

## Notes/links
On-disk Oct 4 records: `fortuna-ios/model_server/*.xcappdata/AppData/Documents/edgebench_runs/`.

## Result
**Premise correction:** the ticket says the Run 3 JSON is not on disk. It is: two Xcode container
dumps from 2026-10-15 are in `~/Downloads/io.github.elias-dzobo.edgebench 2026-10-15 23.07…` and
`…23.11…`.xcappdata. Nothing was lost.

Done (agent, 2026-11-14):
- `results/README.md` (layout, per-file table with sha256, caveats).
- `results/ios/iPhone17,4/qwen3-0.6b.8da4w.executorch.gold/2026-10-15T23-11-27Z.json` = Run 3 (126/59/64/43), plus `2026-10-15T23-06-19Z.json` (earlier suite, lp-sr 84 tok/s), plus Run 1/2 under `superseded/`. Copied byte-for-byte; `shasum -a 256` of each copy matches its source.
- `docs/LEARNING_ROADMAP.md` Run 3 row now points to the raw record.

Verified: `build.weights_sha256` = `07786b553d96…` (equals `shasum` of `~/Downloads/qwen3_0_6b_8da4w_et150_sdpa.pte`), `generatedAt` 2026-10-15; no `.xcappdata` in the change; `git check-ignore` does not ignore `results/`.

New findings recorded in `results/README.md`: (1) Run 3 records have no per-workload thermal fields and only record-level `thermal_state: serious`, and no build-type field; (2) Run 3 sp-sr generated 16 of 32 tokens (see EB-010), so the headline 126 tok/s is a 16-token window. This affects EB-009's expectation "sp-sr is headline-eligible".

Owner: review and `git add results/ docs/LEARNING_ROADMAP.md` (not committed by the agent).
