# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-25 00:45.

## If work stopped, resume here
1. Work happens on `staging` first (the director's worktree, `.claude/worktrees/director`). Merge what is newer on `revamp` and the branches below into it, `deep/tools/run.sh import`, commit the generated `.import` files, push.
2. `deep/tools/run.sh check` and `test`, and `test campaign` (every chapter in order, every save, to the credits). NUC2 has `~/.cache/lev_test_p.sh`, which does all of it for `staging` in parallel.
3. When that passes, `git merge --ff-only` it into `revamp` in the main checkout, import there, push.

`999a3fa3` passed everything but the Kettle walk (chart puzzle in the way; fixed on `level/kettle`, being tested) and the campaign check's list: Kettle saves and objectives (same fix), RingEdge in the Engine (fixed since), TerraceEast in the Cisterns (level 3 builder).

## Done
- World, kit, script, voices, sound and music; core play, weapons, enemies, bosses; all creatures; eight levels and the Kettle, joined in story order from the jetty to the credits.
- Ten quiet puzzles, placed in their levels. Set pieces: the Nellie, the island, the Eye, the heart, the bore, rib arches.
- People: Olwen, Dobbs, Kit, Biscuit, with lips that follow the voices. Dr Vance, Mr Lamb and Anselm are built and being pushed; Moss follows.
- Cutscenes staged: landing, power, descent, pump four, foreman, lift, eye, laboratory, Topside, Biscuit, warden.
- Astra has reviewed the script and all written text sent so far (docs/copy). Any line changed later goes back to Astra.

## In progress
- `level/kettle`: second delivery, with the measuring door. `cuts/kettle`: cs_kettle and cs_heights. Then garden, heart, bore, ending (director 3, in the main checkout).
- `coop/puzzles` holds the whole two-player mode (network, tools, ten rooms), merged with staging; joins when its tests pass. `coop/induction` is the two-player course built from those rooms.
- `level/heights`: Astra's edits, height board, two fixes. `core/fixes`: QA's list.
- Levels 1 to 4 and Topside: last walks and fixes, in the main checkout.
- `release/builds`: `deep/tools/release.sh <ref>` makes the Linux and Windows builds.

## Never yet tried
Windows, a real controller, rumble, two real PCs. Most of the sound has not been heard by a person.

This repository is public: no Unreal or MetaHuman file goes in. Faces are Godot's own.

## Before calling the game complete (Giles, 2026-12-24)
- **People must look good.** Dr Vance as drawn by the game is the one Giles prefers; her hair and Olwen's mouth are being touched up.
- **Astra reviews all copy, spoken and written.** Not finished until done: script.json (first script and `chatter` done), and also (most now done, see docs/copy): recordings and logs, signs, posters, notices, menus, HUD, prompts,
  objectives, zone titles, puzzle hints, credits, end screens, player guide, store of draft texts listed in every docs/levels/*.md, PUZZLES_TEXT.md and COOP_PUZZLES.md. Text painted into textures counts. Any line changed later goes back to Astra.
