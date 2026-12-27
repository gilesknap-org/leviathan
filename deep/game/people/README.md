# People, keepsakes and the Kettle's games

Reusable by any level. Everything here is a global class, so `layout.py` can place it with `L.node("<Class>", ...)`.

## Survivors

`people/<who>.tscn` (olwen, kit, lamb, dobbs, anselm, tully), or `L.node("Survivor", (x, y, z), yaw, name="Dobbs", who="dobbs")`. Origin at the feet,
facing -Z. They do their work, glance at the player, and talk only when the player presses the button.

| Field | Meaning |
| --- | --- |
| `who` | id in PEOPLE.md; also the model `res://models/people/<who>.glb` (stand-ins built in code until it exists) |
| `stage` | part of `chatter.<who>` to use. Empty: the level's `chatter_stage`, else the story's (`People.stage()`). For the beach: `camp`; at a rescue: `found` |
| `section` | when the words are not under their own name (Tully uses `jukebox`) |
| `pastime` | `idle`, `work` or `listen` |
| `turn` | how far they turn on the spot to face the player, in degrees |

Signals `talked(conversation)` and `talked_out`. Also `wave()`, `nod()`, `startle(at)`, `calm()`. What has been heard is a flag, so it is saved.

**A model needs** clips `idle talk_a talk_b listen wave startled work walk` (missing ones fall back), and for the mouth a blend shape or bone whose name contains
`mouth`, `jaw` or `open`. A head bone called `head` turns to look.

**Rescuing someone:** `People.save_person(&"dobbs")` sets `saved_dobbs`. The Kettle does the rest.

## Keepsakes

`L.node("KeepsakePickup", (x, y, z), yaw, name="Darts", thing="darts")` is a pickup that sets `keep_<thing>`. Things: `record darts sourdough wool dominoes stamp kite photo`.
`KeepsakeShown` is the same model with nothing to press.

`When.apply(level)` shows and hides whatever is in a group named after a condition: `keep_record`, `saved_dobbs`, `stage>=2`, `stage=1`, or any of them with `!` in front.

## Scores

`Scores.post(&"gallery", 420)` from any level writes to the blackboard and returns true for a personal best. Games: `darts dominoes gallery golf strength`
(in golf, less is better). A flag `score_<game>`, as the Heights sets, counts too. `Scoreboard` is the board.

## Meals, games and quiet

- `Meals` runs under `Game`: it gives a meal's effect in the next level entered and takes it away in the one after. `Meal` is a bowl on a counter. Of two, each has their own (`Meals.whose`).
- `TableGame` is the base of anything that takes over the view (`Darts`, `DominoTable`): override `_seat`, `_opened`, `_tick`, `_closed`.
- `MeasureDoor` is Mr Lamb's height register at a door frame; origin at its foot, the room at -Z. Give it `corner` and `stand`, the way he walks to it. Words: `chatter.measure.<stage>`, `camp` included, and `chatter.measure.moss`.
- `Survivor.stroll(places, settle)` walks someone there, in the level's space.
- `Holster.attach(player)` lowers the weapons until it is freed.
- `FoodHoist` in another level goes up to the Kettle; with `returns = true` it goes back. See `docs/levels/kettle.md`.
- `PaperNote` is any written thing: `card tent slate sign painted tape stamp lit pencil`. `Pendant` is a lamp with a shade, on a power circuit like any `LightFixture`.

Records and small sounds are synthesised by `deep/tools/kettle/records.py`.
