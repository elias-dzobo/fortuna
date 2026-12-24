---
id: EB-010
title: Verify the forced decode length; flag records that stop early
status: blocked
priority: P1
size: S
milestone: M1
labels: [harness, ios, methodology]
depends_on: []
owner: elias-dzobo
---

## Context/why
The Run 2 record shows sp-sr `generated_tokens_median: 16` with `maxGenTokens: 32`, so the
model stopped at EOS and the decode window was half the intended length. The README says
the engine "runs the 2x2 matrix with forced decode length". That is not verified. Short
windows inflate the warm-up share of decode and break comparability.

## Scope
- Check whether ExecuTorch 1.5.0's `TextLLMRunner` config can ignore EOS (read the runner source/header at the pinned SPM revision; **unverified** until read).
- If yes: enable it for benchmark runs. If no: record `generated_tokens` per run, and add the `output_length_short` label when the median is under 90% of target.
- Correct the README claim either way.

## Acceptance criteria
- [ ] Ticket notes cite the runner source file/line read at revision `56cc93a`.
- [ ] On device, sp-sr either generates exactly 32 tokens in every run, or the record carries `output_length_short`.
- [ ] `edgebench-ios/README.md` describes the real behaviour.

## Out of scope
Exact prompt token pinning.

## Verification steps
1. Run sp-sr x5 on Qwen3; read `generated_tokens` in the record.

## Notes/links
Run 2 record: `fortuna-ios/model_server/*14:59*.xcappdata/.../qwen3-0.6b.8da4w.executorch.gold_1791125550.json`.

## Result
Done in code; device run pending (agent, 2026-11-14). **Blocked on the owner for criterion 2 (device).**

Premise check: the README claim "forced decode length" was **wrong** and is corrected (`edgebench-ios/README.md`: file table and Known caveats). Run 3's own record shows it: sp-sr `generated_tokens_median: 16` against a cap of 32.

Findings (runner source read at tag `v1.5.0`; the SPM pin is `swiftpm-1.5.0` @ `56cc93a`, which GitHub reports as the commit "1.5.0". I read the source at the tag, not at that exact commit's tree):
- C++ `GenerationConfig` has `bool ignore_eos = false` (`extension/llm/runner/irunner.h:45`), honoured at `text_token_generator.h:179` (`if (!ignore_eos_ && eos_ids_->find(cur_token) …) stop`). So ExecuTorch **can** ignore EOS.
- The Swift/ObjC `Config` does **not** expose it: `ExecuTorchLLMConfig.h` (v1.5.0) lines 24-43 list only `echoEnabled`, `maximumNewTokens`, `warming`, `sequenceLength`, `temperature`, `bosCount`, `eosCount`; `ExecuTorchLLMConfig.mm` has no `ignore` accessor. `nativeConfig` is not public API. Hence "forced" is impossible from Swift at this version without patching ExecuTorch or adding an Objective-C++ shim.
- So `maximumNewTokens` is a cap. The branch "if no" applies.

Changes (`EdgebenchEngine.swift`, `EdgebenchApp.swift`): `WorkloadResult` now records `max_new_tokens`, `generated_tokens_runs` (per-run counts) and `labels` (`output_length_short` when the median is under 90% of the cap); the workload row shows `n/cap tok` and an orange "stopped early (EOS)" note. Compiles: `xcodebuild … generic/platform=iOS … build` → `BUILD SUCCEEDED`.

Recommendation (owner decision, not done): the sp-sr prompt "Reply with only the number" can never reach 32 tokens, so sp-sr will always carry `output_length_short`. Either accept that (a 16-token window; headline-ineligible per METHODOLOGY) or change the prompt to one that elicits at least 32 tokens, which makes new sp-sr numbers non-comparable with Run 3. A later alternative is an Objective-C++ shim setting `ignore_eos`.

Owner must run: sp-sr x5 on Qwen3 (Release); open the saved JSON; check `generated_tokens_runs` and that `labels` contains `output_length_short` when the median is under 29. Paste the `sp-sr` workload object.
