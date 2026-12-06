#!/bin/bash
# Runs on the A100 runtime: install, get the sm_80 library (prebuilt if uploaded, else build), download NVFP4 model.
cd /content
export HF_HUB_ENABLE_HF_TRANSFER=1
pip install -q cmake ninja hf_transfer 2>&1 | tail -1
[ -d Haru ] || git clone -q --depth 1 https://github.com/higurashi-ai/Haru
pip install -q -e ./Haru/haru -e ./Haru/haru_llama 2>&1 | tail -1
if [ -f /content/libharu_llama_sm80.so ]; then
  mkdir -p ~/.cache/haru_llama && cp /content/libharu_llama_sm80.so ~/.cache/haru_llama/libharu_llama.so
  date +%s > build.start; echo "BUILD_EXIT=0 (prebuilt)" > build.log; date +%s > build.end
else
  ( cd /content && date +%s > build.start && python -m haru_llama.build --cuda-architectures 80 > build.log 2>&1; echo BUILD_EXIT=$? >> build.log; date +%s > build.end ) &
fi
hf download higurashi-ai/Haru-122B-A10B-Preview-GGUF --include "NVFP4/*" --include "codec.safetensors" --include "*.json" --local-dir /content/gguf > dl.log 2>&1
echo DL_EXIT=$? >> dl.log
wait
echo PREP_DONE > prep.done
