#!/usr/bin/env bash
# From deep/. Use a fresh, isolated data directory and imported project.
set -eu
: "${CREATURE_CACHE:=$HOME/.cache/lev-scratch/new_skin/B}"
export CREATURE_CACHE XDG_DATA_HOME=$CREATURE_CACHE/data
t=tools/creatures/tide
case ${1:-all} in
    trace)
        mkdir -p "$CREATURE_CACHE/original" "$CREATURE_CACHE/current"
        sed 's@res://tests/balance.gd@res://tests/creature_reference.gd@' "$t/donor_fight.gd" > "$CREATURE_CACHE/donor_reference.gd"
        tools/run.sh headless --script "$CREATURE_CACHE/donor_reference.gd" -- "$CREATURE_CACHE/original"
        tools/run.sh headless --script res://tests/creature_reference.gd -- "$CREATURE_CACHE/current"
        for f in hits.txt creature_rigs.json; do
            cmp "$CREATURE_CACHE/original/$f" "$CREATURE_CACHE/current/$f"
            echo "$f matched"
        done
        ;;
    control)
        tools/run.sh headless --fixed-fps 60 --script "$PWD/$t/donor_fight.gd" -- gun_seed=1000 runs=3 'mix=host*2;skitter*3;skitter*3,host*2' out="$CREATURE_CACHE/${2:-paired}_balance.json"
        ;;
    balance)
        LIMIT=600 tools/run.sh balance gun_seed=1000 runs=3 'mix=host*2;skitter*3;skitter*3,host*2' out="$CREATURE_CACHE/${2:-new}_balance.json"
        ;;
    all)
        tools/run.sh check
        tools/run.sh headless --script "$PWD/$t/reference.gd" -- "$CREATURE_CACHE/reference.json" donor
        tools/run.sh headless --script "$PWD/$t/reference.gd" -- "$CREATURE_CACHE/reference.json" check
        tools/run.sh test smoke creature_skins miner_skins creature_looks creature_rigs creature_weight creature_wounds ground_pose lost_enemy lost_target skitter_wall tells backs ambush spit tokens_released hunting quiet_hunted rules coop encounter_reload shut_doors allies far_side pad sleepers whom encounter_doors dead_checkpoint
        tools/run.sh headless --fixed-fps 60 --script res://levels/heights/test/strays.gd -- skitter host
        tools/run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_bodies.gd rooms=all delay=40 loss=2
        "$t/check.sh" trace
        "$t/check.sh" control paired
        "$t/check.sh" balance new
        cmp "$CREATURE_CACHE/paired_balance.json" "$CREATURE_CACHE/new_balance.json"
        ;;
    *) exit 2 ;;
esac
