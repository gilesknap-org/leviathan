# Station Nine

A first-person shooter for one or two players, with puzzles to solve and an island to explore.

Forty-one people work at Station Nine. The last supply boat went there five months ago. Now there’s a voice on the radio asking for help.

You’re Marlow, a salvage engineer aboard the cutter *Nellie*. Your crew is Tully, a dented and very literal robot. You reckon it’s half an hour’s work. Tully has heard that before.

[![The opening scene: Marlow and Tully approach the island in the rain](deep/docs/art/opening.webp)](deep/docs/art/opening.mp4?raw=true)

*Part of the opening scene, drawn by the game itself. Click the picture to download a longer cut with sound (8 MB).*

- **Play alone or together.** Every chapter works for one player, or for two on separate computers on the same home network. When you play together, some puzzles need both of you.
- **Tense fights, quiet puzzles.** Enemies hunt you, and some try to get round behind you. A yellow lamp marks a quiet room, where nothing hurries you.
- **Retrace your steps.** Most routes work both ways. You’ll find each place as you left it.
- **Three difficulties.** Choose Story, Standard or Nightmare. You can switch during play. With two players, only the host can switch.
- **Controller or mouse and keyboard**, on Windows and Linux.

Expect dark places, sudden noises and some gore.

## Play

There’s no public download. If you’ve been given a copy, unzip it and open its folder. On Windows, start **Station Nine**. On Linux, start `play.sh`. For two players, both computers need the same version. It’s shown in the bottom right corner of the title screen.

- [Player guide](deep/docs/PLAYER_GUIDE.md): controls, playing together, saving, and what to do if it runs slowly
- [What’s new](deep/docs/WHATS_NEW.md) in Build 12

## Work on it

> [!WARNING]
> **Spoilers.** Everything under `deep/` apart from the two pages above may give the story away, starting with the design document. So may the pages about the first game, further down. Play it first.

The game is made with [Godot](https://godotengine.org) 4.7.2 and typed GDScript. The project is in `deep/game`. Python and Blender scripts in `deep/tools` build the levels and models.

Start Godot through `deep/tools/run.sh`, which keeps heavy jobs from crowding each other out. It looks for Godot at `~/.local/bin/godot`, or wherever `GODOT` points.

```sh
LIMIT=3000 deep/tools/run.sh import               # once, and after assets change
deep/tools/run.sh check                           # compile every script
deep/tools/run.sh test shipped story              # some of the headless checks, by name
LIMIT=10800 deep/tools/run.sh test                # all of them, an hour or more
deep/tools/release.sh origin/main "Build 13"      # Linux and Windows builds, in deep/build
```

Making a build also needs the export templates for the same Godot version.

| Read this | For |
| --- | --- |
| [STATUS.md](deep/docs/STATUS.md) | Where things stand, and known faults |
| [DESIGN.md](deep/docs/DESIGN.md) | The whole story, the rules and the layout of the project |
| [LEVEL_API.md](deep/docs/LEVEL_API.md), [WORLD.md](deep/docs/WORLD.md), [KIT.md](deep/docs/KIT.md) | Building levels |
| [COOP.md](deep/docs/COOP.md), [COOP_API.md](deep/docs/COOP_API.md) | How two players work |
| [PUZZLES.md](deep/docs/PUZZLES.md), [AUDIO.md](deep/docs/AUDIO.md), [LOOK.md](deep/docs/LOOK.md) | Puzzles, sound and the look |

Changes go to `main` by pull request.

## The first game

This repository began as a different game: a co-op adventure for a human and a robot. It is still here in `game/`, with its [quick start](QUICKSTART.md), [solo demo](SOLO.md), [beta notes](beta/README.md) and a [look back](RETROSPECTIVE.md) at why we started again. It isn’t being developed any more.

## Credits and licence

Station Nine is licensed under the [Apache License 2.0](LICENSE). Its voices are AI-generated. Third-party assets, fonts and tools keep their own terms: see [CREDITS.md](deep/docs/CREDITS.md) for `deep/`, and [STORY_VOICE.md](STORY_VOICE.md) for the voices in `game/`.
