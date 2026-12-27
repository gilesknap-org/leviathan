# Leviathan revamp: design

**Contains the whole story, spoilers included.**

A single-player first-person shooter with exploration and mystery, in Godot 4.7.2 (Forward+). About 14+ in tone:
tense, eerie, some gore. New project in `deep/game/`. The old co-op game in `game/` stays as reference and as a
source to reuse from. Structure code so co-op could be added later (no "the one player" globals inside enemies;
find targets through the `player` group), but do not build networking.

## What the player asked for

1. The old game was far too easy. This one must be able to kill you, fairly.
2. Dialogue belongs in cutscenes. In play, only occasional short lines that direct you, and silence while the
   player takes in a new zone.
3. Genuine enemies: modelled, rigged, animated monsters that hunt and attack. Weapons. First-class FPS feel.
4. Visual polish: environments that pop and are interesting to be in.
5. Exploration: branching levels, things to discover, mildly hidden secrets.
6. Mystery: the player should only gradually discover that they are inside a living creature and that they are
   there to help it.

## Pillars

- **Dread, then release.** Quiet, sound first, then a sharp fight, then a safe pocket with a view.
- **Every fight is a choice.** Mixed enemy types, several positions, light and noise as tools, more than one way in.
- **Look closer.** The environment tells the truth before anyone says it. Curiosity pays: upgrades, ammo, clues.

## Story

Until the reveal the game never says "Leviathan": menu title reads **STATION NINE**. After the reveal the menu
and pause title become **LEVIATHAN**. That word never appears earlier in any text, log or subtitle.

**You** are Marlow, salvage engineer on the cutter *Nellie*, alone apart from **Tully**, a squat, dented salvage
robot: dry, loyal, literal. Marlow: weary, funny under pressure. (Use no pronouns that fix Marlow's gender.)
**Dr Iri Vance**, station biologist: warm, precise, increasingly frightened. Her recordings are the emotional spine.
**Halden Deep**, the company: cheerful signs, terrible decisions.

**What seems to be true.** A distress call from Station Nine, a Halden Deep mine on an uncharted island. The crew
of 41 found a huge ore body, "red amber", under ancient ruins. Something came out of the workings.

**What is true.** The island is a living creature, vast and old, asleep at the surface. The "ruins" are ribs. The
"brine" is blood. "Red amber" is clotted blood; the mine is a wound. The parasites came in through the wound the
mine opened. The pale things that killed the miners are her immune system. Iri worked it out, tried to stop the
drill, and died in the cisterns five months ago.
**The distress call is the creature.** Iri used to talk to her through the wall and taught her a few words. The
call in Iri's voice is the creature repeating the only human words it knows: "Please. Is anyone there? It hurts."

### How it leaks out. Every clue has an innocent explanation at the time.

| Level | What the player sees | How it is explained away |
| --- | --- | --- |
| 1 | A thump every nine seconds; dust falls, lamps sway. | "Pump Four." |
| 1 | Warm walls. | Geothermal survey notice. |
| 1 | The distress call repeats with the same words but not the same pauses. | Damaged transmitter. |
| 1 | Survey posts where the shoreline has moved three metres. | Subsidence. |
| 2 | Pump Four, found dismantled and rusted for years. The thump goes on. | Tully: "Then what is that?" Nobody answers. |
| 2 | Pale arches, evenly spaced, both sides, always curved the same way. | Halden brochure: "temple of the First People". |
| 2 | A drill face that has bled down the wall and *closed up* since last week's paint mark. | "Pressure creep." |
| 2 | Pale wardens attack miners' bodies *and* parasites. | Player may notice them fighting each other. |
| 3 | Pools rise and fall together. The air moves in, then out. | Tidal caves. |
| 3 | Iri's chart: 40 km of drift, with rests at night. | Player starts to know. |
| 3 | Iri's body. Then the call comes again, in her voice, from the wall. | No explanation left. |
| 3 end | **The Eye.** A dark lake wall opens. It looks at you. | Reveal. Title card: LEVIATHAN. |

**After the reveal** the goal turns round: help her. Halden's automatic rig is still drilling toward the heart and
the brood is feeding there. Wardens stop attacking Marlow (you carry Iri's tuning fork, which answers the pulse)
and fight at your side. Remembering how many you killed is meant to sting.

**Ending.** Kill the brood mother, shut down the rig, draw the bore out of the heart by hand. The thump stops.
Silence. Marlow and Tully give her the only thing they have: the pulse, struck on the hull with a spanner, nine
seconds apart. She takes it up. You are carried out on a rising breath, and from the *Nellie* watch the island
lift its head, look back once, and dive. On the radio, in Iri's voice, one new word: "Thank you."

## Levels

Each: 20 to 30 minutes, a hub with loops and at least two real route choices, three or more secrets, a safe room,
one set piece, one arena that can be fought several ways, one view worth stopping for.

1. **Station Nine** (`l1_station`). Night landing in rain, wrecked jetty, station interior on emergency power, upper
   shaft. Unarmed at first. Learn: rivet gun, flares, skitters, first hosts. Set piece: power comes on and wakes
   everything. Stalker glimpsed, then met. Routes: dormitories, workshop or flooded service tunnel, in any order.
2. **The Workings** (`l2_workings`). Mine hub around a vertical bore. Three spurs in any order to restart the lift.
   Breacher, grapple. Spitters, hosts, first wardens. Boss: the **Foreman**, a host in a cutting exosuit.
3. **The Cisterns** (`l3_cisterns`). Vertical, luminous, flooded, beautiful. Arc lance. Stalkers and wardens. Iri's
   laboratory. Ends at the Eye.
4. **The Fever** (`l4_fever`). Openly inside a body. Lungs, a vein ride, infected tissue. Wardens as allies.
5. **The Engine** (`l5_engine`). Heart chamber and rig. The Brood Mother. The restart. Escape and ending.

## Combat

**Player**: 100 health, no regeneration. Injectors (carry up to 3) heal 45 over a second. Walk 4.6 m/s, sprint 7.2,
crouch, jump, mantle, short dash with a cooldown. Lamp. Noise matters (sprinting and guns are loud).

| Weapon | Role |
| --- | --- |
| Spanner | Quick melee and shove; staggers small things. |
| Rivet gun | Accurate semi-auto, fast projectile feel. Head and weak-point damage. 12 per magazine. |
| Breacher | Two-shot mining shotgun. Huge close stagger, gibs small things. |
| Arc lance | Heat-limited beam that chains between wet or clustered targets. |
| Flares | Thrown light. Skitters will not enter it; stalkers investigate the noise. |
| Grapple | Swing and climb at anchor points; yank small enemies, tear plates off big ones. |

Upgrades at benches cost **amber** found by exploring (never enough on the main path alone).
Three difficulties: Story, Standard, Nightmare. Standard is for a teenager who plays shooters: dangerous, with room for mistakes and enough to fight on after a death. Nightmare is what Standard was until 27 December 2026.

| Enemy | Id | Behaviour |
| --- | --- | --- |
| Skitter | `skitter` | Dog-sized tick. Packs, flanks, leaps with a tell. Shuns light. 30 hp. |
| Host | `host` | Dead miner worn by a parasite on the back and skull. Shambles, then sprints. Shoot the parasite; a body killed otherwise may release a skitter. 90 hp. |
| Spitter | `spitter` | Bloated. Lobs acid that leaves pools, keeps range. Sac is a weak point and explodes, hurting everything near. 70 hp. |
| Stalker | `stalker` | Tall, eyeless, silent. Hunts by sound, circles, feints, lunges, retreats when hurt. 260 hp. |
| Warden | `warden` | Pale, plated, beautiful. Slow turn, terrible charge. Armoured front; glands behind. Ally later. 420 hp. |
| Foreman | `foreman` | Level 2 boss. Three phases; tear off cutter arm plates. |
| Brood Mother | `brood` | Level 5 boss. |

Rules of a good fight: every attack has a readable tell and a counter; enemies react to hits (flinch, stagger, limb
or head loss); at most two melee attackers commit at once, others circle; no spawning in view or behind the player
without a sound cue; ammo is enough if you hit weak points.

## Technical contract

```
deep/
  docs/      DESIGN.md, STATUS.md, CREDITS.md (every third-party asset, URL, licence)
  tools/     Blender and Python pipelines, run.sh (always use it to launch Godot or Blender)
  game/      Godot project
    core/      autoloads, player, weapons, level base class      (owner: core)
    enemies/   ai scripts and one scene per enemy                 (owner: core; models from creatures)
    models/    creatures/ gear/ kit/ props/ as .glb               (owners: creatures, gear, world)
    world/     shaders, materials, environments, kit scenes       (owner: world)
    audio/     sfx/ music/ voice/                                 (owner: audio)
    levels/    <level id>/                                        (owner: level author)
    ui/ cutscenes/ tests/
```

- Units are metres, +Y up, models face **-Z** in Godot (Blender +Y). Origin at the feet.
- Typed GDScript with tabs. Small files. Comments only for the non-obvious.
- Physics layers: 1 world, 2 player, 3 enemy body, 4 hitbox (Area3D), 5 interactable, 6 trigger/pickup, 7 debris.
- Autoloads: `Game` (state, flags, difficulty, save/load, level change), `Settings`, `Sfx`, `Music`, `Fx`, `Story`.

**Damage.** `class_name Hit extends RefCounted`: `damage: float, position, direction: Vector3, force: float,
kind: StringName` (`&"rivet" &"pellet" &"arc" &"melee" &"fire" &"acid" &"blast"`), `source: Node`.
Anything hurtable has `take_hit(hit: Hit) -> void`. Hitboxes are `Area3D` on layer 4 with script `Hitbox`
(`@export var multiplier := 1.0`, `@export var part: StringName`, `owner_body`), and forward to their owner.

**Enemy scene.** `res://enemies/<id>.tscn`, root `Enemy extends CharacterBody3D`. Model at
`res://models/creatures/<id>.glb` with a `Skeleton3D` and an `AnimationPlayer`. Animation names, all lower case:
`idle, walk, run, attack_a, attack_b, hit, stagger, death_a, death_b, spawn, alert` plus specials (`leap`, `spit`,
`charge`, `roar`). Loops end in themselves (first and last frame equal). Attack animations carry their contact time in
`res://models/creatures/<id>.json`: `{"attack_a": {"contact": 0.42, "length": 0.9}, "height": 1.9, "radius": 0.5,
"weak_bones": ["sac"], "head_bone": "head"}`.

**Level.** `res://levels/<id>/<id>.tscn`, root script extends `Level` with `level_id`, `title`, a `PlayerStart`
Marker3D, baked `NavigationRegion3D`, `EncounterZone` nodes (trigger, spawn markers, waves), `Zone` nodes
(named area, starts a quiet window, sets ambience and music), `Checkpoint`, `Secret`, `Pickup`, `LogEntry`.

**Audio.** `Sfx.play(&"rivet_fire", position_or_null)`; names map to `res://audio/sfx/<name>_<n>.ogg` variants,
picked at random. `Music.set_state(&"calm" | &"tense" | &"combat" | &"silence")` per level theme, crossfaded.

**Story.** `Story.direct(id)` is for the rare in-play line. It waits until 25 seconds after a new `Zone` is entered,
never plays in combat, is dropped if stale, and never exceeds one line. `Story.cutscene(id)` is for everything else.
Voice in `res://audio/voice/<id>.ogg`. Text lives in `res://core/script.json`.

**Tests.** `tools/run.sh test` runs headless checks and must pass before a commit. Every level needs a bot run that
reaches the exit through ordinary input. Check visual work by rendering and *looking at the image*.

## Working rules for everyone

- Launch Godot and Blender only through `deep/tools/run.sh`; it caps concurrency (the PC is shared and short of RAM)
  and renders on a hidden display. Never open windows on the desktop.
- Several agents share this checkout. Touch only files you own; ask through your final report for anything else.
  Commit only your own paths: `git add <paths> && git commit -m "..." -- <paths>`. Retry if the index is locked. Never
  stash, reset, checkout, rebase or push. The director pushes.
- Assets: original, or CC0 (Poly Haven, ambientCG, Kenney, Quaternius). Record each in `docs/CREDITS.md`. Use a generic
  User-Agent. Keep textures at 2K or below as JPG/WebP and the whole `deep/` tree under 1 GB, with no single
  file over 50 MB.
- Send nothing to outside services that names the user, project or their email address.
