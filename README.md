# Inference

Main index for my local-inference boxes: what runs where, and the forks behind each setup.

| Box | Cards | Role |
|---|---|---|
| Main rig | RTX 5090 32 GB + RTX 5060 Ti 16 GB, 128 GB RAM | Daily driver, Basalt |
| Standalone | RTX 3080 10 GB (Ampere) | Small-model / offload experiments |
| RDNA3 box | RX 7900 XTX 24 GB (gfx1100) | AMD engine testing |

Engine-by-GPU benchmark matrix (sourced community rows): [gpu-engine-compare](https://azjhf-dev.github.io/gpu-engine-compare) ([repo](https://github.com/azjhf-dev/gpu-engine-compare)).

Benchmark replications: [DaisyRose-27B vs Qwen3.8-27B](docs/daisyrose-bbw-replication.md) - extract of the Bob-Bench Wide video run plus a runnable replica pack ([bench/daisyrose-replica](bench/daisyrose-replica)); needs runs on the 5090 / 7900 XTX.

## RTX 5090 + RTX 5060 Ti

Basalt is the main engine here ([fork](https://github.com/azjhf-dev/basalt)).

- **Current setup: two models at once, one per card.** Qwen3.8-Flash-Next as ISTA GSQ-RCO
  IQ3_S on the 5090, Inkling 2 Mini on the 5060 Ti. Guide, pack-conversion steps and the
  dual-server launcher: [basalt @ qfn-iq3s-5090-inkling2-5060ti](https://github.com/azjhf-dev/basalt/tree/qfn-iq3s-5090-inkling2-5060ti).
- **Swift vs base Inkling 2 Mini head-to-head** on the 5060 Ti: does the Swift fine-tune really
  cut thinking tokens at flat quality? A/B harness (tokens-to-answer, tok/s, loop markers) on the
  same branch - [swift-inkling2-headtohead](https://github.com/azjhf-dev/basalt/blob/qfn-iq3s-5090-inkling2-5060ti/docs/models/swift-inkling2-headtohead.md).
  Needs a run on the box.
- **Tenet Inkling 2 Mini Unslop on the 5060 Ti** (~103 tok/s decode reported, self-reported by
  the packager): native .basalt pack, replication plan on the same branch -
  [tenet-inkling2-5060ti-replication](https://github.com/azjhf-dev/basalt/blob/qfn-iq3s-5090-inkling2-5060ti/docs/models/tenet-inkling2-5060ti-replication.md).
  Needs a run on the box.
- **Dual-card Qwen3.8-Flash-Next** (both cards on one model): prefill crash fix on
  [fix-qwen4exp-mmq-preload](https://github.com/azjhf-dev/basalt/tree/fix-qwen4exp-mmq-preload),
  verified 8/8 on this box (~642-660 tok/s at 512K ctx / 128). Measured: 5090 alone 240 tok/s,
  5090 + 5060 Ti 360 tok/s (NVFP4).
- **Runtime LoRA** for Basalt (Harness-style adapters): [lora-adapter](https://github.com/azjhf-dev/basalt/tree/lora-adapter).
- **Inkling 2 Mini** design doc + scaffolding: [inkling2-mini](https://github.com/azjhf-dev/basalt/tree/inkling2-mini)
  (upstream v0.6.0 now runs it natively, including 64-way batching on one 5090).
- **ERNIE 5.5 Flash port**: [ernie55-flash-port](https://github.com/azjhf-dev/basalt/tree/ernie55-flash-port).
- **DeepSeek V4.1 Flash pruned-experts**: [deepseek41-pruned-experts](https://github.com/azjhf-dev/basalt/tree/deepseek41-pruned-experts).
- **vLLM fork** (FP8 W8A16 for SM120): [vllm @ inkling2-mini-sm120-fp8](https://github.com/azjhf-dev/vllm/tree/inkling2-mini-sm120-fp8).
- **HyperInkling for Blackwell**: [HyperInkling @ blackwell-sm120](https://github.com/azjhf-dev/HyperInkling/tree/blackwell-sm120).
- **NInfer QAD converter override**: [ninfer-qad](https://github.com/azjhf-dev/ninfer-qad).

## RTX 3080 10 GB (Ampere)

- **Qwen3.8-Flash-Next IQ3_S on Strata**: community-proven usable on this exact class of box
  (>40 tok/s bursts with 64 GB DDR4, experts on disk; 8 GB VRAM data points too).
  Numbers and sources: [docs/3080.md](docs/3080.md).
- **Inkling 2 Mini on 10 GB: llamAmpere v0.8 vs atomic-engine head-to-head** - llamAmpere's
  `--preset 10ink` + new 3.7 bpw small-card file is the front-runner (author-measured 86 tok/s
  decode at ~100K prompts on a 3090 Ti capped to 10 GB); the SSD-streaming fork
  ([atomic-engine @ inkling2-cuda-ampere](https://github.com/azjhf-dev/atomic-engine/tree/inkling2-cuda-ampere),
  est. 5-10 tok/s) drops to fallback for low-RAM boxes. Plan, evidence and one-command bench:
  [docs/3080-llamampere-vs-atomic-engine.md](docs/3080-llamampere-vs-atomic-engine.md).
  Not yet run on the card.

- **Qwen4-35B-A3B on an 8 GB card via Avalon** (r/ROCm post, 2026-12-10, vetted 2026-12-10): author
  measured 71 tok/s decode / ~1.8-2.0k tok/s prefill at 19K prompt, 41 tok/s at 250K, on a rented RTX 3060 Ti 8 GB
  (262K ctx, 5.09 bpw hybrid, experts in RAM, MTP drafting; one run each, author-reported, not replicated here).
  Engine: [freriadoc/Avalon](https://github.com/freriadoc/Avalon) (MIT, 565 stars, since 2026-10, no advisories, no release binaries);
  model: [freriadoc/Qwen4-35B-A3B-Avalon-GGUF](https://huggingface.co/freriadoc/Qwen4-35B-A3B-Avalon-GGUF) (GGUF, no pickle files).
  Closest to this 10 GB card; needs a run here. Source: [r/ROCm thread](https://www.reddit.com/r/ROCm/comments/1yh06ui/).

## RX 7900 XTX (gfx1100)

- **Engine comparison for Qwen3.8-27B (dense)**: Hipfire fastest at 8K-64K, Strata second,
  llama.cpp baseline, Avalon not in this race. Full numbers and sources: [docs/gfx1100.md](docs/gfx1100.md).
- **Inkling 2 Mini on RDNA3**: launch profile on [lucebox @ rdna3-7900xtx](https://github.com/azjhf-dev/lucebox/tree/rdna3-7900xtx);
  engine leaderboard repo azjhf-dev/inkling2-mini-7900xtx (private, parked pending ROCm-box tests).
- **Avalon** ([repo](https://github.com/azjhf-dev/Avalon)): Inkling 2 Mini arch + per-head-mask flash
  attention for CUDA and HIP (RDNA3 at upstream parity, needs a ROCm box to test) on
  [inkling2-mini](https://github.com/azjhf-dev/Avalon/tree/inkling2-mini) and
  [inkling2-upstream-sync-1124](https://github.com/azjhf-dev/Avalon/tree/inkling2-upstream-sync-1124).
- **Watch: Carnelian** ([android-imdad/Carnelian](https://github.com/android-imdad/Carnelian)) - unproven,
  19 stars as of 2026-12-10. Fork of [Niko1221/Strata](https://github.com/Niko1221/Strata); under the
  100-star bar, so watching stars and activity before any adoption.

## EXL3 engines (ExLlamaV3 format)

Checked 2026-12-01. EXL3 is CUDA-first, so this applies to the 5090 and the 5060 Ti 16 GB;
nothing here is run on the boxes yet. Surfaced via an r/LocalLLaMA post on the Inkling 2 Mini
quants below.

- **ExLlamaV3** ([turboderp-org/exllamav3](https://github.com/turboderp-org/exllamav3), MIT,
  created 2025-04, ~1.9k stars, maintained by turboderp): the engine behind the EXL3 trellis
  format. Latest release **v1.6.7** (2026-11-13); Inkling 2 Mini support needs **v1.6.8, not
  yet released** - use the `dev` branch (head 58ae302, 2026-11-29) until then.
- **TabbyAPI** ([theroyallab/tabbyAPI](https://github.com/theroyallab/tabbyAPI), AGPL-3.0,
  ~1.5k stars): the standard OpenAI-compatible server front end for ExLlamaV3.
- **Inkling 2 Mini EXL3 quants** ([turboderp/Inkling-2-Mini-exl3](https://huggingface.co/turboderp/Inkling-2-Mini-exl3),
  published 2026-11-28 by the ExLlamaV3 author): SC quants at 2.10 / 2.60 / 3.10 / 3.60 / 4.10 /
  5.10 bpw, card requires v1.6.8 or `dev`. The 26B MoE at 4-5 bpw should sit comfortably on the
  5060 Ti 16 GB; untested. Fresh upload (141 downloads at check) - treat as experimental until
  community runs confirm quality.
- **tqLLM** ([turbo-tan/tqllm](https://github.com/turbo-tan/tqllm), Apache-2.0, created
  2026-10-02, 159 stars, active; latest tag v1.9.4, main at 61d5f42 2026-11-26): C++ CUDA/Metal
  engine that also loads EXL3 folders (trellis kernels credited to ExLlamaV3). EXL3 paths:
  Qwen3.8-27B on NVIDIA 16 GB+ (both cards here in principle) and GLM-5.3-Flash /
  MiniMax-M3.1-Flash on one 128 GB GB10 (not these boxes). Its published 5060 Ti / 3090 numbers
  are for its own TurboQuant formats, **not EXL3** - no EXL3 5060 Ti speed figures published
  anywhere yet. All numbers author-reported.
- **Adoption flags**: ExLlamaV3 + TabbyAPI are the established pair (multi-year, ~1.9k / ~1.5k
  stars). tqLLM is unproven: two months old, effectively one author, self-reported benchmarks.
- **Supply chain**: light check only. ExLlamaV3 compiles CUDA/C++ extensions at install,
  TabbyAPI is Python on top. tqLLM also ships release binaries - prefer building from the tagged
  source. No binary audit or hash verification done.
- **RDNA3 note**: EXL3 on the 7900 XTX is unproven (ExLlamaV3 has a `dev_rocm_test` branch).
  The only gfx1100 EXL3 numbers so far are the dual-7900-XTX fork rows on
  [gpu-engine-compare](https://azjhf-dev.github.io/gpu-engine-compare) (single r/ROCm source).

## Notes

- Forks stay forks: fixes are not sent upstream by default.
- Nothing here is GPU-tested unless a section says so; most branches are compile/CPU-checked
  and wait on runs on the boxes above.
