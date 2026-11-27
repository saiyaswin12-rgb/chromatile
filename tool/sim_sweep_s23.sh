#!/usr/bin/env bash
# S23 number sweep (§0.5 cap: 6 sets + the baseline), heuristic bot,
# 2,000 games, seeds 1–2,000, each set with the color weights on and off.
# Run from the repo root in Git Bash: bash tool/sim_sweep_s23.sh
# Then: dart run tool/sim_rank.dart c0=build/sim/c0_on.json,build/sim/c0_off.json …
set -e
G=2000
HARD='tierBands=[[0,0.45,0.42,0.13],[1500,0.25,0.50,0.25],[5000,0.15,0.50,0.35]]'
HARDER='tierBands=[[0,0.35,0.45,0.20],[1500,0.20,0.45,0.35],[5000,0.10,0.45,0.45]]'

run() { # name, then --set args
  local name=$1; shift
  dart run tool/simulate.dart --games $G --label "${name}_on" "$@" > "build/sim/${name}_on.log" 2>&1
  dart run tool/simulate.dart --games $G --color off --label "${name}_off" "$@" > "build/sim/${name}_off.log" 2>&1
  echo "$name done"
}

run c0
run c1 --set "$HARD"
run c2 --set allFitScoreLimit=0
run c3 --set "$HARD" --set colorBiasProbability=0.2
run c4 --set "$HARDER"
run c5 --set "$HARDER" --set colorBiasProbability=0.2
run c6 --set "$HARDER" --set colorBiasProbability=0 --set colorBiasSmoothing=3
