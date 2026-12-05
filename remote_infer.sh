#!/bin/bash
cd /content
date +%s > infer.start
[ -f prompt.txt ] || echo "You are Haru, a friendly, curious assistant. Answer briefly." > prompt.txt
ffmpeg -y -loglevel error -i user.wav -af apad=pad_dur=${PAD:-25} user_pad.wav
haru-llama-inference user_pad.wav reply.wav --gguf /content/gguf --quant ${QUANT:-IQ2_S-IQ4_XS} --reference voice.wav \
  --system-prompt-file prompt.txt --transcript transcript.jsonl --seed 1 ${EXTRA:-}
echo EXIT=$?
date +%s > infer.end
