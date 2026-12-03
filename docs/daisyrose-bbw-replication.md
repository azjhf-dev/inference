# DaisyRose-27B vs Qwen3.8-27B: Unbiased Bob's benchmark, extracted and made rerunnable

Write-up of the 34-min video `nIhoMVsNn7w` (29 Nov 2026) and its published run data, plus a
runnable replica pack in [../bench/daisyrose-replica](../bench/daisyrose-replica) for our own cards.

Sources:

- Video page and chapters: https://unbiasedbob.com/daisyrose/
- His run configs (engines, flags, what differs): https://unbiasedbob.com/daisyrose/run-config.txt
- Bob-Bench Wide board: https://unbiasedbob.com/bbw/
- All 86 task names (from his UnbiasedStrata R2 audit):
  https://unbiasedbob.com/bbw/unbiasedstrata-r2-audit.html
- Model: https://huggingface.co/RadixArk/DaisyRose-27B (NVFP4 used in the video)

Checked 2026-12-03.

## TL;DR

| Run | Score | Full marks (of 86) | Task-hours | Tokens out |
|---|---|---|---|---|
| DaisyRose-27B NVFP4 (SGLang, 1x A6000 48GB) | 98.6% | 81 | 27.7 | 4.84M |
| Qwen3.8-27B UD-IQ4_XS (llama.cpp, 1x 3090 Ti 24GB) | 94.7% | 77 | 37.3 | 4.52M |

He says 94.5 aloud; his config file says 94.7 (93.6 before one regrade). The runs are **not
matched**: different engine, quant, card and concurrency, one run per task. DaisyRose at medium
reasoning with task time limits scored 89.8% in 7.79 task-hours on the same A6000.

## What he ran

- Bob-Bench Wide: 86 software-engineering tasks, 1 run each, pi harness 0.85.1, xhigh reasoning,
  no task time limit.
- Sampling, both models: temp 1.0, top-k 20, top-p 0.95, min-p 0, no penalties, max 65,536
  output tokens per reply.

### DaisyRose arm (SGLang 0.5.19, RTX A6000 48GB)

- RadixArk/DaisyRose-27B NVFP4 weights via Marlin; DSpark draft (Qwen3.8-27B-DSpark, 8 tokens,
  0.40 acceptance).
- 262K server context, 192K harness window, FP8 KV cache, 48GB host-RAM cache tier, 2 concurrent
  requests. 46.9GB VRAM peak. 81 tok/s single request, 130 summed over two.
- Cache not flushed between tasks (shared ~1,600-token system prefix).
- For the visual one-shots he restarted with a thinking cap (32K think tokens) after two prompts
  spent the whole 65,536-token reply on reasoning, and switched image backend after GPU OOMs from
  many screenshots in context.

### Base Qwen arm (llama.cpp b12568, RTX 3090 Ti 24GB)

- unsloth/Qwen3.8-27B UD-IQ4_XS, all 66 layers on GPU, MTP draft (n-max 2, 0.73 acceptance),
  ctx 196608, q8_0 KV, one slot, slot erased before every task.
- 22.6GB VRAM peak, 39 tok/s decode, 554 tok/s prompt read.

## Task-level notes from the video

- **psim-blackbox-xl** (his hardest task): DaisyRose 10/10 after ~8h and 7 context compactions.
  Under a strict time limit: 93% raw, cut to 43% by the still-working-at-deadline penalty. Very
  few models score anything on it; Qwen3.8 Flash Next is one of the only high scorers.
- **Bash timeout behavior**: DaisyRose median 10 min per command vs base Qwen 5 min.
- **Chess screenshot to FEN** (vision): DaisyRose slightly worse, 3.27 vs 4.27 average,
  ~7K tokens per board.
- **3D / visual one-shots** (Corvette, fireworks, lighthouse, skate game, card game): DaisyRose
  mostly better.
- His tier-list take differs from this video's headline: strong model, but a Qwen clone with a
  marketing table; no matched-hardware evidence it beats base Qwen.

## The task set is private

Bob-Bench Wide is 86 **private** tasks ("same harness for every configuration", scores published
on his board only). As of 2026-12-03 I found no public download of the task files on his site or
GitHub. What is public: every task name and per-task outcome for the UnbiasedStrata R2 arm (audit
link above). Family census of the 86 names:

- psim (particle-sim) x9: arc, basic, blackbox, blackbox-sealed, blackbox-xl, collide, fixbugs,
  nbody, nbody-terse
- comfyui x6, file-ring x9, prime-* x10, memcached-* x5, swebench-* x6
- kv-stress (long-context) x4, py2c x3, patmatch x3, conv-dim x3, countdown x2
- rex/vm/psim "blackbox-sealed" variants, plus singletons: api-contract-drift, fmtspec-mini,
  framed-kv, jsoncanon, minesweeper-server, minesweeper3d-server, no-op-trap, numba-stencil-modes,
  regex-golf, sql-join-order, statefile-migrate, strided-conv-inverse, tcp-reno,
  transformer-shape, udiff-apply, verify-before-claim, write-hello, write-hello-word

If we want the real set, the route is asking him (X @rskjr or admin@unbiasedbob.com). Until then
the replica below is the honest option.

## The replica pack

[../bench/daisyrose-replica](../bench/daisyrose-replica) builds original tasks in the three
categories the video singles out as discriminative, matched to his published sampling and
protocol:

1. **psim-blackbox-mini** - a sealed particle simulator with hidden constants to identify and a
   held-out prediction, in the spirit of his psim-blackbox-xl.
2. **chess-fen** - 12 generated board diagrams to transcribe to FEN (needs the vision path).
3. **3d-one-shots** - five single-file HTML/Three.js builds (Corvette, fireworks, lighthouse,
   skate game, card game) with a 0-10 rubric.

What it cannot do: reproduce his exact 86 tasks, his pi harness internals, or his grading
weights. Scores from the replica are comparable between our own runs, not to his leaderboard.

## Rerunning on our boxes

Full recipes and flags: [../bench/daisyrose-replica/README.md](../bench/daisyrose-replica/README.md).

- **RTX 5090**: llama.cpp with the 21GB NVFP4 GGUF
  ([prithivMLmods/DaisyRose-27B-NVFP4-GGUF](https://huggingface.co/prithivMLmods/DaisyRose-27B-NVFP4-GGUF)),
  MTP on, ctx 196608, q8_0 KV, one slot. Expected ~85 tok/s decode without speculative decoding
  (measured on the same model shape), ~100-115 tok/s with MTP (inferred, not measured). SGLang
  has a validated 5090 + NVFP4 recipe
  ([cookbook](https://docs.sglang.io/cookbook/autoregressive/RadixArk/DaisyRose-27B)) but publishes
  no tok/s.
- **RX 7900 XTX (gfx1100)**: NVFP4/Marlin does not apply. llama.cpp ROCm + Q4_K_M GGUF today;
  [azjhf-dev/hipfire @ daisyrose-128k-dflash-gfx1100](https://github.com/azjhf-dev/hipfire/tree/daisyrose-128k-dflash-gfx1100)
  (MQ3) once the gfx11 DFlash verifier lands.
- **Fair comparison protocol**: same engine and quant for both DaisyRose and base Qwen3.8-27B,
  same sampling, one slot, xhigh, no time limit, fresh session per task. Report score plus
  task-hours and tokens, like he does.
