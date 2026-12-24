---
id: EB-003
title: Move chat template and thinking switch into the per-model catalog entry
status: blocked
priority: P0
size: S
milestone: M2
labels: [harness, ios]
depends_on: []
owner: elias-dzobo
---

## Context/why
`EdgebenchEngine.chatWrap` hardcodes the Qwen3 template (`<|im_start|>`, `/no_think`) for
every model. Running Llama-3.2-1B through it would benchmark a malformed prompt. This is
the family-specific assumption Phase 1 exists to find. Fix it before exporting more models.

## Scope
- Add a per-model prompt formatter (template string, or a small enum per family) to `BundledModel`; the engine takes it from the selected model.
- `/no_think` applies only to models that declare a thinking switch (Qwen3).
- Record the template id and the actual prompt token count per workload (from observer `prompt_tokens`, else `null`).
- Decide OD3 (base or instruct) and record it in the ticket before closing.

## Acceptance criteria
- [ ] `grep -n "im_start" edgebench-ios/edgebench/edgebench/EdgebenchEngine.swift` returns nothing (template lives in catalog data).
- [ ] Qwen3 run on device produces the same prompt string as before (log the first formatted prompt; compare with the Run 3 format).
- [ ] A Llama catalog entry formats with the Llama 3 template (checked against the model's `tokenizer_config.json` / chat template file, not memory).
- [ ] Each workload result carries `prompt_tokens` (number or `null` with reason).

## Out of scope
Exact token-pinning of prompts; tokenizer changes.

## Verification steps
1. Build Release, run sp-sr on Qwen3, read the console line with the formatted prompt.
2. Diff the Llama template string against the official chat template from the HF repo at the pinned revision.

## Notes/links
`EdgebenchEngine.swift` around `chatWrap`; `EdgebenchApp.swift` `ModelCatalog`.

## Result
Done (agent, 2026-11-14). **Not run on a device: two acceptance criteria need the owner (below).**

Changes: `EdgebenchApp.swift` (new `ChatTemplate` struct with `qwen3` and `llama3` presets; `BundledModel.template`; passed to the engine), `EdgebenchEngine.swift` (`chatWrap` deleted; engine takes `template`; logs the first formatted prompt once per engine; `Config.bosCount` from the template; `WorkloadResult` gains `chat_template`, `prompt_tokens` (median of observer `prompt_tokens`, else `null` with `null_reasons.prompt_tokens`)).

Verified:
- `grep -n "im_start" EdgebenchEngine.swift` returns nothing.
- `xcodebuild … -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build` → `BUILD SUCCEEDED` (arm64, compile and link only; no run).
- Compiled the `ChatTemplate` struct standalone with `swiftc` and printed it: Qwen3 with `thinking:false` gives `<|im_start|>user\n<text> /no_think\n<|im_end|>\n<|im_start|>assistant\n`, identical to the deleted `chatWrap`; with `thinking:true` there is no `/no_think`.
- Llama template compared with the official jinja `chat_template` from `unsloth/Llama-3.2-1B-Instruct` `tokenizer_config.json` (fetched; rendered with jinja2, sandboxed, no tools, `date_string` unset so the template's own fallback `26 Jul 2024` applies): `bos_token + ChatTemplate.llama3.wrap(...)` is byte-equal to the rendered output.

**OD3 decision (recorded here): instruct.** Evidence: the base repo's `tokenizer_config.json` (`unsloth/Llama-3.2-1B`) has **no `chat_template`**; a Llama template only makes sense on an Instruct checkpoint. The existing recipe, registry entry and catalog entry point at the *base* `meta-llama/Llama-3.2-1B`: that was a mismatch. EB-005 switches them to `Llama-3.2-1B-Instruct`. Qwen3-0.6B is already the post-trained hybrid model, so it stays.

Caveats / premises corrected:
- The Llama template was checked against an **ungated mirror** (`unsloth/…`, commit `5a8abab4…` for the Instruct repo), not `meta-llama/…` at a pinned revision (gated; revision still TODO). The owner should diff once against meta-llama at the revision EB-005 pins.
- BOS: the C++ default `num_bos = 0` (`irunner.h` v1.5.0), so the Llama template string omits BOS and sets `bosCount = 1`. Whether the tiktoken tokenizer/runner then yields exactly the reference token ids is **unverified**.
- Fixed date in the Llama system block makes prompts deterministic; HF `apply_chat_template` would inject today's date.

Owner must run (device):
1. Qwen3, Release, run sp-sr; copy the console line `edgebench: formatted prompt [qwen3-chatml] = "..."` and confirm it ends `... /no_think\n<|im_end|>\n<|im_start|>assistant\n`.
2. In the saved record, check each workload has `chat_template` and `prompt_tokens` (a number, or `null` with `null_reasons`). Paste both back.
