# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-25 23:45.

## If work stopped, resume here
1. Work happens on `staging` first (the director's worktree, `.claude/worktrees/director`). Merge what is newer on `revamp` and the branches below into it, `deep/tools/run.sh import`, commit the generated `.import` files, push.
2. `deep/tools/run.sh check` and `test`, and `test campaign` (every chapter in order, every save, to the credits). NUC1 has `~/.cache/lev_test_p.sh`, which does all of it for `staging` in parallel, and `~/.cache/lev_walks.sh`, which walks every level with key presses only.
3. When that passes, push the commit to `revamp`.
4. A build: `deep/tools/release.sh <ref>`, from a commit that passed. The release builder's branch is `release/builds`.

**`af0d4498` is the eighth build**: every level in the modern look, one player. All tests and all walks passed on it. `64c0227d` is the seventh, kept to go back to.

**`578874c7` is installed (26 December, 04:12)**: the eighth build with the Workings' lower hall mended, where a player could be held for good behind the great rib. Only that level differs; its own tests, the Foreman's fight and the held check passed again, in the exported game too. `af0d4498` is the one to go back to.

## Next: the ninth build
- Merge `fix/late-start` (short standstills at a level's start, and `fix/way-round`: an enemy on a long way arrives), `tools/backs` (a test for pieces without a back), Pump 4 in the Workings (its casing has no inside).
- Station Nine for two players (`coop/station`): four places and the steam pipes where both must work together. Induction leaves the menu; its rooms are parked in [leviathan_#13](https://github.com/gilesknap/leviathan/issues/13). The other six main puzzles for two come after Giles and Noah have played Station Nine.
- Astra reviews every new word. Every level is timed at 4K, Ultra with Automatic and High.

## Done
- World, kit, script, voices, sound and music; core play, weapons, enemies, bosses; all creatures; eight levels and the Kettle, joined in story order from the jetty to the credits.
- The opening film, finished; Giles has approved it.
- Ten quiet puzzles, placed in their levels. Set pieces: the Nellie, the island, the Eye, the heart, the bore, rib arches, the whole creature.
- People: Olwen, Dobbs, Kit, Biscuit, Dr Vance, Mr Lamb, Anselm, Marlow and Moss, with lips that follow the voices.
- Every cutscene is staged.
- Astra has reviewed the script and all written text sent so far (docs/copy). Any line changed later goes back to Astra.

## Known and left
- A timing run of the Workings has frozen a few times; the cause is being looked for. No player has met it.
- In two-player sieges and in the Heights enemies are told only the host's position; the Engine's raft comes back only for the host.
- Quitting between pulling the bore and the heart's answer plays that scene again.
- Hunters may have no way down from two high places in the Workings. The fight brings them in again by an entrance after 25 seconds.
- Mortal walks have been done for Station Nine, Halden Heights, Topside, the Garden, the Fever and one way through the Cisterns, not for the Workings or the whole Engine. Nightmare is untried.

## Never yet tried
Windows, two people on two PCs. Most of the sound has not been heard by a person.

This repository is public: no Unreal or MetaHuman file goes in. Faces are Godot's own.

## Before calling the game complete (Giles, 2026-12-24)
- **People must look good.** Dr Vance as drawn by the game is the one Giles prefers; her hair and Olwen's mouth are being touched up.
- **Astra reviews all copy, spoken and written.** Not finished until done: script.json (first script and `chatter` done), and also (most now done, see docs/copy): recordings and logs, signs, posters, notices, menus, HUD, prompts,
  objectives, zone titles, puzzle hints, credits, end screens, player guide, store of draft texts listed in every docs/levels/*.md, PUZZLES_TEXT.md and COOP_PUZZLES.md. Text painted into textures counts. Any line changed later goes back to Astra.
