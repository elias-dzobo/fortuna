---
id: EB-009
title: Write docs/METHODOLOGY.md (data quality and comparability rules)
status: in-review
priority: P0
size: M
milestone: M1
labels: [methodology, docs]
depends_on: []
owner: elias-dzobo
---

## Context/why
Run 3 showed a ~24% decode drop on the same workload when hot (84 vs 64 tok/s lp-sr). A
public benchmark needs written rules that decide which numbers can be compared and which
are headline-eligible. Outreach and the Learning Path depend on this doc.

## Scope
One doc, at most about 3 pages:
- Metric definitions (link spec §5) and what each harness actually measures, including known definitional differences per runtime.
- Protocol: Release build only for published numbers; cooldown gate (start each workload at `nominal`, wait otherwise); power state recorded; N=5 plus 1 warm-up; greedy decoding.
- Labels (from EB-007) and the rule: headline numbers carry no `debug_build`, `throttled`, `sha_unverified`, or `output_length_short` labels.
- Comparability rules: same `source_model@revision` and labelled quant for cross-runtime comparisons; **CPU, GPU, NPU results never on one axis**; an NPU result is not evidence of Arm CPU optimization; iPhone XNNPACK = Arm-architecture CPU result, not evidence about KleidiAI or Arm IP.
- What is not measured and why (energy is `null` unless a verified source exists; quality proxy open).
- Explaining a number: the bandwidth-ceiling check (eq. 1 in LEARNING_ROADMAP) as a sanity test.

## Acceptance criteria
- [ ] `docs/METHODOLOGY.md` merged and linked from the spec and README.
- [ ] Each rule maps to a field or label in schema v1, or is explicitly marked "manual".
- [ ] Re-reading Run 3 under these rules: the doc states which of its 4 rows are headline-eligible (expected: sp-sr only).

## Out of scope
Community trust model details (spec §7 stays; EB-026).

## Verification steps
1. Cross-check each label in `schema/result.v1.json` appears in the doc.
2. Owner applies the rules to Run 3 and gets the same answer the doc states.

## Notes/links
`docs/LEARNING_ROADMAP.md` results log and "RESOLVED" analysis.

## Result
Done (agent, 2026-11-14).

File: `docs/METHODOLOGY.md` (about 2.5 pages), linked from spec §6 and from `edgebench-ios/README.md` (the root `README.md` is still the Fortuna app; EB-014 rewrites it). Sections: what is measured (and the definitional caveat per runtime), protocol, labels, comparability, explaining a number, Run 3 re-read.

Verified:
- Every label in `schema/result.v1.json` appears in the doc (script check: all six `True`).
- Each rule maps to a field/label or is marked **manual** (cooldown gate, power state, N=5/warm-up/greedy).
- The "checked" rules are the ones `tools/validate.py` really enforces (`sha_unverified`, `community_tier_artifact`, `debug_build`, `output_length_short`, `throttled`), tested in its self-test.

**Premise corrected:** the ticket expects sp-sr to be Run 3's one headline-eligible row. Under the rules it is not, and **none of the four rows is**: sp-sr decoded 16 of 32 tokens (`output_length_short`), and the Run 3 records contain neither the build type nor per-workload thermal state (only a record-level `serious` at write time). The doc says so in section 6. Consequence for the plan: the "one honest number" for the README (EB-014) needs the EB-012 re-run on a schema-v1 harness, and ideally a different sp-sr prompt (EB-010 recommendation).

Caveats to review: the 60 GB/s A18 bandwidth is the roadmap's estimate, not a measurement (the doc says ±30% and an assumption); llama.cpp metric definitions are intentionally not described yet (to be read in EB-018); the 90% threshold comes from the ticket.

Owner: apply the section 4/6 rules to Run 3 yourself and confirm you reach the same answer (acceptance criterion 3).
