# gfx1100 (RX 7900 XTX): Qwen4-35B-A3B engines and the swarm config

**Answer: Strata.** It is the only engine with a proven multi-slot deployment on gfx1100.
Nothing here was run by me. All numbers are self-reported by the linked sources.

Two modes, pick one per card:

- **Single stream, fastest:** Sikianri DFlash2 build, 262,144 ctx, 163-210 t/s decode.
- **Swarm:** same engine and weights, config change only, no draft model. ~55-60 t/s per session at 4 sessions.
- **Both:** one engine per card, not more slots per card.

## Engine ranking (Qwen4-35B-A3B on a 7900 XTX)

| # | Engine | Status | Swarm story |
|---|---|---|---|
| 1 | Strata ([Niko1221/Strata](https://github.com/Niko1221/Strata)) + Sikianri build | Reproducible, MIT, replay-verified | Yes, `--batch N` (see below) |
| 2 | Theblackcat98/rdna3-qwen4-opt | Fastest measured (144-194 t/s at 256K populated KV, ~3x stock HIP) but one person, days old, self-reported, no third-party repro. Track, don't bet on it | None, single-stream engine |
| 3 | Avalon | 81 t/s with MTP at 250K filled, ~151 t/s short prompt. Experts in RAM, young Qwen4 support | None |
| 4 | llama.cpp (ROCm/Vulkan) | Safe fallback, 106-147 t/s interactive, 262K fits with q4_0 KV. Prefill sags at long prompts | `--parallel` slots work, slowest |
| 5 | hipfire | Qwen4 on gfx1100 is only a draft plan PR, no working code | None |
| 6 | vLLM ROCm | Not viable on gfx1100 (the Qwen4 ROCm image is gfx950-only) | n/a |

## A. Single stream: Sikianri DFlash2

Repo: [Sikianri/qwen4-35b-a3b-rdna3](https://github.com/Sikianri/qwen4-35b-a3b-rdna3).
Follow its `REPRODUCE.md` and `engine-template.json` exactly (pinned Strata rev, weights, flags).

- 262,144 ctx, `"parallel": 1`, `--kv q4_0`, DFlash2 draft (`--draft dflash2`, `--draft-model`, `--draft-cap`, ~540 MB draft pack).
- 163-210 t/s decode. Patch touches 3 HIP kernel files only: `dflash2.cu`, `fused_gr.cu`, `rdna_gr.cu`.

## B. Swarm: convert A to the #8656 recipe

Source: [Strata issue #8656](https://github.com/Niko1221/Strata/issues/8656) (5 slots x 256K on one 7900 XTX, all 10,240 experts VRAM-resident).

Config diff from A:

| Change | Why |
|---|---|
| `"parallel": 1` -> `--batch N` (start at 4, try 5) | Strata serves N slots on one GPU |
| `--kv q4_0` -> `--kv int8 --kv-resident 8192` | KV streaming is what fits 5x262K in 24 GB |
| Remove `--draft dflash2`, `--draft-model`, `--draft-cap` | DFlash2 does not run in slots; frees ~540 MB |
| Keep `--spec` | Lookup drafting still works; the native package path needs it to start |
| `STRATA_Q8_PACKED=0 STRATA_Q6_PACKED=0 STRATA_HC_Q8=0` | Keeps all experts VRAM-resident |
| `STRATA_BATCH_QSA_STREAM_OPT=1` | Biggest single gain: 4 sessions 155 -> 206 t/s total |
| `--vram-reserve-mib 3200` -> `256` | Headroom for slots |
| `--prefill 512` -> `4096` | |
| `reasoning_budget_tokens 4096`, `fit_max_tokens`, 16 GiB conversation cache | From #8656 |
| Optional: `STRATA_PIPED_CONCURRENT=1` | One long prompt stalling writers: 9-33 -> 29-47 t/s |
| Optional fork patches R1 (`STRATA_FORK_ROUTER_ROWS=1`) + G1 (`STRATA_FORK_GDN_CONV_GROUPS=1`) | ~227-229 t/s total at 4 sessions. Unverified on Sikianri's pinned rev |

### The DFlash2 caveat

Upstream [QWEN4_35B.md](https://github.com/Niko1221/Strata/blob/beca9950f5594aa03be0f2b2cffaeb5da4fe2eeb/docs/QWEN4_35B.md):
"DFlash2 stays a single-request option until the slot path supports it." Slot paths strip a custom
`--draft-model`. #8656 measured the MTP equivalent: `--batch-mtp` made 4 sessions slower
(105-108 t/s total vs 146 without, ~55-57% acceptance). No measured config anywhere gets drafted
decode across parallel Qwen4 slots on gfx1100. See also
[BATCHING.md](https://github.com/Niko1221/Strata/blob/beca9950f5594aa03be0f2b2cffaeb5da4fe2eeb/docs/BATCHING.md).

### Budget, 24 GB 7900 XTX

- 5 slots x 262,144 ctx fit with 568 MiB VRAM free.
- RAM: ~27 GiB per engine (expert arena + PLE table) + ~13 GiB pinned KV for 5 slots at 262K = ~40 GiB.
- 3-4 slots is the safer start on 32 GB RAM. Several engines at ~27 GiB each: 128 GB covers about 4.

### Expected speeds (no draft)

| Load | Speed |
|---|---|
| Single request | ~90 t/s |
| 4 sessions writing | ~55-60 t/s each |
| 5 sessions at 60-150K ctx | ~10.5 t/s each |
| Prefill at 8K / 32K | 2,016 / 2,324 t/s |
| Two XTXs, one engine each | median 79 t/s, turn time 8.8 s vs 15-16 s on one engine |

## C. Test procedure for both rented rigs (single 7900 XTX each)

Rigs: Threadripper 1920X 128 GB (quad-channel DDR4) and Ryzen 7600 128 GB (DDR5-5200, 2x64).
Expected: ~60 GB/s real memory bandwidth on both, and experts stay VRAM-resident in the swarm config,
so the rigs mainly differ on CPU speed and PCIe (X399 Gen3 vs AM5 Gen4/5, slot width).
The estimates come from general knowledge, not measurement. This test is what settles them.

Run the same steps on each rig and fill the table.

1. Record the platform: `lscpu`, `sudo dmidecode -t memory | grep -E 'Speed|Size'`, `rocm-smi --showbus`,
   `sudo lspci -vv -s <gpu bus> | grep LnkSta` (PCIe gen and width).
2. Memory bandwidth baseline: `sysbench memory --memory-block-size=1M --memory-total-size=64G --threads=<cores> run`.
3. Install Strata at the exact rev pinned in the Sikianri repo, with ROCm for gfx1100.
   Do the install, weights and engine config from its `REPRODUCE.md` and `engine-template.json`.
4. Run config A (single stream, DFlash2). Measure decode t/s at a short prompt and at ~8K, ~32K and ~128K filled.
   Expect 163-210. Record prefill t/s at 8K and 32K (expect ~2,000-2,300).
5. Stop it. Apply config B with `--batch 4`, then `--batch 5`.
   - Measure per-session decode with N concurrent writers (N = 1, 2, 4, 5). Expect ~55-60 each at N=4.
   - Run once without `STRATA_BATCH_QSA_STREAM_OPT=1` and once with it (expect 155 -> 206 total at 4).
   - Run one long-prompt session alongside writers, with and without `STRATA_PIPED_CONCURRENT=1`.
   - Prefill at 8K and 32K with slots idle.
6. RAM headroom: `free -g` and `ps -o rss,vsz -C strata` (use the real process name) idle and under load.
   Expected ~27 GiB + ~13 GiB pinned KV at 5 slots. Watch for swap.
7. VRAM: `rocm-smi --showmeminfo vram` under full load. Expect ~568 MiB free at 5 x 262K.
8. Optional: llama.cpp ROCm/Vulkan `--parallel 4` as a baseline on the same rig.

| Metric | 1920X | 7600 |
|---|---:|---:|
| PCIe link (gen x width) | | |
| sysbench GB/s | | |
| A: decode short / 8K / 32K / 128K | | |
| A: prefill 8K / 32K | | |
| B: per-session decode N=1 / 2 / 4 / 5 | | |
| B: 4-session total, QSA opt off / on | | |
| B: prefill 8K / 32K | | |
| Peak RAM used / swap | | |
| Free VRAM at 5 slots | | |

Also report whether model load time differs (PCIe and RAM speed show up there first).

## Sources

- https://github.com/Niko1221/Strata/issues/8656
- https://github.com/Sikianri/qwen4-35b-a3b-rdna3 (REPRODUCE.md, engine-template.json)
- https://github.com/Niko1221/Strata/blob/beca9950f5594aa03be0f2b2cffaeb5da4fe2eeb/docs/QWEN4_35B.md
- https://github.com/Niko1221/Strata/blob/beca9950f5594aa03be0f2b2cffaeb5da4fe2eeb/docs/BATCHING.md
