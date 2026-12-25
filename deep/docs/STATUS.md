# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-25 02:50.

## If work stopped, resume here
1. Work happens on `staging` first (the director's worktree, `.claude/worktrees/director`). Merge what is newer on `revamp` and the branches below into it, `deep/tools/run.sh import`, commit the generated `.import` files, push.
2. `deep/tools/run.sh check` and `test`, and `test campaign` (every chapter in order, every save, to the credits). NUC2 has `~/.cache/lev_test_p.sh`, which does all of it for `staging` in parallel.
3. When that passes, `git merge --ff-only` it into `revamp` in the main checkout, import there, push.
4. The Christmas build: `deep/tools/release.sh <ref>`, from a commit that passed. The release builder's branch is `release/builds`.

`eebc689a` and `1d146b7b` are finished builds kept in `deep/build/`. In both, a controller cannot press accept or back in the menus.

`ba3efd3b` is the second Christmas build: solo only, made from a commit that passed every suite and the campaign on NUC1. It has the controller menus, the first ten minutes tuned, the ending with all five, the bore scene, the heart open where people walk, and every level's last fixes. The release builder checks the finished program, then switches the menu entry.

The third build adds two-player mode: `coop/induction`, brought up to `ba3efd3b`, once its solo and pair tests pass. Its Linux and Windows halves must come from one `release.sh` run, because both computers compare versions.

## Done
- World, kit, script, voices, sound and music; core play, weapons, enemies, bosses; all creatures; eight levels and the Kettle, joined in story order from the jetty to the credits.
- Ten quiet puzzles, placed in their levels. Set pieces: the Nellie, the island, the Eye, the heart, the bore, rib arches, the whole creature.
- People: Olwen, Dobbs, Kit, Biscuit, Dr Vance, with lips that follow the voices. Mr Lamb, Anselm, Marlow and Moss are done.
- Every cutscene is staged.
- Astra has reviewed the script and all written text sent so far (docs/copy). Any line changed later goes back to Astra.

## In progress
- `coop/induction` (NUC2): merging staging and `qa/coop`, then Marlow's and Moss's models as the two players.
- Level 4: a calm and a mortal walk, start to exit, on the new garden stair.

## Never yet tried
Windows, a real controller, rumble, two real PCs. Most of the sound has not been heard by a person.

This repository is public: no Unreal or MetaHuman file goes in. Faces are Godot's own.

## Before calling the game complete (Giles, 2026-12-24)
- **People must look good.** Dr Vance as drawn by the game is the one Giles prefers; her hair and Olwen's mouth are being touched up.
- **Astra reviews all copy, spoken and written.** Not finished until done: script.json (first script and `chatter` done), and also (most now done, see docs/copy): recordings and logs, signs, posters, notices, menus, HUD, prompts,
  objectives, zone titles, puzzle hints, credits, end screens, player guide, store of draft texts listed in every docs/levels/*.md, PUZZLES_TEXT.md and COOP_PUZZLES.md. Text painted into textures counts. Any line changed later goes back to Astra.
