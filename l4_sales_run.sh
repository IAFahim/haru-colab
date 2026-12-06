#!/bin/bash
H=$HOME/colab-haru; TAG=${TAG:-l4_sales_v2}
PROMPT=$(cat $H/prompts/telesales.txt)
for i in $(seq 1 30); do
  colab new -s haru --gpu L4 2>&1 | tail -1 | grep -q READY && break
  colab sessions 2>&1 | grep -q '^\[haru\]' && break
  echo "L4 alloc try $i failed $(date +%T)"; sleep 45
done
colab sessions 2>&1 | grep -q '^\[haru\]' || { echo "L4_GAVE_UP"; exit 1; }
trap '$H/haru-colab.sh down >/dev/null 2>&1; echo L4_STOPPED' EXIT
$H/haru-colab.sh up || { echo L4_UP_FAILED; exit 1; }
$H/haru-colab.sh run $H/voices/private/customer_ch1_22_35.wav $H/out_a100/reply_$TAG.wav $H/voices/private/haru_ref_sales_ch0.wav "$PROMPT" || { echo L4_RUN_FAILED; exit 1; }
echo L4_DONE
