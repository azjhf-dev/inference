# Inkling 2 Mini on the RTX 3080 10 GB: llamAmpere v0.8 vs atomic-engine

Head-to-head plan for the standalone 3080 box. Trigger: r/LocalLLM post on llamAmpere
v0.8 (https://www.reddit.com/r/LocalLLM/s/nw5TA6ijeB), released 2026-12-03
(https://github.com/JakeATX/llamAmpere, MIT, llama.cpp v1.0 fork tuned for RTX 30-series).

## Contenders

| | Arm A: llamAmpere v0.8 | Arm B: atomic-engine @ inkling2-cuda-ampere |
|---|---|---|
| Repo | https://github.com/JakeATX/llamAmpere (tag v0.8) | https://github.com/azjhf-dev/atomic-engine/tree/inkling2-cuda-ampere |
| Route | Experts in page-locked host RAM, uploaded to the card on demand (Linux) | Experts streamed from SSD per token (pread + page cache) |
| Model file | `Inkling-2-Mini-ATX-8GB-10GB-3.7bpw.gguf` (12.2 GB) from https://huggingface.co/jakeatx/Inkling-2-Mini-ATX-SmallCard-GGUF | `Inkling-2-Mini-AD-IQ2_M.gguf` (8.7 GB) from https://huggingface.co/AtomicChat/Inkling-2-Mini-GGUF (rev 3095098) |
| Launch | `llama-server --preset 10ink -m <file>` (no drafter on small cards; single user) | build from source (cmake + CUDA toolkit), launch per docs/atomic-engine-inkling-cuda-ampere.md |
| Free RAM needed | ~16 GB (model file + max(4 GiB, 10%) for page-locking; slower page-cache path below that) | ~6 GB ledger + page cache; 16 GB recommended |
| Speed evidence | 86.05 tok/s decode at ~100K prompts on a 3090 Ti capped to 10,240 MiB (author-measured, 6 runs, v0.8 A/B). On a real 3080 (`10dense`, dense 27B): 48.6 tok/s at 189K on PCIe 4.0 x16, 34.4 on x8 | 5-10 tok/s estimate, computed from GGUF geometry at ~2-3 GB/s NVMe; never run on a GPU |
| Maturity | Release binary (Ubuntu 22.04+, driver R550+, no CUDA toolkit needed); v0.7.0.1 fixed a 3080-specific startup bug | Compile-checked snapshot of AtomicBot-ai/atomic-engine e110381 + admission patch; qualification checklist never executed |

## Pre-run verdict

llamAmpere wins on paper by roughly an order of magnitude and is the default answer for
"Inkling 2 Mini on the 3080". atomic-engine's SSD-streaming route only stays relevant if
the box can't free ~16 GB of RAM (its RAM ledger is much smaller) or isn't Linux
(page-locked experts are Linux-only; the Windows build falls back to a slower path).
Nothing is measured on this card yet: run the bench before retiring the fork.

## Box requirements

- Linux (Ubuntu 22.04+ for the release binary), NVIDIA driver R550+.
- ~40 GB free disk (two model files + release tar + build tree for arm B).
- ~16 GB free RAM for the fast path on arm A.
- PCIe 4.0 x16 slot strongly preferred: small-card presets stream experts over PCIe
  while decoding; x8 or PCIe 3.0 cuts long-context decode roughly 25-40% (author's
  measurements in the README).

## Run it

Copy [scripts/bench-3080-inkling2.sh](../scripts/bench-3080-inkling2.sh) to the 3080 box and:

```bash
chmod +x bench-3080-inkling2.sh
./bench-3080-inkling2.sh a       # llamAmpere arm only (front-runner, ~15 min + 14 GB downloads)
./bench-3080-inkling2.sh both    # add the atomic-engine arm (source build, ~30-60 min more)
LONG=1 ./bench-3080-inkling2.sh a   # also run a ~100K-token prompt on arm A
```

The script captures box facts (GPU, driver, PCIe link width, RAM, disk), downloads and
checksum-verifies the release tar and model(s), serves each engine, measures prompt and
decode tok/s at short and ~8K-token prompts, and for arm B also runs the fork's own
correctness gate (64 greedy tokens, flash-attention on vs off). Results land in
`results/3080-inkling2-<timestamp>.json` plus a markdown summary row to paste back here.

## What to do with the result

- If arm A lands anywhere near its 10 GB-capped reference (~86 tok/s at 100K), retire
  atomic-engine @ inkling2-cuda-ampere (keep the branch as history) and update
  [the 3080 section of the README](../README.md).
- If arm A fails to start or is slow, check PCIe link width (`nvidia-smi -q -d PCI`),
  free RAM during the run, and whether page-locking engaged (`LLAMA_PINHOST=0` A/B).
- atomic-engine's branch documents its own first-run qualification gates (VRAM/RAM caps,
  FA on/off parity) in docs/atomic-engine-inkling-cuda-ampere.md on that branch; the
  script automates the two that matter.

## Sources

- llamAmpere v0.8 release notes (speed table, page-locked experts, downloads):
  https://github.com/JakeATX/llamAmpere/releases/tag/v0.8
- llamAmpere README (10ink quick start, PCIe x16 measurements incl. a real 3080):
  https://github.com/JakeATX/llamAmpere
- Small-card model file (12,206,278,464 bytes):
  https://huggingface.co/jakeatx/Inkling-2-Mini-ATX-SmallCard-GGUF
- atomic-engine Ampere plan (budget math, launch flags, qualification gates, est. 5-10 tok/s):
  https://github.com/azjhf-dev/atomic-engine/blob/inkling2-cuda-ampere/docs/atomic-engine-inkling-cuda-ampere.md
- Reddit thread that kicked this off: https://www.reddit.com/r/LocalLLM/s/nw5TA6ijeB

All speed claims above are author-reported or computed, not measured on this box.
