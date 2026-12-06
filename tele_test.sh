#!/bin/bash
# Uses /content/user.wav (customer) and /content/voice.wav (Haru's cloned voice) if present; else espeak fallback.
cd /content
if [ ! -f user.wav ] || [ ! -f voice.wav ]; then command -v espeak-ng >/dev/null || apt-get install -y -qq espeak-ng >/dev/null 2>&1; fi
[ -f user.wav ] || { espeak-ng -v en-us -s 150 "Hello? Yes, this is John. Um, what is this about?" -w q_raw.wav && ffmpeg -y -loglevel error -i q_raw.wav -ar 24000 -ac 1 user.wav; }
[ -f voice.wav ] || { espeak-ng -v en-us+f3 -s 140 "Hi there, this is Haru. I am calling to help people save money on their electricity bills." -w r_raw.wav && ffmpeg -y -loglevel error -i r_raw.wav -ar 24000 -ac 1 voice.wav; }
cp telesales.txt prompt.txt
export QUANT=NVFP4 EXTRA="--gpu-expert-layers 40"
rm -f infer.log; bash remote_infer.sh > infer.log 2>&1
