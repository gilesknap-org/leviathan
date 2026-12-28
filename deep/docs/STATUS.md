# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-26 12:50.

## If work stopped, resume here
1. Work happens on `staging` first (the director's worktree, `.claude/worktrees/director`). Merge what is newer on `revamp` and the branches below into it, `deep/tools/run.sh import`, commit the generated `.import` files, push.
2. `deep/tools/run.sh check` and `test`, and `test campaign` (every chapter in order, every save, to the credits). NUC1 has `~/.cache/lev_test_p.sh`, which does all of it for `staging` in parallel, and `~/.cache/lev_walks.sh`, which walks every level with key presses only.
3. When that passes, push the commit to `revamp`.
4. A build: `deep/tools/release.sh <ref>`, from a commit that passed. The release builder's branch is `release/builds`.

**`af0d4498` is the eighth build**: every level in the modern look, one player. All tests and all walks passed on it. `64c0227d` is the seventh, kept to go back to.

**`578874c7` is installed (26 December, 04:12)**: the eighth build with the Workings' lower hall mended, where a player could be held for good behind the great rib. Only that level differs; its own tests, the Foreman's fight and the held check passed again, in the exported game too. `af0d4498` is the one to go back to.

**`526f3d48` is the ninth build, installed 26 December, 12:44**: Station Nine for two players, smoother big fights (lamps draw their shadows again only when something moves), no standstill at a level's start, the Fever's valves, the friendly Wardens step aside. All tests passed but `story` (five lines without a voice), all walks passed on it or the commit before. 4K High: 648 views, dearest 14.6 ms. `578874c7` is the one to go back to.

## Next
- Record d1_span, d1_line, d1_tunnel_two, d1_valves_two and d1_shaft_two (branch `words/pair`; the key comes from Giles).
- What Giles, and Giles and Noah together, say after playing. Is the pump hall too hard for two?
- Then the other six main puzzles for two, and [leviathan_#13](https://github.com/gilesknap/leviathan/issues/13).
- The Engine's fight behind the separator still has 5.7 % late pictures at Ultra, most in the first seconds before Automatic steps down. A coarser height detail of the walking maps (`detail_sample_max_error`) would make ways cheaper everywhere; it needs every level rebuilt and walked.

## Done
- World, kit, script, voices, sound and music; core play, weapons, enemies, bosses; all creatures; eight levels and the Kettle, joined in story order from the jetty to the credits.
- The opening film, finished; Giles has approved it.
- Ten quiet puzzles, placed in their levels. Set pieces: the Nellie, the island, the Eye, the heart, the bore, rib arches, the whole creature.
- People: Olwen, Dobbs, Kit, Biscuit, Dr Vance, Mr Lamb, Anselm, Marlow and Moss, with lips that follow the voices.
- Every cutscene is staged.
- Astra has reviewed the script and all written text sent so far (docs/copy). Any line changed later goes back to Astra.

## Known and left
- A timing run of the Workings froze three times: the NVIDIA driver 595.112.07 never reported a frame as finished, on the hidden display. No player has met it.
- Quitting between pulling the bore and the heart's answer plays that scene again.
- Hunters may have no way down from two high places in the Workings. The fight brings them in again by an entrance after 25 seconds.
- Mortal walks have been done for Station Nine, Halden Heights, Topside, the Garden, the Fever and one way through the Cisterns, not for the Workings or the whole Engine. They were walked on what is Nightmare now; the easier Standard of 27 December 2026 is new.

## Never yet tried
Windows, two people on two PCs. Most of the sound has not been heard by a person.

This repository is public: no Unreal or MetaHuman file goes in. Faces are Godot's own.

## Before calling the game complete (Giles, 2026-12-24)
- **People must look good.** Dr Vance as drawn by the game is the one Giles prefers; her hair and Olwen's mouth are being touched up.
- **Astra reviews all copy, spoken and written.** Not finished until done: script.json (first script and `chatter` done), and also (most now done, see docs/copy): recordings and logs, signs, posters, notices, menus, HUD, prompts,
  objectives, zone titles, puzzle hints, credits, end screens, player guide, store of draft texts listed in every docs/levels/*.md, PUZZLES_TEXT.md and COOP_PUZZLES.md. Text painted into textures counts. Any line changed later goes back to Astra.
