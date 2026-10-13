#!/usr/bin/env bash
#
# edgebench GOLD export recipe
#   base Qwen/Qwen3-0.6B  ->  ExecuTorch 1.5.0 .pte  (XNNPACK, 8da4w, FUSED SDPA+KV cache)
#
# WHY this exists: on-device LLM artifacts are version-locked to the runtime, on
# BOTH the .pte program/metadata contract AND the bundled tokenizer. A .pte must
# be exported with the SAME ExecuTorch version the app links. Our app links
# swiftpm-1.5.0, so we export with executorch==1.5.0 here. (See docs/EDGEBENCH_SPEC.md.)
#
# WHY THE FRESH VENV: the earlier export crashed loading libcustom_ops_aot_lib.so
# ("undefined torch symbol") because Colab's PRE-INSTALLED torch did not match the
# torch ExecuTorch's prebuilt custom-ops lib was built against. The first fix
# (disabling use_sdpa_with_kv_cache) produced a working .pte but with NO effective
# KV cache -> decode ran at a flat ~1.9 tok/s (~17x slower than prefill). So we fix
# it properly: a clean venv lets `pip install executorch==1.5.0` resolve its OWN
# matching torch, the custom-ops lib loads, and we export WITH the fused op.
#
# WHERE to run: Linux x86_64 (e.g. Google Colab). ExecuTorch has no macOS-x86_64
# wheel. In Colab, put this whole script in one `%%bash` cell, then download the
# two outputs.
#
# WHY uv + Python 3.11: Colab's `python3 -m venv` fails at ensurepip (Debian ships
# venv without pip), and Colab's Python can be too new for the wheels. uv brings its
# own pip-free bootstrap AND a managed Python 3.11 (guaranteed executorch/torch
# wheels), while still giving us a CLEAN env so executorch resolves its own matching
# torch — which is what makes the fused custom-ops lib load.
#
# OUTPUT: qwen3_0_6b_8da4w_et150_sdpa.pte  +  tokenizer.json  (+ printed sha256)
set -euo pipefail

ET_VERSION="1.5.0"                 # MUST match the app's swiftpm-<ver> runtime
OUT_PTE="qwen3_0_6b_8da4w_et150_sdpa.pte"
VENV="/content/etenv"             # fresh, isolated env (change path off Colab)

echo "==> creating a clean Python 3.11 venv via uv (executorch pulls its own torch)"
pip install -q uv
uv python install 3.11
uv venv --python 3.11 --clear "${VENV}"   # --clear: overwrite any leftover env (idempotent re-runs)
PY="${VENV}/bin/python"
echo "==> installing executorch==${ET_VERSION} (and its exact torch) + hub"
uv pip install --python "${PY}" "executorch==${ET_VERSION}" "huggingface_hub"
echo "    python + torch resolved to:"
"${PY}" -c "import sys,torch; print('   ', sys.version.split()[0], 'torch', torch.__version__)"

echo "==> downloading base Qwen/Qwen3-0.6B weights"
QWEN_DIR=$("${PY}" - <<'PY'
from huggingface_hub import snapshot_download
print(snapshot_download("Qwen/Qwen3-0.6B"))
PY
)
echo "    weights at: ${QWEN_DIR}"

echo "==> fetching v1.5.0 model config + 8da4w export config (pinned)"
RAW="https://raw.githubusercontent.com/pytorch/executorch/v${ET_VERSION}/examples/models/qwen3/config"
curl -fsSL -o 0_6b_config.json           "${RAW}/0_6b_config.json"
curl -fsSL -o qwen3_xnnpack_q8da4w.yaml  "${RAW}/qwen3_xnnpack_q8da4w.yaml"
# NOTE: we DO NOT disable use_sdpa_with_kv_cache this time — the fused op is the
# whole point of the re-export (proper KV cache). The clean venv makes it loadable.
echo "==> export config (fused SDPA should be True):"
grep -i "use_sdpa_with_kv_cache" qwen3_xnnpack_q8da4w.yaml

echo "==> converting HF weights -> ExecuTorch checkpoint"
"${PY}" -m executorch.examples.models.qwen3.convert_weights "${QWEN_DIR}" qwen3_0_6b_converted.bin

echo "==> exporting to .pte (XNNPACK, 8da4w, fused SDPA+KV cache, ctx 2048)"
"${PY}" -m executorch.extension.llm.export.export_llm \
  --config qwen3_xnnpack_q8da4w.yaml \
  +base.model_class="qwen3_0_6b" \
  +base.params="0_6b_config.json" \
  +base.checkpoint="qwen3_0_6b_converted.bin" \
  +export.output_name="${OUT_PTE}"

echo "==> copying matching tokenizer"
cp "${QWEN_DIR}/tokenizer.json" tokenizer.json

echo "==> DONE. Provenance (record in models/artifacts.yaml):"
echo "    executorch version : ${ET_VERSION}  (fused SDPA+KV cache)"
ls -lh "${OUT_PTE}" tokenizer.json
echo "    sha256:"
sha256sum "${OUT_PTE}" tokenizer.json
