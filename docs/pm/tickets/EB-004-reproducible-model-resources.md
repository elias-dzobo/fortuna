---
id: EB-004
title: Make model resources reproducible from a clean clone
status: blocked
priority: P1
size: S
milestone: M0
labels: [repo, ios, registry]
depends_on: []
owner: elias-dzobo
---

## Context/why
The uncommitted `project.pbxproj` change references the model at
`../../../../../Downloads/qwen3_0_6b_8da4w_et150_sdpa.pte`. Nobody else can build this, and
it is easy to bundle the wrong file. The sha256 check catches a wrong file, but only after a
confusing failure.

## Scope
- Pick one gitignored local directory (for example `edgebench-ios/models-local/`) and point all bundled resources at it with paths relative to the repo.
- `scripts/fetch_models.sh` (or `.py`, stdlib): for each artifact in `artifacts.yaml` with a local path or URL, place the file in that directory and verify sha256 against the registry. Fails loudly on mismatch.
- Document it in `edgebench-ios/README.md` (replace "see the chat" build steps).

## Acceptance criteria
- [ ] `grep -c "Downloads" edgebench-ios/edgebench/edgebench.xcodeproj/project.pbxproj` is 0.
- [ ] Fetch script exits non-zero when a file's sha256 differs from the registry (tested by corrupting a copy).
- [ ] A fresh `git clone` + fetch script + Xcode build reaches "sha256 verified" on device for Qwen3.

## Out of scope
Hosting artifacts publicly (EB-015).

## Verification steps
1. Clone to a temp dir, run the fetch script, build, load Qwen3 on device, check the verified label.
2. `printf x >> copy.pte` and re-run the script; expect failure.

## Notes/links
`edgebench-ios/README.md` "Build (Xcode)" section is currently a chat-referenced sketch.

## Result
Done except the device check (agent, 2026-11-14). **Blocked on the owner for acceptance criterion 3 only.**

Files: `scripts/fetch_models.py` (new), `edgebench-ios/README.md` (Build section rewritten; no more "see the chat"), `.gitignore` (`edgebench-ios/models-local/`), `edgebench-ios/edgebench/edgebench.xcodeproj/project.pbxproj` (touched on purpose; the ticket requires it).

pbxproj change: the two bundled resources now point to `../models-local/<file>` (relative to the project folder); the stale, unused `qwen3_0_6b_8da4w_et150.pte` reference (a missing file under `fortuna-ios/model_server/`) was removed. The pre-existing uncommitted pbxproj diff was kept (the sdpa `.pte` reference and the tokenizer reference) and its `~/Downloads` path replaced. `xcshareddata/` untouched.

Verified:
- `grep -c Downloads project.pbxproj` → `0`.
- `python3 scripts/fetch_models.py --from ~/Downloads --from fortuna-ios/model_server` placed `qwen3_0_6b_8da4w_et150_sdpa.pte` and `tokenizer.json` into `edgebench-ios/models-local/` with "sha256 verified"; Llama is skipped (registry sha256 `TODO`).
- Mismatch test: a corrupted copy (`printf x >>`) of the tokenizer is rejected ("not placed", exit 1); a corrupted file already in place is reported and exit is 1.
- `xcodebuild … -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build` → `BUILD SUCCEEDED` with the new paths; the built `edgebench.app` contains `qwen3_0_6b_8da4w_et150_sdpa.pte` whose sha256 is `07786b55…` (matches the registry).

Not verified: a fresh `git clone` and a device run. The script cannot download today (no `hf_repo` is published; EB-015), so a clean clone needs the files from the owner's disk via `--from`.

Owner must run:
```bash
git clone <repo> /tmp/eb-clean && cd /tmp/eb-clean   # after committing these changes
python3 -m pip install -r tools/requirements.txt
python3 scripts/fetch_models.py --from ~/Downloads --from <dir with tokenizer.json>
```
Open `edgebench-ios/edgebench/edgebench.xcodeproj`, build Release to the iPhone, tap Load on Qwen3: expect the "sha256 verified" label. Reply with a screenshot or the console line `edgebench: ✅ sha256 verified`.
