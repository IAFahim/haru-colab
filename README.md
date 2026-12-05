# haru-colab

Run [Haru-122B-A10B-Preview](https://huggingface.co/higurashi-ai/Haru-122B-A10B-Preview-GGUF) (full-duplex speech model) on a Google Colab runtime from the terminal with the official [`colab` CLI](https://github.com/googlecolab/google-colab-cli), with a solar telesales character as the demo.

## Results (measured on Colab Pro)

| Runtime | Build | GPU / RAM | ms per frame | Real time? |
|---|---|---|---|---|
| L4 | IQ2_S-IQ4_XS GGUF (48.5 GiB) | 23 GB / 52 GB | 281 (warm) | No, about 2x too slow. Offline only. |
| A100 80GB | NVFP4 GGUF (72.3 GiB), `--gpu-expert-layers 40` | 80 GB / 167 GB | **66.8** | **Yes**, about 2x faster than needed (133 ms) |

A100 allocation depends on capacity (HTTP 503 until it frees up). G4 and H100 were refused on this plan.

## Samples

All inputs are synthetic (espeak), so the customer side is robotic. They show the pipeline and that the model follows the script, not how it handles real objections.

- `samples/a100-nvfp4-telesales/`: Haru as a Sunrise Solar caller (`prompts/telesales.txt`). Customer line: "Hello? Yes, this is John. Um, what is this about?" Transcript: see `transcript.txt`.
- `samples/l4-iq2-generic/`: smaller build, generic character card.

## Use

Needs `colab` signed in (`uv tool install google-colab-cli`, then any command runs the OAuth flow) and an ed25519 key at `~/.ssh/colab_ed25519(.pub)`.

```bash
./a100_pipeline.sh            # allocate A100 (retries), build sm_80, download models, run the telesales test, download results, stop
RESUME=1 ./a100_pipeline.sh   # resume against an A100 session that is already up
./haru-colab.sh up            # L4: install, restore prebuilt lib from cache/, download IQ2 model
./haru-colab.sh run in.wav out.wav [voice.wav]
./haru-colab.sh down
```

Build once, then cache: `python -m haru_llama.build --cuda-architectures 89` (L4) or `80` (A100) takes about 11-13 min; the pipeline downloads the resulting `libharu_llama.so` into `cache/` (ignored by git). The L4 `up` expects `cache/libharu_llama.so`.

## Gotchas

- Run `python -m haru_llama.build` from outside the Haru repo directory, otherwise the patches are not found.
- Give `hf download` one `--include` per pattern, and include the root `*.json` files.
- Append silence to the input (`remote_infer.sh` does 25 s); the reply is cut off at the input length otherwise.
- The Colab file API fails on a 90 MB upload (HTTP 500). Use `scp` through `colab ssh --proxy-mode` as the scripts do.
- `colab exec` hangs on background `&` commands; run long jobs detached over SSH. A keep-alive `colab exec` loop stops Colab from culling a runtime that only sees SSH traffic (a runtime did vanish once without it, cause unconfirmed).
- Always stop the runtime when done (`colab stop -s <name>`). An A100 costs roughly 6 compute units per hour.
