# Nothing hangs in the air

A pickup 6 cm over a desk, a rope with no posts, a pipe that stops at a doorway: each breaks the place. The scanner finds them, the
mender cures most, and the rest is cured by hand in the level's Python. What counts is what a player can see from where they can stand.

All of it runs headless except `look`. Commands are from `deep/`.

## Scan

    tools/world/build.sh float <id>              every finding of one level, and a list of them in tools/world/.tools/build/<id>/floating.json
    tools/world/build.sh look <id> [pattern]     a picture of each (or of those with the pattern in their name), into .tools/build/<id>/floating
    ASK=Cable22,Urn tools/world/build.sh float <id>     what those touch, and why they are held or not

A line reads: why, name, where, gap to what is under it, note, how many things hang together in it.

| why | means | usual cure |
|---|---|---|
| air | touches nothing that is held | set it down, or give it a shelf, a bracket, a hook |
| tips | its weight is outside what it stands on | move it a few centimetres on to it |
| span | too far between its supports, or held at one end only | posts, brackets, thicker steel |
| end | a rope or cable with a free end | run it into the wall, or tie it |
| open | a pipe or duct that stops in the open | into the wall, round a bend, or a flange |
| sunk | next to nothing of it shows | raise it |
| loose rock | a closed piece of rock that touches no other rock | see below |

The scanner (`game/world/build/afloat.gd`) looks at the triangles of visible meshes, not at collision. Things that touch within 2.2 cm hold
each other, and everything must lead back to the rock or a room. Findings nobody can see from walkable ground (hidden, or smaller than
two pixels from there) are left out; their number is in the first line.

**Loose rock.** Where a pillar is broken through or two hollows meet, a piece of rock can be left standing in the air. `build.sh rock` leaves
out every such piece under 0.4 m3, with the stones and plants on it, and prints `LOOSE rock:` for the larger ones. Cure those in the
layout: `L.core(x, z, y0, y1, radius)` fills the waist of a broken pillar after everything else has been cut. The suite lists loose rock by
size, with the nearest walkable point, for every level; it fails only where `afloat.json` says `rock_mended`.

## Mend

    tools/world/build.sh mend <id>               writes game/levels/<id>/rests.json
    tools/world/build.sh level <id> dress        lays it over the layout

Do that twice: what was set down first can carry the next. `rests.json` is made, so do not edit it; an entry is bound to the place a thing
has in the layout, and one whose thing has moved is ignored. After larger changes by hand, delete the file and mend again. What it adds
(rods, clamps, flanges) has no collision, and a thing it moves up to 30 cm keeps its collision, so routes and navigation stay.

What it does by itself: a pick-up or note goes down up to 1.25 m; a grapple ring gets a rope from the roof or an arm from the wall; a string
gets a tie at each free end; growth, stones and papers with no ground under them are taken out; what lies on something that is not yet
standing waits for the next round (so go round until it finds nothing). Look at the pictures afterwards.

Then by hand, in the layout, never in a `.tscn`:

- `L.bars(name, (material, a, b, size), ...)`: posts, brackets, girders, with no collision.
- `L.rope_rail(point, point, ..., height, step)`: a rope handrail on posts that find the ground.
- `Shell.strung(parent, id, at, yaw, ceiling)`: a string of lights or washing in a puzzle room, with cords up to the ceiling.
- A mesh named `Cable`, `Rope` or `...Cords` is held at its two ends, however long. Keep a rope in a mesh of its own.

Do not move things to other places, do not change fights or routes, and keep posts out of the way.

## What is particular to a level

`game/levels/<id>/afloat.json`: `shell` (names of meshes that are floor and walls), `whole` (nodes that are one thing made of loose meshes,
such as a big wheel), `grown` (scattered pieces that grow out of walls and roofs too: they must be held at their foot, not stand),
`hangs` (beginnings of names of meshes that hang on threads: a hold at the top does, however long), `exceptions` (`name`, `at` if there are several, `why`), `rock_mended`, and `mended`. Set `mended` to true once nothing is left: from
then on the suite `floating` fails when something hangs there. Levels without it are named by the suite and left.

## False or real?

1. `look` at it. If you would not notice it in the game, it is not worth a cure.
2. `ASK` for it. `(loose)` behind a neighbour means that the neighbour is the fault: cure that one and both go.
3. A whole room or model in the list: a floor by an unknown name (`shell`), or a model of loose parts (`whole`).
4. Meant to swim, fly or hang: an exception, with its reason. Never an exception to get rid of a fault.

It cannot see: parts loose inside a modelled thing or a `whole`, anything but the state the level opens in (doors open, things carried),
enemies, effects, and `hidden` or `unseen` things, which it names at the end.

## Prove it afterwards

1. `float <id>`: nothing left; `mended` set.
2. `cmp` nav.res with the committed one. The same means that no route changed. If not, find out what moved.
3. `tools/run.sh check`, then `tools/run.sh test` with `in_reach level ledges climbs far_side floating`.
4. The level's walk unaided, stuck 0.
5. Look at the pictures of what you built, from where a player stands.
