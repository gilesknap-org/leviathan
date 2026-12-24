# Credits

Every third-party asset: name, source URL, licence, where used.

- Voices: AI-generated with ElevenLabs (`eleven_v4`) from the project's own script, using stock voices River, George, Sarah, Jessica and Callum. Treatment in `tools/voice/make.py`. Disclosed in the game's credits.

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

## Kit textures (`game/world/textures/`), all CC0 1.0

Resized, recoloured and combined by `tools/kit/textures.py`.

| Source | URL | Used in |
| --- | --- | --- |
| Poly Haven, Concrete Wall 007 | https://polyhaven.com/a/concrete_wall_007 | mat_concrete |
| Poly Haven, Concrete Wall 003 | https://polyhaven.com/a/concrete_wall_003 | mat_bone |
| Poly Haven, Rough Wood | https://polyhaven.com/a/rough_wood | mat_timber |
| ambientCG, PaintedMetal004 | https://ambientcg.com/a/PaintedMetal004 | mat_steel_painted_teal, mat_steel_painted_red, mat_hazard, mat_sign |
| ambientCG, PaintedMetal012 | https://ambientcg.com/a/PaintedMetal012 | mat_steel_painted_cream, mat_steel_painted_grey |
| ambientCG, Metal038 | https://ambientcg.com/a/Metal038 | mat_steel_bare, mat_grating |
| ambientCG, Metal007 | https://ambientcg.com/a/Metal007 | mat_brass |
| ambientCG, Rust006 | https://ambientcg.com/a/Rust006 | mat_rust, mat_grating |
| ambientCG, DiamondPlate008C | https://ambientcg.com/a/DiamondPlate008C | mat_steel_tread |
| ambientCG, Rubber004 | https://ambientcg.com/a/Rubber004 | mat_rubber |
| ambientCG, Rock030 | https://ambientcg.com/a/Rock030 | mat_rock |
| ambientCG, Fabric030 | https://ambientcg.com/a/Fabric030 | mat_fabric |

`mat_tile`, `mat_growth`, `mat_amber`, `mat_home`, `mat_papers`, `mat_crystal`, `mat_flesh_healthy`, `mat_flesh_infected`, `mat_membrane`, `mat_cartilage`, `mat_thread_glow`, all models, signs, posters, handwritten papers, charts and decals are original.

Fonts drawn into the signs, posters, dials and screens by `tools/kit/art.py` (pictures only; no font file is shipped), all from https://fonts.google.com:
Bebas Neue, Barlow Condensed, Lobster, Passion One, Alfa Slab One, Reenie Beanie and VT323 (SIL Open Font Licence 1.1), Special Elite (Apache Licence 2.0).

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
