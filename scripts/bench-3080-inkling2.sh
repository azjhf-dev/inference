#!/usr/bin/env bash
# bench-3080-inkling2.sh
# Head-to-head for Inkling 2 Mini on an RTX 3080 10 GB (Linux):
#   Arm A: llamAmpere v0.8 release binary, --preset 10ink, 3.7 bpw small-card file
#   Arm B: azjhf-dev/atomic-engine @ inkling2-cuda-ampere (source build), AD-IQ2_M
#
# Usage:
#   ./bench-3080-inkling2.sh [a|b|both]     (default: a)
#   LONG=1 ./bench-3080-inkling2.sh a       (add a ~100K-token prompt, arm A only)
#
# Needs: curl, jq, python3, ~40 GB free disk, ~16 GB free RAM (arm A fast path).
# Arm B also needs: git, cmake, g++, and the CUDA toolkit (nvcc) - skipped with a
# note if nvcc is missing.
# Results: results/3080-inkling2-<timestamp>.{json,md} in the current directory.

set -uo pipefail

ARM="${1:-a}"
WORK="$(pwd)/bench-3080-work"
STAMP="$(date +%Y%m%d-%H%M%S)"
OUTDIR="$(pwd)/results"
OUTJSON="$OUTDIR/3080-inkling2-$STAMP.json"
OUTMD="$OUTDIR/3080-inkling2-$STAMP.md"
PORT_A=8083
PORT_B=8084

LLAMA_TAR_URL="https://github.com/JakeATX/llamAmpere/releases/download/v0.8/llamampere-v0.8-linux-x86_64-cuda12-server.tar"
LLAMA_SHA_URL="$LLAMA_TAR_URL.sha256"
INK_MODEL_URL="https://huggingface.co/jakeatx/Inkling-2-Mini-ATX-SmallCard-GGUF/resolve/main/Inkling-2-Mini-ATX-8GB-10GB-3.7bpw.gguf"
INK_MODEL_SIZE=12206278464
ATOMIC_REPO="https://github.com/azjhf-dev/atomic-engine"
ATOMIC_BRANCH="inkling2-cuda-ampere"
ATOMIC_MODEL_URL="https://huggingface.co/AtomicChat/Inkling-2-Mini-GGUF/resolve/309509848b3151419aa26d069eb03db57fd29a00/Inkling-2-Mini-AD-IQ2_M.gguf"
ATOMIC_MODEL_SIZE=8665091680

die()  { echo "ERROR: $*" >&2; exit 1; }
note() { echo "== $*"; }

command -v curl    >/dev/null || die "curl missing"
command -v jq      >/dev/null || die "jq missing"
command -v python3 >/dev/null || die "python3 missing"
command -v nvidia-smi >/dev/null || die "nvidia-smi missing - is this the 3080 box?"
mkdir -p "$WORK" "$OUTDIR"

# ---------- box facts ----------
note "Box facts"
GPU_NAME="$(nvidia-smi --query-gpu=name --format=csv,noheader | head -1)"
DRIVER="$(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1)"
PCIE_GEN="$(nvidia-smi --query-gpu=pcie.link.gen.current --format=csv,noheader | head -1)"
PCIE_W="$(nvidia-smi --query-gpu=pcie.link.width.current --format=csv,noheader | head -1)"
MEM_TOTAL_MIB="$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits | head -1)"
RAM_FREE_MB="$(free -m | awk '/^Mem:/{print $7}')"
DISK_ROTA="$(lsblk -d -o NAME,ROTA | awk 'NR>1{printf "%s(rota=%s) ",$1,$2}')"
echo "GPU: $GPU_NAME | driver $DRIVER | PCIe gen $PCIE_GEN x$PCIE_W | VRAM ${MEM_TOTAL_MIB} MiB"
echo "RAM available: ${RAM_FREE_MB} MB | disks: $DISK_ROTA"
[ "$PCIE_W" -lt 16 ] 2>/dev/null && note "WARNING: PCIe link is x$PCIE_W - small-card presets want x16 (expect ~25-40% lower long-context decode)"
[ "$RAM_FREE_MB" -lt 15000 ] && note "WARNING: under ~15 GB free RAM - llamAmpere page-locked experts may not engage (slower page-cache path)"

fetch() { # url dest expected_size ("" = no size check)
  if [ -f "$2" ] && { [ -z "$3" ] || [ "$(stat -c%s "$2")" = "$3" ]; }; then note "have $2"; return; fi
  note "downloading $2"
  curl -fL -C - --retry 3 -o "$2" "$1" || die "download failed: $1"
  [ -z "$3" ] || [ "$(stat -c%s "$2")" = "$3" ] || die "size mismatch on $2"
}

wait_ready() { # port
  for i in $(seq 1 360); do
    curl -sf "http://127.0.0.1:$1/health" >/dev/null 2>&1 && return 0
    sleep 5
  done
  return 1
}

bench_prompt() { # port label prompt_file n_predict -> json row on stdout
  local payload
  payload="$(jq -n --arg p "$(cat "$3")" --argjson n "$4" \
    '{prompt:$p, n_predict:$n, temperature:0, cache_prompt:false}')"
  curl -s --max-time 2400 -H 'Content-Type: application/json' \
    -d "$payload" "http://127.0.0.1:$1/completion" \
  | jq -c --arg label "$2" '{prompt: $label,
        prompt_n: .timings.prompt_n, prompt_per_second: .timings.prompt_per_second,
        predicted_n: .timings.predicted_n, predicted_per_second: .timings.predicted_per_second}'
}

run_bench() { # port label prompt_file n_predict -> always-valid json row in $BENCH_ROW
  BENCH_ROW="$(bench_prompt "$1" "$2" "$3" "$4")"
  jq -e . >/dev/null 2>&1 <<<"$BENCH_ROW" || BENCH_ROW="$(jq -nc --arg l "$2" '{prompt:$l, error:"request failed"}')"
}

# prompts: short (~120 tok), medium (~8k tok), long (~100k tok)
python3 - <<'PY' >/dev/null 2>&1 || die "prompt generation failed"
import pathlib
w = pathlib.Path("bench-3080-work"); w.mkdir(exist_ok=True)
base = ("You are reviewing a kernel patch for an MoE inference engine. "
        "Explain in detail how expert caching interacts with PCIe bandwidth, "
        "page-locked host memory, and batched prompt processing. ")
(w/"p_short.txt").write_text("Summarise what an MoE expert cache does, in one paragraph.")
(w/"p_medium.txt").write_text(base * 180 + "\nNow give the review.")
(w/"p_long.txt").write_text(base * 2200 + "\nNow give the review.")
PY

ROWS="[]"

# ---------- Arm A: llamAmpere v0.8 ----------
if [ "$ARM" = "a" ] || [ "$ARM" = "both" ]; then
  note "Arm A: llamAmpere v0.8, preset 10ink"
  fetch "$LLAMA_TAR_URL" "$WORK/llamampere-v0.8.tar" ""
  curl -fsSL -o "$WORK/llamampere-v0.8.tar.sha256" "$LLAMA_SHA_URL" || die "sha256 download failed"
  ( cd "$WORK" && sha256sum -c llamampere-v0.8.tar.sha256 ) || die "release tar checksum failed"
  [ -d "$WORK/llamampere-v0.8" ] || { mkdir -p "$WORK/llamampere-v0.8" && tar -xf "$WORK/llamampere-v0.8.tar" -C "$WORK/llamampere-v0.8"; }
  SERVER_BIN="$(find "$WORK/llamampere-v0.8" -name llama-server -type f | head -1)"
  [ -n "$SERVER_BIN" ] || die "llama-server not found in the release tar"
  fetch "$INK_MODEL_URL" "$WORK/Inkling-2-Mini-ATX-8GB-10GB-3.7bpw.gguf" "$INK_MODEL_SIZE"

  note "starting llamAmpere server on :$PORT_A (model load can take a few minutes)"
  "$SERVER_BIN" --preset 10ink -m "$WORK/Inkling-2-Mini-ATX-8GB-10GB-3.7bpw.gguf" \
    --alias inkling-2-mini --host 127.0.0.1 --port "$PORT_A" --metrics \
    > "$WORK/armA-server.log" 2>&1 &
  SVPID=$!
  if wait_ready "$PORT_A"; then
    run_bench "$PORT_A" short-120 "$WORK/p_short.txt" 128; RA1="$BENCH_ROW"
    run_bench "$PORT_A" medium-8k "$WORK/p_medium.txt" 256; RA2="$BENCH_ROW"
    RA3=""
    if [ "${LONG:-0}" = "1" ]; then
      note "LONG=1: ~100K-token prompt (this can take many minutes)"
      run_bench "$PORT_A" long-100k "$WORK/p_long.txt" 128; RA3="$BENCH_ROW"
    fi
    ROWS="$(jq --arg engine "llamAmpere v0.8 (10ink, 3.7bpw)" \
               --argjson a1 "$RA1" --argjson a2 "$RA2" \
      '. + [{engine:$engine, runs:[$a1,$a2]}]' <<<"$ROWS")"
    [ -n "$RA3" ] && ROWS="$(jq --argjson a3 "$RA3" '.[-1].runs += [$a3]' <<<"$ROWS")"
  else
    note "arm A server did not become ready - see $WORK/armA-server.log"
    ROWS="$(jq '. + [{engine:"llamAmpere v0.8 (10ink, 3.7bpw)", error:"server not ready"}]' <<<"$ROWS")"
  fi
  kill "$SVPID" 2>/dev/null; wait "$SVPID" 2>/dev/null
fi

# ---------- Arm B: atomic-engine @ inkling2-cuda-ampere ----------
if [ "$ARM" = "b" ] || [ "$ARM" = "both" ]; then
  note "Arm B: atomic-engine @ $ATOMIC_BRANCH (SSD expert streaming)"
  if ! command -v nvcc >/dev/null; then
    note "SKIP arm B: nvcc (CUDA toolkit) not found. Install the toolkit and rerun with: $0 b"
  else
    command -v git   >/dev/null || die "git missing"
    command -v cmake >/dev/null || die "cmake missing"
    if [ ! -d "$WORK/atomic-engine" ]; then
      git clone --depth 1 -b "$ATOMIC_BRANCH" "$ATOMIC_REPO" "$WORK/atomic-engine" || die "atomic-engine clone failed"
    fi
    ( cd "$WORK/atomic-engine" \
      && cmake -B build-cuda -DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=86 \
      && cmake --build build-cuda --target llama-server -j"$(nproc)" ) || die "atomic-engine build failed"
    fetch "$ATOMIC_MODEL_URL" "$WORK/Inkling-2-Mini-AD-IQ2_M.gguf" "$ATOMIC_MODEL_SIZE"

    note "starting atomic-engine server on :$PORT_B"
    "$WORK/atomic-engine/build-cuda/bin/llama-server" \
      -m "$WORK/Inkling-2-Mini-AD-IQ2_M.gguf" \
      --device CUDA0 -ngl 99 -fit off \
      --engine-ram-mib 4096 --engine-vram-mib 6144 \
      -c 4096 -b 256 -ub 8 -np 1 -t 8 -tb 8 \
      -fa on -ctk q4_0 -ctv q4_0 \
      --temp 0 --cache-ram 0 --ctx-checkpoints 0 --no-warmup --metrics \
      --alias inkling-2-mini --host 127.0.0.1 --port "$PORT_B" \
      > "$WORK/armB-server.log" 2>&1 &
    SVPID=$!
    if wait_ready "$PORT_B"; then
      run_bench "$PORT_B" short-120 "$WORK/p_short.txt" 128; RB1="$BENCH_ROW"
      run_bench "$PORT_B" medium-8k "$WORK/p_medium.txt" 128; RB2="$BENCH_ROW"
      ROWS="$(jq --arg engine "atomic-engine inkling2-cuda-ampere (AD-IQ2_M, SSD stream)" \
                 --argjson b1 "$RB1" --argjson b2 "$RB2" \
        '. + [{engine:$engine, runs:[$b1,$b2]}]' <<<"$ROWS")"
      # fork's correctness gate: 64 greedy tokens, FA on must equal FA off
      FA_ON="$(curl -s -H 'Content-Type: application/json' -d \
        "$(jq -n --arg p "$(cat "$WORK/p_short.txt")" '{prompt:$p, n_predict:64, temperature:0, cache_prompt:false}')" \
        "http://127.0.0.1:$PORT_B/completion" | jq -r '.content' | sha256sum | cut -d' ' -f1)"
      kill "$SVPID" 2>/dev/null; wait "$SVPID" 2>/dev/null
      "$WORK/atomic-engine/build-cuda/bin/llama-server" \
        -m "$WORK/Inkling-2-Mini-AD-IQ2_M.gguf" \
        --device CUDA0 -ngl 99 -fit off \
        --engine-ram-mib 4096 --engine-vram-mib 6144 \
        -c 4096 -b 256 -ub 8 -np 1 -t 8 -tb 8 \
        -fa off -ctk q4_0 -ctv f16 \
        --temp 0 --cache-ram 0 --ctx-checkpoints 0 --no-warmup \
        --alias inkling-2-mini --host 127.0.0.1 --port "$PORT_B" \
        >> "$WORK/armB-server.log" 2>&1 &
      SVPID=$!
      if wait_ready "$PORT_B"; then
        FA_OFF="$(curl -s -H 'Content-Type: application/json' -d \
          "$(jq -n --arg p "$(cat "$WORK/p_short.txt")" '{prompt:$p, n_predict:64, temperature:0, cache_prompt:false}')" \
          "http://127.0.0.1:$PORT_B/completion" | jq -r '.content' | sha256sum | cut -d' ' -f1)"
        [ "$FA_ON" = "$FA_OFF" ] \
          && note "FA on/off parity: PASS" \
          || note "FA on/off parity: FAIL - do not trust the FA-on numbers (see fork doc)"
        ROWS="$(jq --arg v "$([ "$FA_ON" = "$FA_OFF" ] && echo pass || echo FAIL)" \
          '.[-1].fa_parity = $v' <<<"$ROWS")"
      else
        note "arm B FA-off rerun did not become ready - parity check skipped"
      fi
    else
      note "arm B server did not become ready - see $WORK/armB-server.log"
      ROWS="$(jq '. + [{engine:"atomic-engine inkling2-cuda-ampere", error:"server not ready"}]' <<<"$ROWS")"
    fi
    kill "$SVPID" 2>/dev/null; wait "$SVPID" 2>/dev/null
  fi
fi

# ---------- results ----------
jq -n \
  --arg stamp "$STAMP" --arg gpu "$GPU_NAME" --arg driver "$DRIVER" \
  --arg pcie "gen$PCIE_GEN x$PCIE_W" --arg vram_mib "$MEM_TOTAL_MIB" \
  --arg ram_free_mb "$RAM_FREE_MB" --arg disks "$DISK_ROTA" \
  --argjson rows "$ROWS" \
  '{stamp:$stamp, box:{gpu:$gpu, driver:$driver, pcie:$pcie, vram_mib:$vram_mib,
    ram_free_mb:$ram_free_mb, disks:$disks}, results:$rows}' > "$OUTJSON"

{
  echo "| engine | prompt | prompt tok/s | decode tok/s |"
  echo "|---|---|---:|---:|"
  jq -r '.results[] | .engine as $e | (.runs // [])[] | "| \($e) | \(.prompt) | \(if .prompt_per_second then (.prompt_per_second*100|round/100) else "-" end) | \(if .predicted_per_second then (.predicted_per_second*100|round/100) else "-" end) |"' "$OUTJSON"
} > "$OUTMD"

note "done"
cat "$OUTMD"
echo
echo "Full results: $OUTJSON"
echo "Paste the markdown table back into azjhf-dev/inference (docs/3080-llamampere-vs-atomic-engine.md)."
