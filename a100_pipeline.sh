#!/bin/bash
# Unattended: allocate A100 (retry), prep (prebuilt sm_80 lib if cached), run telesales test on NVFP4, stop.
# Env: VOICE=<wav for Haru's voice> CUSTOMER=<wav for the caller> TAG=<output suffix> RESUME=1 (skip scp/prep start)
H=$HOME/colab-haru; K=$HOME/.ssh/colab_ed25519.pub; S=a100; TAG=${TAG:-nvfp4}; OUT=$H/out_a100; mkdir -p $OUT
R(){ timeout "${T:-120}" colab ssh -s $S -i $K --force -- "$@" 2>&1 | grep -v -- '--force'; }
scpto(){ scp -q -i ${K%.pub} -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ProxyCommand="$(command -v colab) ssh --proxy-mode -s $S -i $K" "${@:1:$#-1}" "root@colab:${@: -1}"; }
if ! colab sessions 2>&1 | grep -q "^\[$S\]"; then
for i in $(seq 1 40); do
  o=$(colab new -s $S --gpu A100 --high-mem 2>&1 | tail -3); echo "alloc try $i $(date +%T): $(echo "$o"|tail -1|cut -c1-100)"
  echo "$o" | grep -q READY && break; echo "$o" | grep -qi rejected && { echo NOT_ENTITLED; exit 2; }; sleep 45
done
fi
colab sessions 2>&1 | grep -q "^\[$S\]" || { echo GAVE_UP; exit 1; }
# keep-alive kernel job so Colab sees activity
( printf 'import time\nfor i in range(400):\n    time.sleep(20); print(i, flush=True)\n' | colab exec -s $S --timeout 90 >/dev/null 2>&1 ) & KA=$!
trap 'kill $KA 2>/dev/null; colab stop -s $S >/dev/null 2>&1; echo STOPPED' EXIT
if [ -z "$RESUME" ]; then
  ST=$(mktemp -d); [ -n "$VOICE" ] && cp "$VOICE" $ST/voice.wav; [ -n "$CUSTOMER" ] && cp "$CUSTOMER" $ST/user.wav
  [ -f $H/cache/libharu_llama_sm80.so ] && cp $H/cache/libharu_llama_sm80.so $ST/
  until R 'echo YES' | grep -qx YES; do sleep 5; done   # wait for sshd
  for t in 1 2 3; do scpto $H/prep_a100.sh $H/remote_infer.sh $H/prompts/telesales.txt $H/tele_test.sh $ST/* /content/ && break; echo "scp retry $t"; sleep 10; done
  R 'ls /content/libharu_llama_sm80.so /content/voice.wav /content/user.wav 2>&1 | head -4'
fi
[ -n "$RESUME" ] || R 'rm -f /content/prep.done; setsid nohup bash /content/prep_a100.sh > /content/prep.log 2>&1 < /dev/null & sleep 1; echo prep-started'
until R 'test -f /content/prep.done && echo YES' | grep -qx YES; do sleep 30; if ! colab sessions 2>&1 | grep -q "^\[$S\]"; then echo RUNTIME_DIED; trap - EXIT; exit 3; fi; done
R 'grep -E "BUILD_EXIT|DL_EXIT" /content/build.log /content/dl.log; echo build_secs=$(( $(cat /content/build.end)-$(cat /content/build.start) )); ls ~/.cache/haru_llama; du -sh /content/gguf/*'
# telesales test on NVFP4, many expert layers on GPU
R 'cd /content; sed -i "s|^cp telesales.txt prompt.txt|cp telesales.txt prompt.txt; export QUANT=NVFP4 EXTRA=\"--gpu-expert-layers 40\"|" tele_test.sh; setsid nohup bash tele_test.sh > tele.log 2>&1 < /dev/null & sleep 1; echo test-started'
until R 'grep -q EXIT= /content/infer.log && echo YES' | grep -qx YES; do sleep 20; if ! colab sessions 2>&1 | grep -q "^\[$S\]"; then echo RUNTIME_DIED; trap - EXIT; exit 3; fi; done
T=60 R 'grep -E "frames|EXIT|Error|error|out of memory" /content/infer.log | tail -8 | cut -c1-250; nvidia-smi --query-gpu=memory.used --format=csv,noheader; echo secs=$(( $(cat /content/infer.end)-$(cat /content/infer.start) ))'
colab download -s $S /content/reply.wav $OUT/reply_$TAG.wav 2>&1 | tail -1
colab download -s $S /content/transcript.jsonl $OUT/transcript_$TAG.jsonl 2>&1 | tail -1
colab download -s $S /content/infer.log $OUT/infer_$TAG.log 2>&1 | tail -1
[ -f $H/cache/libharu_llama_sm80.so ] || colab download -s $S /root/.cache/haru_llama/libharu_llama.so $H/cache/libharu_llama_sm80.so 2>&1 | tail -1
python3 -c "import json;print('TEXT:',repr(''.join(json.loads(l)['text'] for l in open('$OUT/transcript_$TAG.jsonl'))))"
echo PIPELINE_DONE
