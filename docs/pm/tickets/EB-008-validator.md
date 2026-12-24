---
id: EB-008
title: Add tools/validate.py for results and registry
status: in-review
priority: P0
size: S
milestone: M1
labels: [schema, registry, results]
depends_on: [EB-007]
owner: elias-dzobo
---

## Context/why
"Schema-valid" is in the Definition of Done. It needs a command, not a judgment call.

## Scope
- `tools/validate.py`: validates every `results/**/*.json` against the schema named by its `schemaVersion` (v1 file; pre-v1 records are reported as `legacy`, not failed).
- Registry checks: every artifact's `model` exists in `models.yaml`; `gold` artifacts have a non-null `recipe` that exists on disk, and no `TODO` in `sha256`, `size_bytes`, or source `revision`; every result's `build.artifact_id` exists in `artifacts.yaml` and its `weights_sha256` matches the registry.
- Dependencies pinned in `tools/requirements.txt` (`jsonschema`, `pyyaml`). Nothing else.
- Include a small self-test: one known-bad record in `tools/testdata/` that must fail.

## Acceptance criteria
- [ ] `python3 tools/validate.py` exits 0 on the repo after EB-002/005/006 land, and non-zero on `tools/testdata/bad_record.json`.
- [ ] A gold artifact with `sha256: TODO` makes it fail with a message naming the artifact id.
- [ ] Output lists counts: valid, legacy, invalid.

## Out of scope
CI wiring (add a GitHub Action in EB-014 if cheap).

## Verification steps
1. `python3 tools/validate.py; echo $?`
2. `python3 tools/validate.py tools/testdata/bad_record.json; echo $?` returns non-zero.

## Notes/links
Can start before EB-007 closes: the registry checks need no schema. Expected to fail today on Llama `TODO`s. That failure is the point until EB-005 closes.

## Result
Done (agent, 2026-11-14).

Files: `tools/validate.py` (stdlib + `jsonschema` + `pyyaml`), `tools/requirements.txt`, `tools/testdata/bad_record.json`.

Behaviour: no args = every `results/**/*.json` + registry checks; with paths = just those records. Pre-v1 records count as `legacy`; `superseded/` records are never matched against the registry. v1 records get the schema check plus semantic label checks (`sha_unverified`, `community_tier_artifact`, `debug_build`, `output_length_short` = generated p50 under 90% of `max_new_tokens`, `throttled`, workload labels subset of record labels). Registry: artifact model exists; gold needs an on-disk recipe and no `TODO` in file/tokenizer `sha256`/`size_bytes` or the model's source `revision`; each (non-superseded) record's `artifact_id` must exist and `weights_sha256` must equal the registry.

Verified (run for real):
- `python3 tools/validate.py --self-test` → `self-test ok` (bad record rejected; example accepted; a gold artifact with `sha256: TODO` names its artifact id; missing label caught).
- `python3 tools/validate.py` → exit 1 today, `records: valid 0, legacy 4, invalid 0; registry problems: 6`, all `TODO`s (Qwen3 model revision; Llama sha256, size, tokenizer sha256/size, revision). Expected until EB-005/EB-006 land; this is the point of the ticket.
- `python3 tools/validate.py tools/testdata/bad_record.json` → exit 1 with two named errors.
- Legacy Run 3 records pass the registry match (`07786b55…`).

Acceptance "exits 0 on the repo after EB-002/005/006 land" cannot be shown until those pass the owner steps. Needs `pip install -r tools/requirements.txt`.
