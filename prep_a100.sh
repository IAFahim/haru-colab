#!/bin/bash
# Runs on the A100 runtime: install, build for sm_80, download both quants.
cd /content
export HF_HUB_ENABLE_HF_TRANSFER=1
pip install -q cmake ninja hf_transfer 2>&1 | tail -1
[ -d Haru ] || git clone -q --depth 1 https://github.com/higurashi-ai/Haru
pip install -q -e ./Haru/haru -e ./Haru/haru_llama 2>&1 | tail -1
( cd /content && date +%s > build.start && python -m haru_llama.build --cuda-architectures 80 > build.log 2>&1; echo BUILD_EXIT=$? >> build.log; date +%s > build.end ) &
hf download higurashi-ai/Haru-122B-A10B-Preview-GGUF --include "NVFP4/*" --include "IQ2_S-IQ4_XS/*" --include "codec.safetensors" --include "*.json" --local-dir /content/gguf > dl.log 2>&1
echo DL_EXIT=$? >> dl.log
wait
echo PREP_DONE > prep.done
