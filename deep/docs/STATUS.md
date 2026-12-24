# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-24 21:40.

## If work stopped, resume here
1. `git fetch`, then `deep/tools/art_sync.sh` and `deep/tools/run.sh import`. Artists push to `art/creatures-a`, `art/creatures-b`, `art/gear`, `art/kit`, `art/audio`, `art/setpieces`; QA to `qa/balance`; level 5 is built on nuc2 on `level/l5` (merge it, then render its views here).
2. `deep/tools/run.sh check` and `test`.
3. Carry on with the first unfinished line below.

## Done
- World pipeline (WORLD.md), station kit and props (KIT.md), script and voices, Astra's review of the script and `chatter`.
- Core gameplay, weapons, enemies and the bosses' behaviour (LEVEL_API.md). Script check and full test suite passed in a clean checkout of `74a5cdf` on nuc1.
- Models: stalker, warden, foreman, brood, skitter; rivet gun, spanner, flare, injector; Nellie and her wreck.
- Sound effects, ambience, music and the five note phrases (AUDIO.md). Files decode; nobody has listened.

## In progress (21:40)
- Level 1: dressed; full walks with several seeds running. Level 2: older build walked in sections in calm mode; new source not built. Level 3: finishing, laboratory first.
- Level 4: 28 of 36 marks reached; Relay Four not reachable by the check; never walked end to end.
- Topside (built on nuc1): pictures look good; not played end to end. `Game.LEVELS` still lacks `topside`; the Kettle branch changes that list.
- On branches, to merge when delivered: `level/l5`, `level/garden`, `art/people`, `coop/net` (nuc2); `level/kettle`, `level/heights`, `puzzles/quiet`, `coop/puzzles` (nuc1); `qa/balance` (VPS). `art_sync.sh` does not bring these.
- Two-player puzzles: rooms 5, 6 and the leap passed; 1, 3, 4, 8, hanging and pumping failed, were changed and need retesting.
- Boss balance, 12 fights each: Foreman 66% / 66%, old Brood 58% / 58% (average / competent player). Targets 40-60 / 70-90.
- Unreal trial of the human faces, outside the repository. The game stays in Godot. This repository is public: no Unreal or MetaHuman file goes in until Epic's full licence has been read and allows it.

## Before calling the game complete (Giles, 2026-12-24)
- **People must look good.** Giles judged the first humans and Dr Vance poor. He has now seen both: Dr Vance is "the best by far", hair to fix; Olwen is good, mouth sticks out too much. The other four faces wait for his choice between ours and Unreal's.
- **Astra reviews all copy, spoken and written.** Not finished until done: script.json (first script and `chatter` done), and still to do: recordings and logs, signs, posters, notices, menus, HUD, prompts,
  objectives, zone titles, puzzle hints, credits, end screens, player guide, store of draft texts listed in every docs/levels/*.md, PUZZLES_TEXT.md and COOP_PUZZLES.md. Text painted into textures counts. Any line changed later goes back to Astra.

## To do
- Place the quiet and two-player puzzles in the levels; wire in the survivors.
- Cutscene staging (`cs_*` in core/script.json); Astra's review of logs, signs, menus and prompts; full bot runs; tuning; performance on High at 1440p; Linux and Windows builds with a launcher; a short player guide.
