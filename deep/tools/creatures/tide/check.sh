#!/usr/bin/env bash
# From deep/. Use a fresh, isolated data directory and imported project.
set -eu
: "${CREATURE_CACHE:=$HOME/.cache/lev-scratch/new_skin/B}"
export XDG_DATA_HOME=$CREATURE_CACHE/data
t=tools/creatures/tide
case ${1:-all} in
    balance)
        LIMIT=600 tools/run.sh balance runs=3 'mix=host*2;skitter*3;skitter*3,host*2' out="$CREATURE_CACHE/${2:-new}_balance.json"
        ;;
    all)
        tools/run.sh check
        tools/run.sh headless --script "$PWD/$t/reference.gd" -- "$CREATURE_CACHE/reference.json" check
        tools/run.sh test smoke creature_skins lost_enemy lost_target skitter_wall tells backs ambush spit tokens_released hunting quiet_hunted rules coop encounter_reload shut_doors allies far_side pad
        tools/run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_bodies.gd rooms=all delay=40 loss=2
        "$t/check.sh" balance new
        cmp "$CREATURE_CACHE/old_balance.json" "$CREATURE_CACHE/new_balance.json"
        ;;
    *) exit 2 ;;
esac
