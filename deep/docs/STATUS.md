# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-25 06:45.

## If work stopped, resume here
1. Work happens on `staging` first (the director's worktree, `.claude/worktrees/director`). Merge what is newer on `revamp` and the branches below into it, `deep/tools/run.sh import`, commit the generated `.import` files, push.
2. `deep/tools/run.sh check` and `test`, and `test campaign` (every chapter in order, every save, to the credits). NUC2 has `~/.cache/lev_test_p.sh`, which does all of it for `staging` in parallel.
3. When that passes, `git merge --ff-only` it into `revamp` in the main checkout, import there, push.
4. The Christmas build: `deep/tools/release.sh <ref>`, from a commit that passed. The release builder's branch is `release/builds`.

**`19b601d8` is the sixth Christmas build, and the one installed.** The whole solo game and the two-player course. Every level was walked from start to exit with real key presses only, and what blocked it was mended. The scripts are in each level's `test/` folder; a level that changes should be walked again before a build.

`4bc3ef78` is the fifth build, kept as the fallback. It can be finished, but like every build before it, its fights have none of their waves: `@export var x: PackedStringArray = []` loses its stored value in an export. Write `= PackedStringArray()`. `release.sh` now compares every scene and resource with the source and fails on a difference.

## Done
- World, kit, script, voices, sound and music; core play, weapons, enemies, bosses; all creatures; eight levels and the Kettle, joined in story order from the jetty to the credits.
- Ten quiet puzzles, placed in their levels. Set pieces: the Nellie, the island, the Eye, the heart, the bore, rib arches, the whole creature.
- People: Olwen, Dobbs, Kit, Biscuit, Dr Vance, with lips that follow the voices. Mr Lamb, Anselm, Marlow and Moss are done.
- Every cutscene is staged.
- Astra has reviewed the script and all written text sent so far (docs/copy). Any line changed later goes back to Astra.

## Known and left
- Quitting between pulling the bore and the heart's answer plays that scene again.
- Hunters may have no way down from two high places in the Workings. The fight brings them in again by an entrance after 25 seconds.
- Mortal walks have been done for Station Nine, Halden Heights, Topside, the Garden, the Fever and one way through the Cisterns, not for the Workings or the whole Engine. Nightmare is untried.

## Never yet tried
Windows, a real controller, rumble, two people on two PCs, the course's puzzles in the finished program. Most of the sound has not been heard by a person.

This repository is public: no Unreal or MetaHuman file goes in. Faces are Godot's own.

## Before calling the game complete (Giles, 2026-12-24)
- **People must look good.** Dr Vance as drawn by the game is the one Giles prefers; her hair and Olwen's mouth are being touched up.
- **Astra reviews all copy, spoken and written.** Not finished until done: script.json (first script and `chatter` done), and also (most now done, see docs/copy): recordings and logs, signs, posters, notices, menus, HUD, prompts,
  objectives, zone titles, puzzle hints, credits, end screens, player guide, store of draft texts listed in every docs/levels/*.md, PUZZLES_TEXT.md and COOP_PUZZLES.md. Text painted into textures counts. Any line changed later goes back to Astra.
