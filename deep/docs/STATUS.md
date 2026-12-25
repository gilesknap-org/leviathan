# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-24 23:55.

## If work stopped, resume here
1. `git fetch`. Merge what is newer on the branches below, then `deep/tools/art_sync.sh` (creatures, gear, kit, audio, set pieces) and `deep/tools/run.sh import`; commit the generated `.import` files.
2. `deep/tools/run.sh check` and `test`. The last full pass was `518fb9c`; `35bb540` failed only on a renamed clip, put right in `31d935c`.
3. Carry on with the first unfinished line below. `staging` is `revamp` plus branches being tried; it moves to `revamp` once it checks.

## Done
- World pipeline, kit and props, script, voices (Marlow has a new actor since 23:45), sound and music (nobody has listened to most of it).
- Core gameplay, weapons, enemies, bosses. All creatures, the weapons, Nellie, the Eye, Biscuit, Olwen and Dobbs have finished models.
- Astra's review of the script, `chatter`, the height register, menus and HUD, and the written text of levels 1 to 4 and Topside.
- The Eye's cutscene. The rest are being staged by the core builder.

## In progress
- Levels 1 to 4 and Topside: edited in the main checkout. Level 1's fights are being eased. Level 4 needed help from the script in 9 places on its calm walk. Topside has not been walked end to end.
- On `staging`: `level/heights`, `level/garden`, `level/l5`, `art/people`, `puzzles/quiet`.
- To merge: `level/kettle` (brings the story order, side visits and the hub), then `coop/net` and `coop/puzzles` (they conflict in core), `qa/balance`.
- Reviews by reading go to `_claude/reviews` on Giles's PC; copy reviews to `docs/copy`. Builds, launcher and player guide are on `release/builds`.
- Boss balance, average / competent player: Brood 54% / 83%, Foreman 75% / 75%. Targets 40-60 / 70-90.
- Mr Lamb's height register: HEIGHTS_REGISTER.md; being built into the Kettle, Heights and Topside.
- Faces stay in Godot. Unreal is used only to study how a face moves. This repository is public: no Unreal or MetaHuman file goes in until Epic's full licence has been read and allows it.

## Before calling the game complete (Giles, 2026-12-24)
- **People must look good.** Dr Vance as drawn by the game is the one Giles prefers; her hair and Olwen's mouth are being touched up.
- **Astra reviews all copy, spoken and written.** Not finished until done: script.json (first script and `chatter` done), and still to do: recordings and logs, signs, posters, notices, menus, HUD, prompts,
  objectives, zone titles, puzzle hints, credits, end screens, player guide, store of draft texts listed in every docs/levels/*.md, PUZZLES_TEXT.md and COOP_PUZZLES.md. Text painted into textures counts. Any line changed later goes back to Astra.

## To do
- Place the quiet and two-player puzzles in the levels; wire in the survivors; remaining cutscenes; Astra's review of the Kettle, Heights, Garden, Engine, puzzles, two-player text, player guide and credits.
- Full walks of every level, tuning, performance on High at 1440p in fights, Linux and Windows builds. Never yet tried: Windows, a real controller, rumble, two PCs.
