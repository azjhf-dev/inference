# Inference

Main index for my local-inference boxes: what runs where, and the forks behind each setup.

| Box | Cards | Role |
|---|---|---|
| Main rig | RTX 5090 32 GB + RTX 5060 Ti 16 GB, 128 GB RAM | Daily driver, Basalt |
| Standalone | RTX 3080 10 GB (Ampere) | Small-model / offload experiments |
| RDNA3 box | RX 7900 XTX 24 GB (gfx1100) | AMD engine testing |

Engine-by-GPU benchmark matrix (sourced community rows): [gpu-engine-compare](https://azjhf-dev.github.io/gpu-engine-compare) ([repo](https://github.com/azjhf-dev/gpu-engine-compare)).

## RTX 5090 + RTX 5060 Ti

Basalt is the main engine here ([fork](https://github.com/azjhf-dev/basalt)).

- **Current setup: two models at once, one per card.** Qwen3.8-Flash-Next as ISTA GSQ-RCO
  IQ3_S on the 5090, Inkling 2 Mini on the 5060 Ti. Guide, pack-conversion steps and the
  dual-server launcher: [basalt @ qfn-iq3s-5090-inkling2-5060ti](https://github.com/azjhf-dev/basalt/tree/qfn-iq3s-5090-inkling2-5060ti).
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
- **Inkling 2 Mini on 10 GB**: SSD expert-streaming via [atomic-engine @ inkling2-cuda-ampere](https://github.com/azjhf-dev/atomic-engine/tree/inkling2-cuda-ampere).
  Estimate ~5-10 tok/s (SSD-bound); not yet run on the card.

## RX 7900 XTX (gfx1100)

- **Engine comparison for Qwen3.8-27B (dense)**: Hipfire fastest at 8K-64K, Strata second,
  llama.cpp baseline, Avalon not in this race. Full numbers and sources: [docs/gfx1100.md](docs/gfx1100.md).
- **Inkling 2 Mini on RDNA3**: launch profile on [lucebox @ rdna3-7900xtx](https://github.com/azjhf-dev/lucebox/tree/rdna3-7900xtx);
  engine leaderboard repo azjhf-dev/inkling2-mini-7900xtx (private, parked pending ROCm-box tests).
- **Avalon** ([repo](https://github.com/azjhf-dev/Avalon)): Inkling 2 Mini arch + per-head-mask flash
  attention for CUDA and HIP (RDNA3 at upstream parity, needs a ROCm box to test) on
  [inkling2-mini](https://github.com/azjhf-dev/Avalon/tree/inkling2-mini) and
  [inkling2-upstream-sync-1124](https://github.com/azjhf-dev/Avalon/tree/inkling2-upstream-sync-1124).

## Notes

- Forks stay forks: fixes are not sent upstream by default.
- Nothing here is GPU-tested unless a section says so; most branches are compile/CPU-checked
  and wait on runs on the boxes above.
