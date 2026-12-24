# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-24 18:50.

## If work stopped, resume here
1. `git fetch`, then `deep/tools/art_sync.sh` and `deep/tools/run.sh import`. Artists push to `art/creatures-a`, `art/creatures-b`, `art/gear`, `art/kit`, `art/audio`, `art/setpieces`; QA to `qa/balance`.
2. `deep/tools/run.sh check` and `test`.
3. Carry on with the first unfinished line below.

## Done
- World pipeline (docs/WORLD.md), station kit and props (docs/KIT.md), script and voices, Astra's copy review of the script.
- Core gameplay, weapons, five enemies and the bosses' behaviour (docs/LEVEL_API.md).
- Models: stalker, warden, skitter, rivet gun, spanner.

## In progress
- Levels 1 to 4 (one builder each); menus and remaining screens; host, spitter, foreman, brood; other weapons, Tully; boat, Eye, heart, creature; music; story props; QA and balance.

## To do
- Level 5; cutscene staging (`cs_*` in core/script.json); Astra's review of logs, signs, menus and prompts; full bot runs; tuning; performance on High at 1440p; Linux and Windows builds with a launcher; a short player guide.
