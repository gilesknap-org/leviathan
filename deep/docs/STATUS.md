# Status

Branch `revamp` on the `gilesknap-org` fork. The director keeps this file current. Last update 2026-12-28 12:49.

## If work stopped, resume here
1. Work happens on `staging` first (the director's worktree, `.claude/worktrees/director`). Merge what is newer on `revamp` and the branches below into it, `deep/tools/run.sh import`, commit the generated `.import` files, push.
2. `deep/tools/run.sh check` and `test`, and `test campaign` (every chapter in order, every save, to the credits). NUC1 has `~/.cache/lev_test_p.sh`, which does all of it for `staging` in parallel, and `~/.cache/lev_walks.sh`, which walks every level with key presses only.
3. When that passes, push the commit to `revamp`.
4. A build: `deep/tools/release.sh <ref>`, from a commit that passed. The release builder's branch is `release/builds`.

**`af0d4498` is the eighth build**: every level in the modern look, one player. All tests and all walks passed on it. `64c0227d` is the seventh, kept to go back to.

**`578874c7` is installed (26 December, 04:12)**: the eighth build with the Workings' lower hall mended, where a player could be held for good behind the great rib. Only that level differs; its own tests, the Foreman's fight and the held check passed again, in the exported game too. `af0d4498` is the one to go back to.

**`526f3d48` is the ninth build, installed 26 December, 12:44**: Station Nine for two players, smoother big fights (lamps draw their shadows again only when something moves), no standstill at a level's start, the Fever's valves, the friendly Wardens step aside. All tests passed but `story` (five lines without a voice), all walks passed on it or the commit before. 4K High: 648 views, dearest 14.6 ms. `578874c7` was the one to go back to.

**`fa496dce` is the tenth build, installed 26 December, 15:59**: Tully's five lines for two players have a voice, surfaces in one plane no longer flicker, weak lamps brown out slowly, words on the picture have a dark edge, the map's arrow turns, later levels save what has been won. All suites and the campaign passed on it, and the walks but the Workings' (still running when it was built). In the exported game: 133,693 stored values kept, every level opens from both packs, the ninth build's saves go on, two programs on two PCs joined by address and went from the jetty to Reception. 4K High in Station Nine: 88 views, dearest 12.9 ms. `526f3d48` was the one to go back to.

**`7655e12d` is the eleventh build, installed 27 December, 00:30**: the lift's lever is inside the cage and waits for both players, the listening posts take any pace, a new scene at the main switch, hints reach both screens, both players are armed when one finds a weapon, a rivet gun at the Heights' gallery for whoever comes without one, fewer flickering surfaces everywhere. The merge desk's whole test passed on it. In the exported game: 133,763 stored values kept, every level opens from both packs, two programs on two PCs from the jetty to the rivet gun, saves of the tenth build go on. 4K High: Station Nine 88 views, dearest 13.0 ms; Halden Heights 52 views, dearest 12.6 ms; the switch scene's heaviest second 14.9 ms. `fa496dce` was the one to go back to.

**`3decc88e6` is the eleventh build, second version (11b), installed 27 December, 02:41**: the arcade fight in Halden Heights always ends, the lift scene and the hatch scene are redone, the measuring door in the Kettle is redone, Kit has five lines when the charts are solved. In the exported game: 133,785 stored values kept, every level opens from both packs, seven arcade fights and the test of standing on the counter, a cabinet and the roof end as they should, the lift and the Kettle for one and for two, two programs on two PCs from the jetty to the rivet gun, saves of older builds stand free in the new Kettle. 4K High: the Kettle 50 views, dearest 10.8 ms (as in the version before); the lift scene's heaviest second 10.5 ms. `7655e12d` was the one to go back to.

**`a1273462` is Build 12, installed 28 December, 12:13**: two players from the opening to the ending, the ways back through the doors, the Kettle in the middle with stairs to the Heights and the cable car for three tokens, three difficulties (the new Standard between Story and Nightmare, changeable in the pause menu), "Build 12" on the title and as the zip's folder. The merge desk's whole list was green or explained. In the exported game: a new game, the saves of 27 December, all nine chapters from Chapters, two programs on one PC from the Kettle to the Workings and into a new game, the opening at full speed with every line and sound, and two sessions of 46 and 47 changes of level, none of which broke before closing. 4K High: 688 views in all levels, dearest 14.7 ms (Cisterns, the laboratory door); the opening's wheelhouse 5.9 ms in the middle, dearest picture 13.9 ms. The Windows build has not been run by us. `3decc88e6` is the one to go back to, `7655e12d` the one before. Both PCs need Build 12 to play together.

## Next
- What Giles, and Giles and Noah together, say after playing. Is the pump hall too hard for two?
- [leviathan_#13](https://github.com/gilesknap/leviathan/issues/13).
- The Engine's fight behind the separator still has 5.7 % late pictures at Ultra, most in the first seconds before Automatic steps down. A coarser height detail of the walking maps (`detail_sample_max_error`) would make ways cheaper everywhere; it needs every level rebuilt and walked.

## Done
- World, kit, script, voices, sound and music; core play, weapons, enemies, bosses; all creatures; eight levels and the Kettle, joined in story order from the jetty to the credits.
- The opening film, finished; Giles has approved it.
- Ten quiet puzzles, placed in their levels. Set pieces: the Nellie, the island, the Eye, the heart, the bore, rib arches, the whole creature.
- People: Olwen, Dobbs, Kit, Biscuit, Dr Vance, Mr Lamb, Anselm, Marlow and Moss, with lips that follow the voices.
- Every cutscene is staged.
- Astra has reviewed the script and all written text sent so far (docs/copy). Any line changed later goes back to Astra.

## Known and left
- Closing the game may end with an abort (damaged memory) once Halden Heights has been loaded after another level or a second time: 8 of 10 closings in Build 12, 10 of 10 in 11b. It is the main thread in the final clearing up; the main heap was whole until then, and the save examined was whole. Seven other levels, loaded twice, closed cleanly. Cause open; next step: a test build with function names.
- Each visit to Halden Heights leaves an enemy model and two lamps behind, never freed: `levels/heights/haldie.gd:25` replaces the model `enemies/enemy.gd` has made, and the carousel never uses the lamp of `levels/heights/machines.gd:20`. Not shown to be the cause of the abort: with the carousel's lamp freed it came as often.
- One picture of about 60 ms at the start of the opening, in the black or just after it has faded in; also in 11b. About 30 resources and 23 MB of textures arrive in it; by the code it is `Warmup._fetch`, which reads the figures of later scenes meanwhile.
- A timing run of the Workings froze three times: the NVIDIA driver 595.112.07 never reported a frame as finished, on the hidden display. No player has met it.
- Quitting between pulling the bore and the heart's answer plays that scene again.
- Hunters may have no way down from two high places in the Workings. The fight brings them in again by an entrance after 25 seconds.
- Mortal walks have been done for Station Nine, Halden Heights, Topside, the Garden, the Fever and one way through the Cisterns, not for the Workings or the whole Engine. They were walked on what is Nightmare now; the easier Standard of 27 December 2026 is new.

## Never yet tried
Two people playing beyond Halden Heights on two PCs (up to there they have, with 11b). Most of the sound has not been heard by a person.

This repository is public: no Unreal or MetaHuman file goes in. Faces are Godot's own.

## Before calling the game complete (Giles, 2026-12-24)
- **People must look good.** Dr Vance as drawn by the game is the one Giles prefers; her hair and Olwen's mouth are being touched up.
- **Astra reviews all copy, spoken and written.** Not finished until done: script.json (first script and `chatter` done), and also (most now done, see docs/copy): recordings and logs, signs, posters, notices, menus, HUD, prompts,
  objectives, zone titles, puzzle hints, credits, end screens, player guide, store of draft texts listed in every docs/levels/*.md, PUZZLES_TEXT.md and COOP_PUZZLES.md. Text painted into textures counts. Any line changed later goes back to Astra.
