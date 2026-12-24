# Quiet puzzles

Giles, 2026-12-24: "I would enjoy occasional respite from FPS onslaught and some sort of more relaxed puzzle solving if you can weave that into the story."

## The thread: learning to talk to her

Dr Vance spent months learning to speak with something in the walls. She left **listening posts**: small calm places with a brass instrument, a yellow lamp, a stool and her
handwriting. Solving one teaches Marlow one short phrase of notes. The player collects the phrases without knowing what they are (Halden's staff thought she was testing the rock). In the
Cisterns her word cards show what they mean. In the Garden the player uses them in play. At the end, in the silence after the bore comes out, they are how the player calls her back.
So every puzzle is a step in the story, and the last "fight" of the game is a conversation.

| Post | Level | Word learned (revealed later) |
| --- | --- | --- |
| 1 | Station Nine | HELLO |
| 2 | The Workings | HERE |
| 3 | The Cisterns, laboratory | PLEASE, and the meaning of them all |
| 4 | Topside, settlers' stone ring | GO, much older than Vance |
| 5 | The Garden | THANK YOU (she teaches it; the player does not hear it in words until the ending) |

Missing one is never a dead end: the laboratory holds copies.

## Rules

1. **Safe and unhurried.** No enemies, no timer, no damage. A **yellow lamp** means so, everywhere in the game; keep that promise always. The music thins out.
2. **On the way, five to eight minutes**, one per level on the main route, plus one harder optional one guarding an upgrade or a keepsake.
3. **Look and think, not hunt.** Everything needed is in sight or a few steps away. One idea each, understood by playing with it, with an answer that makes you smile.
4. **Always responsive.** Pieces move well, sound good and show at once what they do. Playable with mouse and with controller. Never by colour alone or by pitch alone: every note also has a shape and a height.
5. **Help if wanted.** "Ask Tully" gives three steps of hint. After the third Tully offers to do it: "I could do this one. I would not tell anyone."
6. Before the Eye opens, nothing in a puzzle may say that the island is alive.

## The puzzles

Each is one self-contained scene, `res://puzzles/<id>/<id>.tscn`, origin at the middle of its door on the floor, facing -Z into the room, built by the puzzle developer. Builders reserve the
space, open a door to it, and connect the flag `puzzle_<id>`. Size is width x depth x height, clear inside.

| Id | Level | Size (m) | Idea |
| --- | --- | --- | --- |
| `boiler` | Station Nine, main route | 12 x 10 x 5 | Send steam through a wall of turning pipe pieces to thaw the frozen shaft door; two gauges want different pressures. |
| `post_1` | Station Nine, optional | 6 x 6 x 4 | Vance's instrument: rebuild a short phrase from its echo, one note at a time. |
| `charts` | The Kettle | table top | Kit's survey sheets, drawn on tracing film: turn and overlay them until the coastlines agree. They only agree if the island has moved. Kit blames the paper. |
| `railway` | Halden Heights, main route | 14 x 10 x 5 | The model village railway: set points and one turntable so that three little trains deliver the right wagons. |
| `switchyard` | The Workings, main route | 24 x 16 x 7 | The same idea at full size, with real ore carts, one shunting engine and a weighbridge. |
| `post_2` | The Workings, optional | 8 x 8 x 5 | An echo gallery: move three stone baffles so that a note reaches the far wall. |
| `cards` | The Cisterns, laboratory, main route | 8 x 6 x 4 | Match phrases to word cards using Vance's notes and crossings-out. |
| `locks` | The Cisterns, optional | 16 x 12 x 9 | Float a lamp-boat up three small tide locks. |
| `lens` | Topside, main route | 9 x 9 x 8 | The lighthouse: prisms and shutters send the sunrise to four marks along the coast. |
| `ring` | Topside, optional | 16 x 16 x open | The settlers' stones each hum at one height; the shadow of the tallest shows the order. |
| `rhythm` | The Fever, main route | 12 x 10 x 7 | A frightened nerve cluster: answer its patter, each time a little slower, until it settles. |
| `duet` | The Garden, main route | 20 x 20 x 10 | The garden sings half a phrase and leaves room for the rest. |

Pace in every level: quiet arrival, fight, **puzzle**, exploration, bigger fight, view.
