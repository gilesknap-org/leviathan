# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-25 02:10.

## If work stopped, resume here
1. Work happens on `staging` first (the director's worktree, `.claude/worktrees/director`). Merge what is newer on `revamp` and the branches below into it, `deep/tools/run.sh import`, commit the generated `.import` files, push.
2. `deep/tools/run.sh check` and `test`, and `test campaign` (every chapter in order, every save, to the credits). NUC2 has `~/.cache/lev_test_p.sh`, which does all of it for `staging` in parallel.
3. When that passes, `git merge --ff-only` it into `revamp` in the main checkout, import there, push.
4. The Christmas build: `deep/tools/release.sh <ref>`, from a commit that passed. The release builder's branch is `release/builds`.

`eebc689a` passed every test and the campaign, and is built and installed: the "Leviathan" menu entry, and the Windows zip in `deep/build/`. That is the safe Christmas build; keep it.

`1d146b7b` (ending, creature, Mr Lamb, Topside's lamp room, level 1's supplies, sills, looks) passed every suite and the campaign. NUC1 is building it; the release builder has the go-ahead to prepare its shaders and switch the menu entry when its own check of the packs passes.

`0bed0617` adds the rib stair warden made winnable, `cs_bore`, Topside walked start to exit, Anselm, rounds that pass friends: every suite passed but `openings` (a 0.5 s limit on a loaded machine), and the campaign passed. `b672f66e` adds the ending with all five, Marlow's model and a cutscene fix: being checked. The second build is made from there plus `coop/induction` (single-player review done; one fix asked for in `haldie_model.gd`) when that passes, after 03:00.

Still to come: level 4's opening view, Moss's suit and the partner's model in two-player mode, a mortal run of level 3 with retries.

## Done
- World, kit, script, voices, sound and music; core play, weapons, enemies, bosses; all creatures; eight levels and the Kettle, joined in story order from the jetty to the credits.
- Ten quiet puzzles, placed in their levels. Set pieces: the Nellie, the island, the Eye, the heart, the bore, rib arches, the whole creature.
- People: Olwen, Dobbs, Kit, Biscuit, Dr Vance, with lips that follow the voices. Mr Lamb, Anselm and Marlow are in; Moss follows.
- Every cutscene is staged. The bore scene is staged but not called by `l5_engine.gd` yet (level 5 builder has it). The ending is filmed again once Mr Lamb and Anselm arrive.
- Astra has reviewed the script and all written text sent so far (docs/copy). Any line changed later goes back to Astra.

## In progress
- Levels 1 to 4 and Topside: last walks and fixes, in the main checkout. The warden on the rib stair in level 3 has never been beaten by the test bot; being eased. Rooms placed with `L.puzzle` had a trench at the door; the helper now lays a sill, so each level needs one rebuild.
- `coop/puzzles` holds the whole two-player mode (network, tools, ten rooms), merged with staging; joins when its tests pass. `coop/induction` is the two-player course built from those rooms.
- `art/people`: Mr Lamb, Anselm, mouths, suits. `look/all`: looks of every level. `core/feel`: the first ten minutes on pad and mouse.

## Never yet tried
Windows, a real controller, rumble, two real PCs. Most of the sound has not been heard by a person.

This repository is public: no Unreal or MetaHuman file goes in. Faces are Godot's own.

## Before calling the game complete (Giles, 2026-12-24)
- **People must look good.** Dr Vance as drawn by the game is the one Giles prefers; her hair and Olwen's mouth are being touched up.
- **Astra reviews all copy, spoken and written.** Not finished until done: script.json (first script and `chatter` done), and also (most now done, see docs/copy): recordings and logs, signs, posters, notices, menus, HUD, prompts,
  objectives, zone titles, puzzle hints, credits, end screens, player guide, store of draft texts listed in every docs/levels/*.md, PUZZLES_TEXT.md and COOP_PUZZLES.md. Text painted into textures counts. Any line changed later goes back to Astra.
