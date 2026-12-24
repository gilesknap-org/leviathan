# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-24 19:50.

## If work stopped, resume here
1. `git fetch`, then `deep/tools/art_sync.sh` and `deep/tools/run.sh import`. Artists push to `art/creatures-a`, `art/creatures-b`, `art/gear`, `art/kit`, `art/audio`, `art/setpieces`; QA to `qa/balance`; level 5 is built on nuc2 on `level/l5` (merge it, then render its views here).
2. `deep/tools/run.sh check` and `test`.
3. Carry on with the first unfinished line below.

## Done
- Level 1: scripted player at "competent" on Standard finishes in 457 s with no deaths (before the puzzle rooms; no frame times yet).
- World pipeline (docs/WORLD.md), station kit and props (docs/KIT.md), script and voices, Astra's copy review of the script.
- Core gameplay, weapons, five enemies and the bosses' behaviour (docs/LEVEL_API.md).
- Sound effects, ambience and music (docs/AUDIO.md). Checked by tools only; nobody has listened.
- Models: stalker, warden, skitter, rivet gun, spanner.

## In progress
- Levels 1 to 5 (one builder each); menus and remaining screens; host, spitter, foreman, brood; other weapons, Tully; boat, Eye, heart, creature; story props; QA and balance.

- The lighter half (docs/PEOPLE.md): `level/kettle` and `level/heights` on nuc1, `art/people` on nuc2.
- `topside` (this PC, shared checkout).
- Quiet puzzles (docs/PUZZLES.md): `puzzles/quiet` on nuc1, one scene each; level builders reserve the space.
- Two players (docs/COOP.md): `coop/net` on nuc2, `coop/puzzles` on nuc1. Builders place the puzzles in the levels afterwards.

## Before calling the game complete (Giles, 2026-12-24)
- **People must look good.** Giles judged the first humans and Dr Vance poor. Show him Olwen, then Dr Vance (`art/people`), before the other survivors are built.
- **Astra reviews all copy, spoken and written.** Not finished until done: script.json (first script and `chatter` done), and still to do: recordings and logs, signs, posters, notices, menus, HUD, prompts,
  objectives, zone titles, puzzle hints, credits, end screens, player guide, store of draft texts listed in every docs/levels/*.md, PUZZLES_TEXT.md and COOP_PUZZLES.md. Text painted into textures counts. Any line changed later goes back to Astra.

## To do
- Level `garden` (brief in docs/levels): start when a builder is free. Copy review and voices for the new lines (`chatter` and the new `cs_*` in script.json).
- Cutscene staging (`cs_*` in core/script.json); Astra's review of logs, signs, menus and prompts; full bot runs; tuning; performance on High at 1440p; Linux and Windows builds with a launcher; a short player guide.
