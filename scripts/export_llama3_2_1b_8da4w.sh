#!/usr/bin/env bash
#
# edgebench GOLD export: Llama-3.2-1B -> ExecuTorch 1.5.0 .pte (XNNPACK, 8da4w, fused SDPA)
#
# Phase-1 generality test: a different family / size / tokenizer format than Qwen3,
# run through the SAME harness to prove the infra isn't overfit to one model.
#
# DIFFERENCES from the Qwen3 recipe (why this is a separate script for now):
#   - Llama uses Meta's original checkpoint format: original/consolidated.00.pth +
#     original/params.json + original/tokenizer.model (NOT HF safetensors), passed
#     straight to export_llm. model_class = llama3_2, config = llama_q8da4w.yaml.
#   - The weights are GATED: accept the license at
#     https://huggingface.co/meta-llama/Llama-3.2-1B and provide an HF token.
#     (Unifying the two recipes into one general script is Phase-2 work.)
#
# WHERE to run: Linux x86_64 (Colab) — ExecuTorch has no macOS-x86_64 wheel.
# PREREQ: export HF_TOKEN=hf_xxx  (a token on an account that accepted the license).
#         Or set HF_REPO to an ungated mirror that ships the original/ files.
#
# OUTPUT: llama3_2_1b_8da4w_et150.pte  +  llama_tokenizer.model  (+ printed sha256)
set -euo pipefail

ET_VERSION="1.5.0"
HF_REPO="${HF_REPO:-meta-llama/Llama-3.2-1B}"
OUT_PTE="llama3_2_1b_8da4w_et150.pte"
VENV="/content/etenv"

: "${HF_TOKEN:?Set HF_TOKEN (accept the Llama 3.2 license on HF first), or set HF_REPO to an ungated mirror}"

echo "==> clean Python 3.11 venv via uv (executorch pulls its own matching torch)"
pip install -q uv
uv python install 3.11
uv venv --python 3.11 --clear "${VENV}"
PY="${VENV}/bin/python"
uv pip install --python "${PY}" "executorch==${ET_VERSION}" "huggingface_hub"
"${PY}" -c "import sys,torch; print('   ', sys.version.split()[0], 'torch', torch.__version__)"

echo "==> downloading Meta original/ checkpoint for ${HF_REPO} (gated)"
DL=$(HF_TOKEN="${HF_TOKEN}" "${PY}" - "${HF_REPO}" <<'PY'
import sys, os
from huggingface_hub import snapshot_download
repo = sys.argv[1]
d = snapshot_download(repo, allow_patterns=["original/*"], token=os.environ["HF_TOKEN"])
print(os.path.join(d, "original"))
PY
)
echo "    original/ at: ${DL}"
ls -1 "${DL}"

echo "==> fetching v1.5.0 llama 8da4w export config (pinned)"
curl -fsSL -o llama_q8da4w.yaml \
  "https://raw.githubusercontent.com/pytorch/executorch/v${ET_VERSION}/examples/models/llama/config/llama_q8da4w.yaml"
echo "    fused SDPA setting:"; grep -i "use_sdpa_with_kv_cache" llama_q8da4w.yaml || echo "   (not in config; default)"

echo "==> exporting to .pte (llama3_2, XNNPACK, 8da4w, fused SDPA+KV cache)"
"${PY}" -m executorch.extension.llm.export.export_llm \
  --config llama_q8da4w.yaml \
  +base.model_class="llama3_2" \
  +base.checkpoint="${DL}/consolidated.00.pth" \
  +base.params="${DL}/params.json" \
  +export.output_name="${OUT_PTE}"

echo "==> copying tokenizer (Llama uses tokenizer.model, tiktoken format)"
cp "${DL}/tokenizer.model" llama_tokenizer.model

echo "==> DONE. Record in models/artifacts.yaml:"
echo "    executorch version : ${ET_VERSION}  (fused SDPA+KV cache)"
ls -lh "${OUT_PTE}" llama_tokenizer.model
echo "    sha256:"
sha256sum "${OUT_PTE}" llama_tokenizer.model
