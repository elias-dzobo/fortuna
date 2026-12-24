#!/usr/bin/env bash
#
# edgebench GOLD export: Llama-3.2-1B-Instruct -> ExecuTorch 1.5.0 .pte (XNNPACK, 8da4w, fused SDPA)
#
# Phase-1 generality test: a different family / size / tokenizer format than Qwen3,
# run through the SAME harness to prove the infra isn't overfit to one model.
#
# DIFFERENCES from the Qwen3 recipe (why this is a separate script for now):
#   - Llama uses Meta's original checkpoint format: original/consolidated.00.pth +
#     original/params.json + original/tokenizer.model (NOT HF safetensors), passed
#     straight to export_llm. model_class = llama3_2, config = llama_xnnpack.yaml (see below).
#   - INSTRUCT, not base (EB-003 / OD3): the harness prompts with the Llama 3 chat
#     template, which only exists on the Instruct checkpoint (the base repo ships no
#     chat_template).
#   - Config is v1.5.0 llama_xnnpack.yaml, NOT llama_q8da4w.yaml: the latter sets no
#     xnnpack backend and no KV cache (and the export defaults are context 128), i.e.
#     it would silently reproduce the broken no-KV-cache build. It also sets no context
#     length, so this script appends export.max_seq_length/max_context_length = 2048
#     (same as the Qwen3 artifact). Quant is therefore 8da4w group_size 128 and
#     embedding_quantize 4,32 (differs from Qwen3's group 32 / 8,0): record it.
#   - The weights are GATED: accept the license at
#     https://huggingface.co/meta-llama/Llama-3.2-1B-Instruct and provide an HF token.
#     (Unifying the two recipes into one general script is Phase-2 work.)
#
# WHERE to run: Linux x86_64 (Colab) — ExecuTorch has no macOS-x86_64 wheel.
# PREREQ: export HF_TOKEN=hf_xxx  (a token on an account that accepted the license).
#         Or set HF_REPO to an ungated mirror that ships the original/ files.
#
# OUTPUT: llama3_2_1b_instruct_8da4w_et150.pte  +  llama_tokenizer.model  (+ printed sha256)
set -euo pipefail

ET_VERSION="1.5.0"
HF_REPO="${HF_REPO:-meta-llama/Llama-3.2-1B-Instruct}"
OUT_PTE="llama3_2_1b_instruct_8da4w_et150.pte"
VENV="/content/etenv"

: "${HF_TOKEN:?Set HF_TOKEN (accept the Llama 3.2 license on HF first), or set HF_REPO to an ungated mirror}"

echo "==> clean Python 3.11 venv via uv (torch pinned to the version ExecuTorch v${ET_VERSION} expects)"
pip install -q uv
uv python install 3.11
uv venv --python 3.11 --clear "${VENV}"
PY="${VENV}/bin/python"
# executorch 1.5.0 does NOT declare torch as a dependency (PyPI metadata); its own
# torch_pin.py at v1.5.0 says 2.14.0. Colab's torch lives outside this venv.
uv pip install --python "${PY}" "torch==2.14.0" "executorch==${ET_VERSION}" "huggingface_hub"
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
# the snapshot dir name IS the HF commit sha actually downloaded: pin it in models.yaml
echo "    HF revision (commit) : $(basename "$(dirname "${DL}")")"
ls -1 "${DL}"

echo "==> fetching v1.5.0 llama_xnnpack.yaml (8da4w + XNNPACK + fused SDPA/KV cache) (pinned)"
curl -fsSL -o llama_xnnpack.yaml \
  "https://raw.githubusercontent.com/pytorch/executorch/v${ET_VERSION}/examples/models/llama/config/llama_xnnpack.yaml"
for k in "use_sdpa_with_kv_cache: True" "use_kv_cache: True" "qmode: 8da4w" "enabled: True"; do
  grep -q "${k}" llama_xnnpack.yaml || { echo "ERROR: llama_xnnpack.yaml lacks '${k}'"; exit 1; }
done
! grep -q "^export:" llama_xnnpack.yaml || { echo "ERROR: config now has an export: block; merge by hand"; exit 1; }
printf 'export:\n  max_seq_length: 2048\n  max_context_length: 2048\n' >> llama_xnnpack.yaml
cat llama_xnnpack.yaml

echo "==> exporting to .pte (llama3_2, XNNPACK, 8da4w, fused SDPA+KV cache)"
"${PY}" -m executorch.extension.llm.export.export_llm \
  --config llama_xnnpack.yaml \
  +base.model_class="llama3_2" \
  +base.checkpoint="${DL}/consolidated.00.pth" \
  +base.params="${DL}/params.json" \
  +export.output_name="${OUT_PTE}"

echo "==> copying tokenizer (Llama uses tokenizer.model, tiktoken format)"
cp "${DL}/tokenizer.model" llama_tokenizer.model

echo "==> DONE. Record in models/artifacts.yaml:"
echo "    executorch version : ${ET_VERSION}  (fused SDPA+KV cache, ctx 2048)"
"${PY}" -c "import sys,torch,executorch.version as v; print('    python', sys.version.split()[0], 'torch', torch.__version__, 'executorch', v.__version__)" || true
ls -lh "${OUT_PTE}" llama_tokenizer.model
echo "    sha256:"
sha256sum "${OUT_PTE}" llama_tokenizer.model
stat -c "    size_bytes: %n %s" "${OUT_PTE}" llama_tokenizer.model
