---
id: EB-005
title: Export Llama-3.2-1B gold artifact and pin sha256 and revision
status: blocked
priority: P0
size: M
milestone: M2
labels: [registry, runtime]
depends_on: []
owner: elias-dzobo
---

## Context/why
The Llama recipe (`scripts/export_llama3_2_1b_8da4w.sh`) was written in `8b0075b` but
never run: sha256 and size are `TODO` in `artifacts.yaml` and `EdgebenchApp.swift`. Until it
runs, Phase 1 has one model.

## Scope
- Accept the Llama 3.2 licence on HF; run the script on Colab (Linux x86_64; no macOS-x86_64 ExecuTorch wheel).
- If OD3 picks instruct, switch the recipe to `Llama-3.2-1B-Instruct` and update `models.yaml`.
- Fill `size_bytes`, `sha256` for `.pte` and tokenizer; pin `models.yaml` `revision` to the HF commit actually downloaded; record torch/executorch versions printed by the script in `notes`.
- Update the catalog entry's `weights_sha256`; add the files to the local model dir (EB-004).

## Acceptance criteria
- [ ] `artifacts.yaml` Llama entry has no `TODO` in `size_bytes`, `sha256`, `revision`.
- [ ] `shasum -a 256` of the file matches the registry entry.
- [ ] The app loads it on the iPhone and shows "sha256 verified".
- [ ] One smoke run of sp-sr completes and generates non-garbage text (checked by reading the output, after EB-003 lands).

## Out of scope
Full matrix (EB-012); publishing the artifact (EB-015).

## Verification steps
1. `shasum -a 256 llama3_2_1b_8da4w_et150.pte` equals the registry value.
2. Screenshot or console line showing the verified label on device.

## Notes/links
Licence and redistribution terms for Llama: check before EB-015, not here.

## Result
Prepared; the export and device steps need the owner (agent, 2026-11-14). **Blocked: needs a gated-model licence, Colab/Linux x86_64 and an iPhone.**

Premise corrections found while preparing (both would have produced a bad artifact):
1. **Base vs instruct (OD3, decided in EB-003): instruct.** The base repo has no chat template. Registry, catalog and recipe are switched to `meta-llama/Llama-3.2-1B-Instruct` (ids renamed: model `llama-3.2-1b-instruct`, artifact `llama-3.2-1b-instruct.8da4w.executorch.gold`, files `llama3_2_1b_instruct_8da4w_et150.pte` / `llama_tokenizer.model`).
2. **The recipe used the wrong ExecuTorch config.** `llama_q8da4w.yaml` at `v1.5.0` sets only `base.metadata`, `model.dtype_override` and `quantization` (8da4w, group 128, embeddings 4,32): **no `backend.xnnpack`, no `use_kv_cache`, no `use_sdpa_with_kv_cache`, and the export defaults are `max_context_length 128`** (`llm_config.py`: `use_kv_cache=False`, `xnnpack.enabled=False`, `max_seq_length=128`). That is the same failure as the broken no-KV-cache Qwen build (Run 2). `llama_xnnpack.yaml` at the same tag has XNNPACK, KV cache and fused SDPA, but still no context length. The script now downloads `llama_xnnpack.yaml`, asserts those four settings are present, appends `export.max_seq_length/max_context_length: 2048`, prints the final config, and prints the HF commit revision, torch/ExecuTorch versions and byte sizes. Verified locally: the config part of the script was extracted and run; the result parses with `yaml` and contains xnnpack, kv cache, sdpa and ctx 2048. The export itself was **not** run here.
3. Quant is not the Qwen3 setting: group_size 128, `embedding_quantize "4,32"`; recorded in `artifacts.yaml`. Cross-model comparisons must label this (METHODOLOGY).

Registry now (still `TODO`, honestly): Llama file/tokenizer `sha256`, `size_bytes`, `notes`, and model `revision`. `python3 tools/validate.py` names each one.

Related blocker found: **`qwen3-0.6b` `source.revision` is also `TODO`** and the validator fails on it. The commit that was downloaded for the 2026-10-15 Colab export is not recorded anywhere in the repo. Options: read it from that Colab session's HF cache path if it still exists (`…/snapshots/<sha>/`), or re-export and pin.

Owner must run (Colab, Linux x86_64; accept the licence at https://huggingface.co/meta-llama/Llama-3.2-1B-Instruct first):
```bash
export HF_TOKEN=hf_xxx
bash export_llama3_2_1b_8da4w.sh   # upload scripts/export_llama3_2_1b_8da4w.sh to Colab
```
Paste back the tail of the output: `HF revision (commit)`, the printed config, `torch/executorch` versions, `sha256` and `size_bytes` of the `.pte` and `llama_tokenizer.model`. Then on the Mac: put both files in `edgebench-ios/models-local/`, fill the registry values, run `python3 scripts/fetch_models.py` (must say `sha256 verified`), add both files to the Xcode target (Copy Bundle Resources), build Release, load Llama on the iPhone ("sha256 verified"), run sp-sr and read the output (needs EB-003's device check first; the Llama BOS handling is unverified). Paste the console lines.
