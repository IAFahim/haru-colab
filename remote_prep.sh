#!/bin/bash
# Runs ON the Colab runtime. Idempotent.
set -uo pipefail
cd /content
export HF_HUB_ENABLE_HF_TRANSFER=1
pip install -q cmake ninja "huggingface_hub[cli]" hf_transfer 2>&1 | tail -2
[ -d Haru ] || git clone --depth 1 https://github.com/higurashi-ai/Haru
# model download in background (public repo, no token)
mkdir -p /content/gguf
nohup bash -c 'hf download higurashi-ai/Haru-122B-A10B-Preview-GGUF --include "IQ2_S-IQ4_XS/*" --include "codec.safetensors" --include "*.json" --local-dir /content/gguf' > /content/dl.log 2>&1 &
echo "download started"
ls /content/Haru
