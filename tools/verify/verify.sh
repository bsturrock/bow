#!/usr/bin/env bash
# Drive Bowhunter for verification. Usage: tools/verify/verify.sh <doctor|import|journeys|test|drive|soak|formal|cleanup> [args]
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GODOT="${GODOT:-/c/Users/brand/Desktop/Godot_v4.7.2-stable_win64_console.exe}"
WANT_VERSION="4.7.2.stable"
JOURNEYS="$ROOT/.claude/skills/verify-bow/journeys"
RUNS="$ROOT/.verify"
PIDS="$RUNS/.pids"
mkdir -p "$RUNS"

stamp() { date +%Y%m%d-%H%M%S; }

our_pids() { [ -f "$PIDS" ] && cat "$PIDS" || true; }

# The console exe is a wrapper: the game window belongs to its child process.
our_pids_and_children() {
  local p
  for p in $(our_pids); do
    echo "$p"
    powershell.exe -NoProfile -Command "Get-CimInstance Win32_Process -Filter 'ParentProcessId=$p' | ForEach-Object ProcessId" 2>/dev/null | tr -d '\r'
  done
}

# Godot windows titled Bowhunter that this script did not start: the user's own game.
user_game_pids() {
  local ours; ours="$(our_pids_and_children)"
  tasklist //v //fo csv //nh //fi "imagename eq Godot*" 2>/dev/null | grep -i "bowhunter" | cut -d'"' -f4 | while read -r p; do
    echo "$ours" | grep -qx "$p" || echo "$p"
  done
}

run_godot() {
  local log="$1"; shift
  "$GODOT" "$@" > "$log" 2>&1 &
  local bpid=$!
  local wpid; wpid="$(cat /proc/$bpid/winpid 2>/dev/null || echo "$bpid")"
  echo "$wpid" >> "$PIDS"
  wait "$bpid"
  local code=$?
  if [ -f "$PIDS" ]; then grep -vx "$wpid" "$PIDS" > "$PIDS.tmp"; mv "$PIDS.tmp" "$PIDS"; fi
  return $code
}

doctor() {
  local bad=0
  if [ ! -x "$GODOT" ]; then echo "FAIL godot not found at $GODOT (set GODOT=...)"; return 1; fi
  local v; v="$("$GODOT" --version 2>/dev/null | tr -d '\r' | tail -1)"
  case "$v" in "$WANT_VERSION"*) echo "ok   godot $v";; *) echo "FAIL godot is $v, want $WANT_VERSION"; bad=1;; esac
  if [ -d "$ROOT/.godot/imported" ]; then echo "ok   project imported (.godot/imported)"; else echo "FAIL not imported: run tools/verify/verify.sh import"; bad=1; fi
  echo "ok   commit $(git -C "$ROOT" rev-parse --short HEAD)$( [ -n "$(git -C "$ROOT" status --porcelain -- scripts assets game.tscn project.godot)" ] && echo ' (+ uncommitted changes in scripts/assets)')"
  local ug; ug="$(user_game_pids)"
  if [ -n "$ug" ]; then echo "WARN the user's game is open (pid $ug): headless only, no windowed drives"; else echo "ok   no user game window open: windowed drives allowed"; fi
  local stale=""
  for p in $(our_pids); do tasklist //fi "pid eq $p" //nh 2>/dev/null | grep -qi godot && stale="$stale $p"; done
  if [ -n "$stale" ]; then echo "WARN stray verification instance still running:$stale (tools/verify/verify.sh cleanup)"; else echo "ok   no stray verification instances"; fi
  echo "ok   evidence goes to $RUNS"
  return $bad
}

cmd="${1:-}"; shift || true
case "$cmd" in
  doctor) doctor ;;
  import)
    out="$RUNS/import/$(stamp)"; mkdir -p "$out"
    run_godot "$out/stdout.log" --headless --path "$ROOT" --import
    echo "import log: $out/stdout.log" ;;
  journeys)
    for f in "$JOURNEYS"/*.json; do echo "$(basename "$f" .json)"; done ;;
  test)
    out="$RUNS/tests/$(stamp)"; mkdir -p "$out"
    run_godot "$out/stdout.log" --headless --fixed-fps 60 --path "$ROOT" -s res://tests/run.gd -- "$@"
    grep -E "^FAIL " "$out/stdout.log"
    tail -n 5 "$out/stdout.log" | grep -E "passed$"
    echo "evidence: $out/stdout.log"
    grep -qE "^([0-9]+)/\1 passed$" "$out/stdout.log" ;;
  drive)
    name="${1:?journey name (tools/verify/verify.sh journeys)}"; shift
    headless=0
    if [ "${1:-}" = "--headless" ]; then headless=1; shift; fi
    [ "${1:-}" = "--" ] && shift
    journey="$JOURNEYS/$name.json"
    [ -f "$journey" ] || { echo "no journey $journey"; exit 2; }
    if [ $headless = 0 ] && [ -n "$(user_game_pids)" ]; then
      echo "REFUSED: the user's Bowhunter window is open. Rerun with --headless, or wait until they close it."; exit 3
    fi
    out="$RUNS/$name/$(stamp)"; mkdir -p "$out"
    flags=(--path "$ROOT" --fixed-fps 60)
    if [ $headless = 1 ]; then flags=(--headless "${flags[@]}"); else flags=(--resolution 1280x800 "${flags[@]}"); fi
    run_godot "$out/stdout.log" "${flags[@]}" -s res://tools/verify/drive.gd -- \
      --journey "$(cygpath -w "$journey")" --out "$(cygpath -w "$out")" "$@"
    grep -E "FAIL|SCRIPT ERROR|ERROR:" "$out/stdout.log" | head -20
    if [ -f "$out/result.json" ]; then
      grep -E "^\[.*(RESULT|expectations)" "$out/journey.log"
    else
      echo "RESULT FAIL: no result.json (the run died before finishing; see stdout.log)"
    fi
    echo "evidence: $out"
    [ -f "$out/result.json" ] && grep -q '"pass": true' "$out/result.json" ;;
  soak)
    out="$RUNS/soak/$(stamp)"; mkdir -p "$out"
    run_godot "$out/stdout.log" --headless --fixed-fps 60 --path "$ROOT" -- --soak "$@"
    n="$(grep -c "SCRIPT ERROR" "$out/stdout.log")"
    tail -n 15 "$out/stdout.log"
    echo "script errors: $n"; echo "evidence: $out/stdout.log"
    [ "$n" = 0 ] ;;
  formal)
    out="$RUNS/formal/$(stamp)"; mkdir -p "$out"
    run_godot "$out/stdout.log" --headless --path "$ROOT" -s res://tools/formal/lab_quest.gd -- "$@"
    grep -E "^(wiring|PASS|FAIL|ERROR: Lab|  states by stage| +[0-9]+\.)" "$out/stdout.log"
    cp "$RUNS/formal/lab_quest.json" "$out/" 2>/dev/null
    echo "evidence: $out"
    grep -q "^PASS" "$out/stdout.log" ;;
  cleanup)
    for p in $(our_pids); do taskkill //PID "$p" //T //F >/dev/null 2>&1 && echo "killed $p"; done
    rm -f "$PIDS" "$PIDS.tmp"
    echo "evidence kept in $RUNS" ;;
  *)
    sed -n 2p "$0"; exit 2 ;;
esac
