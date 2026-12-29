# Credits

Every third-party asset: name, source URL, licence, where used.

- Voices: AI-generated with ElevenLabs (`eleven_v4`) from the project's own script, using voices Soren, George, Sarah, Jessica and Callum. Treatment in `tools/voice/make.py`. Disclosed in the game's credits.

## World textures (`deep/game/world/textures`), all CC0 1.0

| Folder | Asset | Source |
| --- | --- | --- |
| `rock_slate` | Dark Rock 02 | https://polyhaven.com/a/dark_rock_02 |
| `rock_strata` | Rock030 | https://ambientcg.com/a/Rock030 |
| `rock_ground` | Rocks Ground 02 | https://polyhaven.com/a/rocks_ground_02 |
| `rock_rubble` | Gray Rocks | https://polyhaven.com/a/gray_rocks |
| `concrete` | Concrete042A | https://ambientcg.com/a/Concrete042A |
| `paint` | PaintedMetal004 | https://ambientcg.com/a/PaintedMetal004 |
| `metal` | Metal046A | https://ambientcg.com/a/Metal046A |
| `rust` | Rust004 | https://ambientcg.com/a/Rust004 |
| `tread` | DiamondPlate006C | https://ambientcg.com/a/DiamondPlate006C |
| `wood` | Planks012 | https://ambientcg.com/a/Planks012 |
| `fabric` | Fabric030 | https://ambientcg.com/a/Fabric030 |

`flesh`, `noise`, `decals` and `signs` are original (`deep/tools/world/textures.py`). Signs are set in Noto Sans and DejaVu Sans
(SIL OFL and Bitstream Vera licences), rendered to pictures.

The induction's posters (`deep/game/levels/induction/signs.webp`) are original, drawn by `signs.py` beside them and set in Alfa Slab One and Lobster (SIL OFL), rendered to pictures.

The scanned surfaces and models (`scan_*`, all CC0 1.0 from Poly Haven) are listed in [ASSETS.md](ASSETS.md).

## Host (`deep/game/models/creatures/host.glb`)

The miner's body, hands and skull use [Blender Studio Human Base Meshes 1.4.1](https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.1.zip), CC0 1.0. Clothing, tools, parasite, sculpting, textures and animation are made by script in `deep/tools/creatures`.

## People and Biscuit (`deep/game/models/people`)

- **Biscuit**: original. Modelled, painted and animated by script (`deep/tools/people/biscuit.py`) on the warden's own tools.
- **The opening's wheel, instruments, shelf and chart**: original. Modelled and painted by script (`deep/tools/setpieces/helm_station.py`), dial faces and chart drawn in Python (`helm_dials.py`, `helm_chart.py`) with figures set in Aileron (below), the radar by a shader; nothing downloaded.
- **The opening's sea, foam, spray and hill**: original. Four textures computed by `deep/tools/setpieces/sea_textures.py`, everything else by shaders and script in `deep/game/cutscenes/landing`; nothing downloaded.
- **Olwen, Kit, Lamb, Dobbs, Anselm, Dr Vance**, their clothes and hand props: sculpted, tailored and painted by script (`deep/tools/people`). The faces start from Blender's **Human Base Meshes**
  bundle 1.4.1 (realistic female and male body, by Dan Ulrich, CC0, https://download.blender.org/demo/asset-bundles/human-base-meshes/), kept as
  `base/face.npz`. Builds under the clothes, hands, skeleton and skin weights start from the **MakeHuman** base mesh and targets
  (CC0 1.0, https://github.com/makehumancommunity/makehuman), kept as `base/human.npz`.
- **Marlow, Moss**, their suits, helmets, bottles and stencil lettering: original, modelled and painted by script (`deep/tools/people/diver.py`) on the same MakeHuman body and skeleton. No face is modelled.

## Foreman Dunmore (`deep/game/models/creatures/foreman.glb`)

The head and neck use Dan Ulrich’s realistic male body from Blender Studio’s [Human Base Meshes 1.4.1](https://download.blender.org/demo/asset-bundles/human-base-meshes/) (CC0). The fictional face, clothing, cutting gear and textures are built by script in `deep/tools/foreman`.

## Setpieces (`deep/game/models/setpieces`)

Boat, island, Eye, heart, bore, creature, rib arches and tissue pieces are original, with no third-party meshes or textures (`deep/tools/setpieces`).

## Interface

- Lettering: Aileron by Sora Sagano, CC0 1.0, https://dotcolon.net/fonts/aileron (`deep/game/ui/fonts`).

<!-- audio: written by tools/audio/credits.py -->
## Audio

Everything in `game/audio/sfx` and `game/audio/music` is original, made by the scripts in `tools/audio`. The sound effects, and the percussion
in the music, layer synthesis with recordings from these CC0 collections:

- 10 Slime/Water Monster/Water, by StarNinjas. https://opengameart.org/content/10-slimewater-monsterwater CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 100 CC0 metal and wood SFX, by rubberduck. https://opengameart.org/content/100-cc0-metal-and-wood-sfx CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 100 CC0 SFX, by rubberduck. https://opengameart.org/content/100-cc0-sfx CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 100 CC0 SFX #2, by rubberduck. https://opengameart.org/content/100-cc0-sfx-2 CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 16 Monster Growls, by StarNinjas. https://opengameart.org/content/16-monster-growls CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 2 wooden squish splatter sequences, by independent.nu (sound library). https://opengameart.org/content/2-wooden-squish-splatter-sequences CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 25 CC0 bang / firework SFX, by rubberduck. https://opengameart.org/content/25-cc0-bang-firework-sfx CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 25 CC0 mud sfx, by rubberduck. https://opengameart.org/content/25-cc0-mud-sfx CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 30 CC0 SFX loops, by rubberduck. https://opengameart.org/content/30-cc0-sfx-loops CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 33 metal clang sounds from cast iron pans, by bart. https://opengameart.org/content/33-metal-clang-sounds-cast-iron-pans CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 40 CC0 water / splash / slime SFX, by rubberduck. https://opengameart.org/content/40-cc0-water-splash-slime-sfx CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 40 wet towel club/pound/hit/attack sounds, by qubodup. https://opengameart.org/content/40-wet-towel-clubpoundhitattack-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 5 break, crunch impacts, by independent.nu (sound library). https://opengameart.org/content/5-break-crunch-impacts CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 50 RPG sound effects, by Kenney. https://opengameart.org/content/50-rpg-sound-effects CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 68 Workshop Sounds, by bart. https://opengameart.org/content/68-workshop-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 75 CC0 breaking / falling / hit sfx, by rubberduck. https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 8 wet squish, slurp impacts, by independent.nu (sound library). https://opengameart.org/content/8-wet-squish-slurp-impacts CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 80 CC0 creature SFX, by rubberduck. https://opengameart.org/content/80-cc0-creature-sfx CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 80 CC0 creture SFX #2, by rubberduck. https://opengameart.org/content/80-cc0-creture-sfx-2 CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- 80 CC0 RPG SFX, by rubberduck. https://opengameart.org/content/80-cc0-rpg-sfx CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Beach Ocean Waves, by independent.nu (sound library). https://opengameart.org/content/beach-ocean-waves CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Big scary troll sounds, by Darsycho. https://opengameart.org/content/big-scary-troll-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- break pumpkin, by TinyWorlds. https://opengameart.org/content/break-pumpkin CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Breaking Rock, by themightyglider. https://opengameart.org/content/breaking-rock CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Buzzsaw Sound Effect, by Spring Spring. https://opengameart.org/content/buzzsaw-sound-effect CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Cave In, by StarNinjas. https://opengameart.org/content/cave-in CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- CC0 Deep Monster Roar, by trazzz123. https://opengameart.org/content/cc0-deep-monster-roar CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Chain winch sounds, by bart. https://opengameart.org/content/chain-winch-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Chunky Explosion, by Joth. https://opengameart.org/content/chunky-explosion CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Electric Buzz, by themightyglider. https://opengameart.org/content/electric-buzz CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Electricity Game Sound Pack, by faxcorp. https://opengameart.org/content/electricity-game-sound-pack CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Explosion somewhere far, by pauliuw. https://opengameart.org/content/explosion-somewhere-far CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Fantozzi's Footsteps (Grass/Sand & Stone), by independent.nu (sound library). https://opengameart.org/content/fantozzis-footsteps-grasssand-stone CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Fireplace Sound loop, by PagDev. https://opengameart.org/content/fireplace-sound-loop CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Fleshy Bone Break/Snap SFX, by Zane Little Music. https://opengameart.org/content/fleshy-bone-breaksnap-sfx CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Ghost Monster Voice Moaning & Growling, by qubodup. https://opengameart.org/content/ghost-monster-voice-moaning-growling CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Gunshot Sounds, by Tabasco. https://opengameart.org/content/gunshot-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Gunshots, by kurt. https://opengameart.org/content/gunshots CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Heartbeat (single sound), by independent.nu (sound library). https://opengameart.org/content/heartbeat-single-sound CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Horror scream1, by Vinrax. https://opengameart.org/content/horror-scream1 CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Insect or alien scream, by qubodup. https://opengameart.org/content/insect-or-alien-scream CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Insect or alien scream (short), by qubodup. https://opengameart.org/content/insect-or-alien-scream-short CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Insect Sounds, by fvcalderan. https://opengameart.org/content/insect-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Machine shutting down, by Cough-E. https://opengameart.org/content/machine-shutting-down CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Mechanical Sounds, by BMacZero. https://opengameart.org/content/mechanical-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Metal footsteps on concrete, by Thimras. https://opengameart.org/content/metal-footsteps-on-concrete CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Metal Impact Sounds, by BMacZero. https://opengameart.org/content/metal-impact-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Metal Interactions, by qubodup. https://opengameart.org/content/metal-interactions CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Monster or beast sounds, by pauliuw. https://opengameart.org/content/monster-or-beast-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Monster snarls, by Darsycho. https://opengameart.org/content/monster-snarls CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Moving Boulder, by themightyglider. https://opengameart.org/content/moving-boulder CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Mutant Frog, by AntumDeluge. https://opengameart.org/content/mutant-frog CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Peacock scream, by independent.nu (sound library). https://opengameart.org/content/peacock-scream CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Rain + Long Thunder, by WuxiaScrub. https://opengameart.org/content/rain-long-thunder CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- SFX - Circuit breaker, by CleytonKauffman. https://opengameart.org/content/sfx-circuit-breaker CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Ship sinking, by Thimras. https://opengameart.org/content/ship-sinking CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Squeaky Rat, by qubodup. https://opengameart.org/content/squeaky-rat CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Squish Sounds Effects, by EZduzziteh. https://opengameart.org/content/squish-sounds-effects CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Steam release sounds, by bart. https://opengameart.org/content/steam-release-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Stone, rock or wood moved sound, by pauliuw. https://opengameart.org/content/stone-rock-or-wood-moved-sound CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Storm Arwen 2022, by Tsorthan Grove. https://opengameart.org/content/storm-arwen-2022 CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Tiny creatures sounds, by fvcalderan. https://opengameart.org/content/tiny-creatures-sounds CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Tiny vicious creature, by Darsycho. https://opengameart.org/content/tiny-vicious-creature CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- underwater or space engine rumble, by gmason. https://opengameart.org/content/underwater-or-space-engine-rumble CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Vulture Imitation, by AntumDeluge. https://opengameart.org/content/vulture-imitation CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Water Splash and sand footsteps, by Peludo. https://opengameart.org/content/water-splash-and-sand-footsteps CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
- Water Waves, by independent.nu (sound library). https://opengameart.org/content/water-waves CC0 1.0 (as stated on the page when downloaded). Processed layers in `game/audio`.
<!-- /audio -->

## Quiet puzzles (`deep/game/puzzles`)

All original work made for this game and given as CC0 1.0. No recordings, samples, photographs or generated images were used.

- Sounds and the five phrases: computed in Python with numpy (`deep/tools/puzzles/sounds.py`).
- Papers, signs, note strips and Kit's charts: drawn in Python (`deep/tools/puzzles/pictures.py`), with Dr Vance's stroke alphabet from the Cisterns. Printed words are set in Aileron (above).
- Models: poured in code by the puzzles themselves; furniture is from the game's own kit.

## The Kettle (`deep/game/people`)

- Jukebox records and small sounds (`records`, `sounds`): original, synthesised by `deep/tools/kettle/records.py`.
- The crew photograph (`textures/crew.webp`): original, drawn by `deep/tools/kettle/photograph.py`.
