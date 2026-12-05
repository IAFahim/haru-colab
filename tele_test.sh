#!/bin/bash
# customer opener + reference voice made with espeak, then telesales run
cd /content
command -v espeak-ng >/dev/null || apt-get install -y -qq espeak-ng >/dev/null 2>&1
espeak-ng -v en-us -s 150 "Hello? Yes, this is John. Um, what is this about?" -w q_raw.wav && ffmpeg -y -loglevel error -i q_raw.wav -ar 24000 -ac 1 user.wav
[ -f voice.wav ] || { espeak-ng -v en-us+f3 -s 140 "Hi there, this is Haru. I am calling to help people save money on their electricity bills. It only takes a minute, and I promise to keep it short and friendly." -w r_raw.wav && ffmpeg -y -loglevel error -i r_raw.wav -ar 24000 -ac 1 voice.wav; }
cp telesales.txt prompt.txt
rm -f infer.log; bash remote_infer.sh > infer.log 2>&1
