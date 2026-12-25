# Quiet puzzles

Each folder is one puzzle: `<id>/<id>.tscn`, its script the root, which extends `QuietPuzzle` (`core/quiet_puzzle.gd`). Everything is built in code when the scene opens.

**For builders.** Origin at the middle of the door on the floor, -Z leads in. The flag `puzzle_<id>` and the signal `solved` say it is done; `solve()` does it for scripted walks.
- `ring`: the morning sun must stand behind whoever comes in, about 40 degrees up. The shadow is drawn, so it is there whatever the light does.
- `lens`: sunrise comes in from the left as one enters; it brings its own dawn.
- `charts`: no walls. Give it 3.2 x 2.8 m of floor; the origin is where one walks up, 1.3 m in front of the board. It leaves the music alone. The origin is on the floor, not on a table: it brings its own desk.
- `ring`: turn it so that the morning sun is behind whoever comes in. On Topside, where the sun rises at +x, that is yaw 90.

**A new puzzle** overrides `_build`, `_is_right`, `next_move` (one good move from any state: Tully, the tests and the proof that nothing can jam all use it) and, if it needs them, `_refresh`,
`_celebrate`, `_more` / `_more_back`, `_until_still`, `_hint_branch`. Words go in `text.json`.

**Pieces** (`core/*_piece.gd`): `TurnPiece`, `SlidePiece`, `RingPiece`, `KeyPiece`, `CarryPiece`. Look and press for one step, or hold and pull. State is one whole number each, `value`.

**Two players.** `save_key`, `save_state`, `load_state` on every puzzle; `changed` fires when there is something new to send. A state that arrives later than half a second after opening is
played as a movement, except the wagons, trains and boat, which are simply put there.

**Phrases.** `phrases.json` is their only definition. For the finale:

```gdscript
var voice := PhraseVoice.new()          # voice.voice = &"her", &"garden", &"brass", &"wall" or &"stone"
voice.play_on_beat(&"hello")            # in its own place after the thump
voice.listen([&"hello", &"please"])     # then voice.hear(note) for each note the player makes
voice.heard.connect(func(word): voice.answer(word))
voice.chorus()                          # all five woven together over five thumps
Phrases.known()                         # what the player has learned
```

**Tests.** `run.sh headless --fixed-fps 60 --script res://puzzles/test/run.gd -- <ids> <checks>` with checks `solve` (mouse and keys), `pad`, `tully`, `save`, `fuzz`; and
`run.sh render --script res://puzzles/test/run.gd -- <ids> shots out=<folder>` for pictures.

Sounds and pictures are made by `deep/tools/puzzles/sounds.py` and `pictures.py`; the searches that prove `boiler`, `switchyard` and `locks` are beside them.
