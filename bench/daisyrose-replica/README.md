# DaisyRose bench replica

A small, original benchmark pack for rerunning the *spirit* of Unbiased Bob's DaisyRose-27B vs
Qwen3.8-27B comparison (video `nIhoMVsNn7w`, 29 Nov 2026) on our own GPUs. His actual 86-task
Bob-Bench Wide set is private; this pack rebuilds the three task categories his video singles out
as discriminative. Background, sources and his results:
[../../docs/daisyrose-bbw-replication.md](../../docs/daisyrose-bbw-replication.md).

Scores from this pack are comparable **between our own runs**, not to his leaderboard.

## Layout

```
tasks/                     agent-visible task material (prompts, sealed sim, board images)
  psim-blackbox-mini/      identify a sealed particle sim's hidden constants + predict
  chess-fen/               12 board diagrams -> FEN (needs a vision-capable serving path)
  3d-one-shots/            five single-file HTML builds + rubric
grading/                   keep OUT of the agent's workspace: checkers and answers
score.py                   aggregates results.csv into Bob-style totals
```

## Protocol (matched to his)

- Sampling: temp 1.0, top-k 20, top-p 0.95, min-p 0, no penalties, max 65,536 output tokens.
- Reasoning effort xhigh, one run per task, no task time limit.
- One slot / one running request; erase the session (slot) before every task.
- The agent gets a shell, a workspace, and the task's `prompt.md`. It must not see `grading/` or
  read `simulator.py` (psim); both void the run.
- Report per task: score, wall seconds, input tokens, output tokens. `score.py` totals them.

## Model pair (fair comparison)

Run **both** models on the **same engine and quant class**, same sampling:

- DaisyRose-27B and base Qwen3.8-27B (unsloth UD-IQ4_XS or same-family quant).
- Report score **plus** task-hours and tokens, since his headline difference was quality per hour.

## Recipes per box

### RTX 5090 (llama.cpp, closest to his base-Qwen arm)

```
llama-server -m DaisyRose-27B-NVFP4-*.gguf \
  --ctx-size 196608 -ctk q8_0 -ctv q8_0 -np 1 \
  --temp 1.0 --top-k 20 --top-p 0.95 --min-p 0.0
```

- Model: [prithivMLmods/DaisyRose-27B-NVFP4-GGUF](https://huggingface.co/prithivMLmods/DaisyRose-27B-NVFP4-GGUF) (~21GB).
- MTP: the GGUF ships the head; enable your build's MTP/draft flag (his llama.cpp arm used
  `--spec-type draft-mtp --spec-draft-n-max 2` on b12568; flag names drift, check `--help`).
- Control: `unsloth/Qwen3.8-27B-GGUF` UD-IQ4_XS, identical flags.
- SGLang alternative (closest to his DaisyRose arm): his A6000 docker recipe at
  https://unbiasedbob.com/daisyrose/run-config.txt with `--max-running-requests 1`;
  see also the validated 5090 cookbook:
  https://docs.sglang.io/cookbook/autoregressive/RadixArk/DaisyRose-27B
- chess-fen needs the vision path (mmproj for llama.cpp, or SGLang's image backend). Skip the
  suite and say so if serving text-only.

### RX 7900 XTX (gfx1100)

NVFP4/Marlin does not apply on RDNA3.

- Today: llama.cpp ROCm build, Q4_K_M GGUF + MTP, same sampling as above.
- Later: [azjhf-dev/hipfire @ daisyrose-128k-dflash-gfx1100](https://github.com/azjhf-dev/hipfire/tree/daisyrose-128k-dflash-gfx1100)
  (MQ3 quant; the fast 128K DFlash verifier for gfx11 is still being ported - nothing on that
  branch has been compiled or run yet).

## Running and grading

1. Serve the model, give the agent one task folder at a time, paste `prompt.md` as the brief.
2. When the agent declares done, run the checker from `grading/<task>/` (needs Python 3;
   chess-fen's checker is dependency-free, `generate_boards.py` needs `python-chess` + `Pillow`).
3. 3d-one-shots are human-graded with `tasks/3d-one-shots/rubric.md` (open the HTML, 0-10 each).
4. Append rows to `results.csv`:
   `task,suite,score,max_score,seconds,input_tokens,output_tokens`
5. `python3 score.py results.csv` prints mean score %, full marks, zeros, task-hours, tokens.

## Known gaps vs his bench

- 7 replica tasks vs his 86; no coverage of his file-ring, memcached, swebench, kv-stress,
  comfyui, prime or patmatch families.
- Our psim task is smaller than psim-blackbox-xl (his: ~8h and 7 compactions for a perfect run).
- Chess boards are letter-rendered, not photographed diagrams; absolute scores will read lower
  than his. Fine for A/B, not for comparing to his 3.27/4.27.
- No timeout-penalty variant implemented; if you impose one, halve the score of any task still
  working at the deadline (his rule) and record both numbers.
