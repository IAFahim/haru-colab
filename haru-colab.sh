#!/bin/bash
# Quick start for Haru-122B (IQ2_S-IQ4_XS GGUF) on a Colab L4.
#   ./haru-colab.sh up                    create L4, install, cache-restore lib, download model (~6 min)
#   ./haru-colab.sh run user.wav out.wav  [reference.wav] [system prompt]  -> reply wav (25 s of silence appended)
#   ./haru-colab.sh down                  stop the runtime (stops billing)
# Needs: `colab` CLI signed in (colab usage), key ~/.ssh/colab_ed25519.pub.
# Notes: run long jobs detached over SSH; `colab exec` stalls on `&` commands and times out after 30 s silence.
set -euo pipefail
S=${SESSION:-haru}; HERE=$(cd "$(dirname "$0")" && pwd); K=$HOME/.ssh/colab_ed25519.pub
scpto(){ scp -q -i "${K%.pub}" -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ProxyCommand="$(command -v colab) ssh --proxy-mode -s $S -i $K --force" "${@:1:$#-1}" "root@colab:${@: -1}"; }
rssh(){ timeout "${T:-600}" colab ssh -s "$S" -i "$K" --force -- "$@"; }

case "${1:-}" in
up)
  colab sessions 2>&1 | grep -q "^\[$S\]" || colab new -s "$S" --gpu L4 --high-mem
  until rssh 'echo YES' 2>/dev/null | grep -qx YES; do sleep 5; done
  for t in 1 2 3 4 5 6; do scpto "$HERE/cache/libharu_llama.so" /content/ && break; echo "scp retry $t"; sleep 15; done
  for t in 1 2 3 4 5 6; do scpto "$HERE/remote_infer.sh" "$HERE/prompts/telesales.txt" /content/ && break; sleep 10; done
  rssh 'bash -s' <<'EOF'
set -e
cd /content
export HF_HUB_ENABLE_HF_TRANSFER=1
pip install -q cmake ninja hf_transfer 2>&1 | tail -1
[ -d Haru ] || git clone -q --depth 1 https://github.com/higurashi-ai/Haru
pip install -q -e ./Haru/haru -e ./Haru/haru_llama 2>&1 | tail -1
mkdir -p ~/.cache/haru_llama && cp /content/libharu_llama.so ~/.cache/haru_llama/   # prebuilt for sm_89 (L4); saves ~11 min
hf download higurashi-ai/Haru-122B-A10B-Preview-GGUF --include "IQ2_S-IQ4_XS/*" --include "codec.safetensors" --include "*.json" --local-dir /content/gguf 2>&1 | tail -1
command -v ffmpeg >/dev/null
echo ready
EOF
  ;;
run)
  IN=$2; OUT=$3; REF=${4:-}; PROMPT=${5:-"You are Haru, a friendly, curious assistant. Answer briefly."}
  colab upload -s "$S" "$IN" /content/user.wav
  if [ -n "$REF" ]; then colab upload -s "$S" "$REF" /content/voice.wav; fi
  rssh "rm -f /content/infer.log; cat > /content/prompt.txt <<'P'
$PROMPT
P
setsid nohup bash /content/remote_infer.sh > /content/infer.log 2>&1 < /dev/null & sleep 1; echo started"
  until rssh 'grep -q EXIT= /content/infer.log' 2>/dev/null; do sleep 15; done
  rssh 'grep -E "frames|EXIT" /content/infer.log'
  colab download -s "$S" /content/reply.wav "$OUT"
  colab download -s "$S" /content/transcript.jsonl "${OUT%.wav}.jsonl"
  python3 -c "import json,sys;print('TEXT:',''.join(json.loads(l)['text'] for l in open(sys.argv[1])))" "${OUT%.wav}.jsonl"
  ;;
down) colab stop -s "$S"; colab usage | head -1 ;;
*) sed -n 2,6p "$0" ;;
esac
