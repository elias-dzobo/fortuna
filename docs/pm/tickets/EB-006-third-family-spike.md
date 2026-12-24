---
id: EB-006
title: Spike then export a 3rd model family (Gemma-3-1B or SmolLM2)
status: blocked
priority: P0
size: M
milestone: M2
labels: [registry, runtime, spike]
depends_on: []
owner: elias-dzobo
---

## Context/why
Exit M2 needs at least 2 families; a 3rd family is the real test of family-specific
assumptions (template, special tokens, BOS/EOS ids, tokenizer format). Which family
ExecuTorch 1.5.0's `export_llm` supports cleanly is **unverified**. Check before choosing.

## Scope
- Timebox 3 h: read the ExecuTorch 1.5.0 LLM export docs and `examples/models` for the list of supported `model_class` values; check Gemma-3-1B licence gating and whether its architecture (for example sliding-window attention) is supported. Write findings here.
- Decide OD2: Gemma-3-1B if supported and accessible, else SmolLM2-360M (or another listed ungated model).
- Write `scripts/export_<family>_8da4w.sh` modelled on the Qwen recipe (uv venv, pinned ET 1.5.0, fused SDPA), run on Colab, register model and artifact with sha256 and revision, add a catalog entry with its own template (EB-003).

## Acceptance criteria
- [ ] Findings section lists the doc URLs read and the supported-model evidence.
- [ ] New `models.yaml` and `artifacts.yaml` entries, no `TODO` in sha256/size/revision.
- [ ] App loads it on device with "sha256 verified" and completes a sp-sr smoke run.

## Out of scope
Unifying recipes into one script (Later, old Phase 2).

## Verification steps
1. `shasum -a 256` matches the registry.
2. Device console shows verified sha and a sensible sp-sr answer.

## Notes/links
Findings (spike done 2026-11-14, from source at ExecuTorch tag `v1.5.0`):

**Docs/source read**
- `extension/llm/export/config/llm_config.py` `class ModelType`: supported `export_llm` model classes at 1.5.0 are stories110m, llama2, llama3, llama3_1, llama3_2, llama3_2_vision, static_llama, qwen2_5_*, qwen3_0_6b/1_7b/4b, qwen3_5_*, phi_4_mini, **smollm2**, lfm2_*, lfm2_5_*. **No gemma entry.**
- `docs/source/llm/export-llm.md` (lines 13-23): lists SmolLM2 among supported LLMs and says other architectures "(such as Gemma, Mistral, …)" go through Optimum ExecuTorch instead.
- `examples/models/gemma3/README.md`: Gemma 3 here is the **4b-it multimodal CUDA** recipe via `optimum-cli export executorch` (`--recipe cuda`), not XNNPACK/`export_llm`. Gemma-3-1B text via the XNNPACK path is therefore **not** a supported, comparable recipe at 1.5.0 (would need Optimum with its own ET pin, breaking "same runtime pin, fused SDPA" comparability). Gemma weights are also licence-gated on HF (not re-checked here).
- `examples/models/smollm2/`: `__init__.py` (`SmolLM2Model(Llama2Model)`), `convert_weights.py` (HF `model.safetensors` via torchtune `FullModelHFCheckpointer`), `135M_config.json`. **Only a 135M params file ships.** `examples/models/__init__.py:99` maps `smollm2` to `SmolLM2Model`.
- HF API: `HuggingFaceTB/SmolLM2-360M-Instruct` `gated=False`, licence Apache-2.0, commit `a10cc1512eab…` at read time (the export script prints the real revision to pin).

**Decision OD2: SmolLM2-360M-Instruct** (ungated; in the supported list; different vocab 49152, size 360M, template). Fallback `SIZE=135M` uses the in-tree params file.

**Risks, not verified by running (first Colab run is the test):** (1) no in-tree 360M params file; the script writes one from the HF `config.json` and asserts all eight values match (assert logic run locally: passes); (2) `convert_weights` needs `torchtune`, installed unpinned; (3) group_size must be 32 (dim 960 is not divisible by the 128 default).

**Weaker family-assumption test:** SmolLM2's template is ChatML like Qwen3, so it exercises tokenizer, special-token ids (bos 1 `<|im_start|>`, eos 2 `<|im_end|>`), default system prompt and size, but not a new template syntax. Llama (EB-005) covers that.

**Side finding for EB-005:** the Qwen3 gold artifact entry says `group_size: 32`, but its recipe yaml sets no group size and `examples/models/llama/source_transformation/quantize.py` (v1.5.0, lines 135-137) defaults `8da4w` to 128. Likely the registry is wrong; unverified. Flagged in `artifacts.yaml`; resolving it needs the original export log or a re-export.

## Result
Spike done; export and device steps need the owner (agent, 2026-11-14). **Blocked: needs Colab/Linux x86_64 and an iPhone.**

Spike result is in the Findings section above (Gemma-3-1B not supported via `export_llm` at 1.5.0; decision SmolLM2-360M-Instruct).

Prepared:
- `scripts/export_smollm2_8da4w.sh` (uv venv, `executorch==1.5.0`, fused SDPA + KV cache, ctx 2048, 8da4w group 32, prints HF revision, versions, sha256 and sizes). `bash -n` passes; the params-vs-HF consistency check was run locally on the real `config.json`. The export itself was **not** run.
- Registry: model `smollm2-360m-instruct` and artifact `smollm2-360m-instruct.8da4w.executorch.gold` (sha256/size/revision/notes are `TODO`; the validator names each).
- Catalog: `ModelCatalog.smollm2_360m` plus `ChatTemplate.smollm2`. The template string was compared with the official jinja `chat_template` (`tokenizer_config.json`) rendered with jinja2: byte-equal. `xcodebuild … generic/platform=iOS build` → see EB-010 note for the final build check (same tree).

Owner must run (Colab, Linux x86_64; no token needed):
```bash
bash export_smollm2_8da4w.sh          # upload scripts/export_smollm2_8da4w.sh; SIZE=135M as fallback
```
Paste back the tail: `HF revision (commit)`, python/torch/executorch versions, `sha256` and `size_bytes` of the `.pte` and `smollm2_tokenizer.json`, and any torchtune install problem. Then on the Mac: put both files in `edgebench-ios/models-local/`, fill the registry values, `python3 scripts/fetch_models.py` must report `sha256 verified`, add both files to the Xcode target, build Release, load SmolLM2-360M on the iPhone ("sha256 verified"), run sp-sr and paste the console line plus the answer text.
