---
id: EB-014
title: Public-readiness pack (LICENSE, README with one honest number, CONTRIBUTING, templates)
status: backlog
priority: P0
size: M
milestone: M3
labels: [repo, docs]
depends_on: [EB-012, EB-013]
owner: elias-dzobo
---

## Context/why
Old Phase 5 task 1. The README is the pitch: it should lead with one reproducible number
and the method behind it, not a feature list.

## Scope
- `LICENSE` per OD5 (recommended Apache-2.0).
- `README.md`: one sentence of what edgebench is (independent OSS; not Arm-affiliated); **one headline number** from a committed, label-free record (for example Qwen3-0.6B sp-sr decode on iPhone 16 Plus), with link to the raw JSON, the sha256, and a "reproduce it" section (fetch, build, run). Then the architecture in 5 lines, status, and roadmap link.
- `CONTRIBUTING.md`: the three surfaces from spec §4.5, with only "propose a model" and "contribute an artifact" open now; results submissions marked "not yet open, see roadmap D2".
- `.github/ISSUE_TEMPLATE/model-request.yml` (model, hf_repo, revision, why) and `bug.yml`.
- Optional, if under 1 h: a GitHub Action that runs `tools/validate.py`.

## Acceptance criteria
- [ ] Headline number in README equals the value in the linked committed record (exact digits).
- [ ] A person who has not seen the repo can follow "reproduce it" to a verified-sha load (owner asks one person, or follows it from a fresh clone).
- [ ] GitHub's community profile shows License, README, Contributing, Issue templates.
- [ ] No sentence implies Arm sponsorship or endorsement.

## Out of scope
Results page (EB-022); making the repo public (owner's action after review).

## Verification steps
1. `python3 -c` read the linked record's p50; compare with README text.
2. Fresh-clone walkthrough.

## Notes/links
Making the repository public is publishing: the owner flips visibility.
