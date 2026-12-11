# Custom swarm build: 3080 prefill, dual-MI50 decode, ~1M-token RAM KV pool (design draft)

Status: DESIGN DRAFT, nothing box-tested. This is NOT Strata and is never mirrored to Slack.
Home: this repo. Substrate dependency: the dual-MI50 Strata bring-up runbook
(azjhf-dev/Strata fork, docs/mi50-gfx906-bringup.md) - being written in the Strata workstream.

Target (Ash, 2026-12-10): 3080 10 GB prefills for the dual-MI50 decode rig on cold prompts;
when prefill is idle the 3080 runs its own decode path. Multi-agent swarm on the
Threadripper 1920X / 128 GB box, ~1M-token aggregate RAM-resident KV context.
Hardware: 2x MI50 16 GB (gfx906, 1-year loan, 32 GB HBM2 total, matches the thread-proven
config) + RTX 3080 10 GB (Ampere), 128 GB DDR4.

## Topology

```
                cold prompt
                     |
              [RTX 3080 10GB]  prefill lane (CUDA / llamAmpere candidate)
                     |  KV pages -> pinned RAM pool
                     v
   [MI50 gfx906]  [MI50 gfx906]   decode rig (Strata + TheRock ROCm, int8 KV)
        16 GB        16 GB        layer/expert split across the pair
                     |
        [Threadripper 1920X, 128 GB DDR4]
        RAM-resident paged KV pool (all agents), routing, orchestration

3080 when prefill is idle: its own decode path (small model, per docs/3080.md)
```

## KV budget: does 1M tokens fit in 128 GB?

Per-token KV size for Qwen4-35B-A3B-class models in Strata's int8 KV:

- Model dims (verify against the actual pack's config.json at bring-up; Qwen4-35B-A3B is
  Qwen3-30B-A3B-family): 48 layers, 4 KV heads (GQA), head_dim 128.
- Per token: 48 layers x 2 (K+V) x 4 heads x 128 = 49,152 elements.
- int8 KV (Strata's paged-KV default on this path): ~48 KB/token.
- 1M tokens: ~46 GiB. 2M tokens: ~92 GiB.

Budget at 1M aggregate tokens on the 128 GB box:
- KV pool (RAM-resident): ~46 GiB
- Engine + model staging + block cache + OS + orchestrator: leaves ~70 GiB headroom.
- So 1M fits comfortably; ~2M is the practical ceiling with headroom tight.

Cross-check with the one working reference (QEngine swarm, r/LocalLLaMA/comments/1yeu0pt,
2x 3090, 16 workers, 1160 tok/s aggregate): they report 2M FP8 KV tokens per 22.9 GB
pinned RAM per card, with the GPU holding only a 1.4 GB KV index + 750 MB block cache.
Their per-token figure implies a smaller model or MLA-style compression; our 48 KB/token
int8 figure is derived from model dims, so trust ours for Qwen4-35B and verify on the box.
What transfers from QEngine: the architecture (RAM pool + GPU-resident index/cache,
paged eviction), the routing (LiteLLM least-busy + warm-prefix), hot-swap specialists,
vision encoder RAM-resident. Packs do not transfer: QEngine 1.7.1 is NVIDIA-only
(github.com/bpx03/QEngine/blob/main/docs/hardware.md) and gfx906 isn't on it anyway.

## Prefill preemption model (dual-role 3080)

Priority order on the 3080:
1. Cold-prompt prefill for the MI50 rig (interrupts its own decode lane).
2. Idle-time own decode path (small model, e.g. the Qwen3.8-Flash-Next IQ3_S setup in
   docs/3080.md, or Inkling 2 Mini on llamAmpere --preset 10ink).

Preemption mechanics to design (next sessions):
- Prefill job queue fed by the router; decode lane checkpoints at token boundaries.
- Worst-case decode pause = one prefill job (~seconds at 3080 prefill rates for a
  35B-class prompt; the 900-1200 tok/s community figure for IQ3_XXS on DDR5 is the ballpark,
  our DDR4 box will be slower).
- Prefill KV output must land in the shared RAM pool in the layout the MI50 side reads -
  this is the hard part, below.

## Cross-vendor KV handoff CUDA -> HIP (research-grade)

Nothing ships this today. Two candidate paths, in order of realism:

A. Avoid the handoff: 3080 prefills a SMALL prefill model whose only job is to warm the
   prompt, and the MI50 rig re-prefills the big model itself. MI50 prefill is weak
   (~620-750 tok/s thread figure), so this only wins if cold-prompt latency doesn't matter.
   Dead simple, no new code. Likely v0.

B. True handoff via the RAM pool: 3080 runs the SAME model + SAME quant as the MI50 rig,
   writes paged int8 KV into pinned RAM, MI50 Strata ingests it. Hard constraints:
   - Identical model + quant + KV layout on both sides (int8 paged KV must be
     byte-compatible between Strata's CUDA and HIP backends - needs source audit).
   - A session-import path on the MI50 side (Strata refuses cross-backend session restore
     today; this is fork work).
   - If layouts differ, a CPU-side repack stage in the orchestrator (adds latency, still
     beats re-prefill at scale).

## Routing

- LiteLLM proxy, least-busy + warm-prefix (QEngine-proven pattern).
- Per-agent KV regions in the RAM pool; agents pin to warm regions.
- Swarm target: 4-8 concurrent agents at 128-256K each fits the 1M budget; 2M aggregate
  at tighter per-agent caps if the headroom math holds on the box.

## Critical dependency: Qwen4-35B thinking fix (Strata #9245)

ANY Qwen4-35B-A3B serving in this build must carry the fix applied in the Strata fork
(azjhf-dev/Strata commit 23a08eb1a, 2026-12-11): run config "qwen4_strict_thinking": true
PLUS args "--eos-ids", "248046". Without both, long thinking turns die mid-thought on
<|endoftext|> 248044 with an empty reply. Full note: docs/strata-qwen4-thinking-eos-9245.md.
If the custom build grows its own server later, port the same guard.

## Open questions

1. Does the MI50 pair decode Qwen4-35B-A3B GSQ-RCO at the thread's 112.5 tok/s 2-way on
   THIS box? (M1 runbook + Ash's validation.)
2. KV layout byte-compatibility between Strata CUDA and HIP int8 paged KV (source audit).
3. 3080 prefill tok/s for a 35B-class model on 10 GB + DDR4 spill (community figure is for
   Qwen3.8-Flash; 35B prefill on 10 GB may be too slow to be worth it - alternative is
   path A above).
4. Threadripper 1920X PCIe lane budget: 2x MI50 + 3080 = 3 cards; check bifurcation and
   slot power.

## Next steps

- Wait for M1 runbook (Strata fork) - it is the substrate.
- Source audit: Strata int8 paged-KV layout, CUDA vs HIP (question 2).
- llamAmpere v0.8 --preset 10ink eval for the 3080 idle decode path.
