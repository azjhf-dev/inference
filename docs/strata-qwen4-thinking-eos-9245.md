# Qwen4-35B-A3B thinking dies mid-turn in Strata (<|endoftext|> 248044) - issue #9245, fix recipe

Source: https://github.com/Niko1221/Strata/issues/9245 (mediaizy, Dec 10 2026, open).
Surfaced via r/LocalLLM thread https://www.reddit.com/r/LocalLLM/comments/1yhx5m5.

## The bug

After ~16K+ tokens inside thinking, Qwen4-35B-A3B emits `<|endoftext|>` (248044). Both the engine and
the server treat it as a turn end: the reply finishes with empty content, no tool call. Agents silently
stop mid-thought. Affects all quants (UD-IQ3_S, UD-IQ4_XS, GSQ-RCO IQ3_S, UD-Q6_K_XL) at every effort
level. Root cause: Qwen4's `generation_config.json` lists `eos_token_id: [248046, 248044]`, but 248044
is the document separator; the chat turn end is 248046 `<|im_end|>`. Long reasoning that drafts a file
or list writes 248044 as "document done" and it gets sampled (thinking defaults temp 1.0 / top_k 20).

Also reported against oMLX #6141, Splash #978, uzu #1369, so this is the model's quirk, not Strata's.

## Status at our pin (v0.2.29, azjhf-dev/Strata branch mixed-arena-3080-7900xtx)

CONFIRMED LIVE - not fixed upstream at v0.2.29:

- `terminal/serve/qwen4_dialect.py:20`: `EOS_IDS = (248046, 248044)` and server.py:4768 unions both
  into `stop_ids` for the qwen4 family - the server ends the turn on 248044 whenever it sees one.
- `engine/src/program/generate.cpp:1093`: engine default `eos_ids = {248044, 248046}`.
- The engine's real override flag is `--eos-ids` (generate.cpp:4435), but the control allow-list has
  the reporter's typo at our pin too: `terminal/strata_control/qwen4_family.py:734` allows `--eos`,
  not `--eos-ids` - so a run config carrying `--eos-ids` may be rejected/stripped before reaching the
  engine.
- No `qwen4_strict_thinking` (or equivalent) config key exists.

## Impact on our builds

- M1 MI50 runbook (Strata + TheRock, Qwen4-35B-A3B GSQ-RCO): DIRECTLY AFFECTED. Long agentic thinking
  turns will die mid-thought. The runbook must carry the mitigation.
- Custom build (3080 prefill -> dual-MI50 decode swarm): affected if it serves Qwen4-35B.
- Stage-1 mixed-arena launcher (3080 + 7900 XTX): reference model is Qwen3.8-Flash-Next, a different
  family; this eos pair is Qwen4-specific, so not affected as configured. Recheck if a Qwen4 pack is
  ever loaded on the lanes.

## The fix (reporter's recipe, both parts required)

1. Engine side, config-only in principle: run config `args` gets `"--eos-ids", "248046"` so the engine
   never stops on 248044. (At v0.2.29 this also needs the one-line allow-list fix above to survive.)
2. Server side, needs a small fork patch: ignore stop tokens while the parser is inside thinking for
   the qwen4 family (reporter's `qwen4_strict_thinking: true` run-config key; skip stop-ids while
   parser state is reasoning/rcall). This covers 248044 tokens the server sees in the stream.

No model files change. The reporter's `reasoning_budget_tokens <= 16K` workaround is NOT acceptable -
it caps thinking and visibly weakens long agentic runs.

## Status: APPLIED in the fork (Dec 11)

Fixed in azjhf-dev/Strata on branch mixed-arena-3080-7900xtx (commit 23a08eb1a), fork-only per the
standing rule (nothing upstream without Ash's approval; the upstream ask in #9245 - per-model eos
override / a --strict-thinking option - is the maintainer's call):

1. New run-config key `qwen4_strict_thinking: true`: while the parser is inside Qwen4 thinking, stop
   tokens do not end the turn; 248044 also leaves `stop_ids` and the engine pipe reader's eos set.
2. Allow-list accepts `--eos-ids` beside `--eos` (the engine flag is `--eos-ids`).
3. Run configs for Qwen4-35B packs should carry `"--eos-ids", "248046"` in `args` so the engine never
   stops on 248044 itself (both parts are needed - reporter's A/B: server-side alone fixed the
   `finish=stop` empty turns but not the `length`-at-~25K ones).

Verified here: py_compile clean, new setting unit test, qwen4 render tests (11) and the
stop/reasoning/thinking test classes (45) all green. Guard behavior itself is untested until it runs
on a box - box test: the reporter's long diorama prompt (in #9245's comments) at high effort; before
the fix the turn dies mid-thinking with empty content, after it the thinking runs to its own end and
the answer follows. Do NOT lower `reasoning_budget_tokens` as a workaround - it caps thinking and
visibly weakens long agentic runs.
