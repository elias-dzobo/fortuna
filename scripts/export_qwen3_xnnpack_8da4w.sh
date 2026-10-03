#!/usr/bin/env bash
#
# edgebench GOLD export recipe
#   base Qwen/Qwen3-0.6B  ->  ExecuTorch 1.5.0 .pte  (XNNPACK, 8da4w)
#
# WHY this exists: on-device LLM artifacts are version-locked to the runtime, on
# BOTH the .pte program/metadata contract AND the bundled tokenizer. A .pte must
# be exported with the SAME ExecuTorch version the app links. Our app links
# swiftpm-1.5.0, so we export with executorch==1.5.0 here. (See docs/EDGEBENCH_SPEC.md.)
#
# WHERE to run: Linux x86_64 — e.g. a Google Colab notebook. ExecuTorch publishes
# NO macOS-x86_64 wheel and PyTorch caps at 2.2.2 on Intel macOS, so this cannot
# run on an Intel Mac. In Colab, put the whole script in one cell prefixed with:
#     %%bash
# then download the two output files at the end.
#
# OUTPUT: qwen3_0_6b_8da4w_et150.pte  +  tokenizer.json  (+ printed sha256)
set -euo pipefail

ET_VERSION="1.5.0"                 # MUST match the app's swiftpm-<ver> runtime
OUT_PTE="qwen3_0_6b_8da4w_et150.pte"

echo "==> installing executorch==${ET_VERSION} (pulls matching torch/torchao)"
pip install -q "executorch==${ET_VERSION}" "huggingface_hub[cli]"

echo "==> downloading base Qwen/Qwen3-0.6B weights"
QWEN_DIR=$(python - <<'PY'
from huggingface_hub import snapshot_download
print(snapshot_download("Qwen/Qwen3-0.6B"))
PY
)
echo "    weights at: ${QWEN_DIR}"

echo "==> fetching v1.5.0 model config + 8da4w export config (pinned)"
RAW="https://raw.githubusercontent.com/pytorch/executorch/v${ET_VERSION}/examples/models/qwen3/config"
curl -fsSL -o 0_6b_config.json           "${RAW}/0_6b_config.json"
curl -fsSL -o qwen3_xnnpack_q8da4w.yaml  "${RAW}/qwen3_xnnpack_q8da4w.yaml"

# Drop the FUSED custom SDPA op. Its ahead-of-time lib (libcustom_ops_aot_lib.so)
# is prebuilt against a specific torch ABI and fails to load on Colab's Python
# 3.13 / torch toolchain ("undefined symbol: _ZNR5torch7Library4_def…"). We keep
# the KV cache (use_kv_cache stays True) and just skip the sdpa_with_kv_cache
# fusion; the .pte still runs, using standard attention. Revisit the fused op
# later with a pinned Python 3.11 + matching torch if we want that optimization.
sed -i 's/use_sdpa_with_kv_cache: *True/use_sdpa_with_kv_cache: False/' qwen3_xnnpack_q8da4w.yaml

echo "==> converting HF weights -> ExecuTorch checkpoint"
# convert_weights.py: positional (input_dir, output)
python -m executorch.examples.models.qwen3.convert_weights "${QWEN_DIR}" qwen3_0_6b_converted.bin

echo "==> exporting to .pte (XNNPACK, 8da4w, ctx 2048, correct Qwen3 bos/eos ids)"
python -m executorch.extension.llm.export.export_llm \
  --config qwen3_xnnpack_q8da4w.yaml \
  +base.model_class="qwen3_0_6b" \
  +base.params="0_6b_config.json" \
  +base.checkpoint="qwen3_0_6b_converted.bin" \
  +export.output_name="${OUT_PTE}"

echo "==> copying matching tokenizer"
cp "${QWEN_DIR}/tokenizer.json" tokenizer.json

echo "==> DONE. Provenance (record these in models/artifacts.yaml):"
echo "    executorch version : ${ET_VERSION}"
ls -lh "${OUT_PTE}" tokenizer.json
echo "    sha256:"
sha256sum "${OUT_PTE}" tokenizer.json
