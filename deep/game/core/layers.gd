class_name Layers
# Physics layer bits, matching [layer_names] in project.godot.

const WORLD := 1
const PLAYER := 2
const ENEMY := 4
const HITBOX := 8
const INTERACT := 16
const TRIGGER := 32
const DEBRIS := 64
## Something asleep on the floor: in nobody's way, but not out of harm's.
const SLEEPER := 128
## Part of the world that the blast of a barrel can hurt: barrels, crates, props. They are WORLD as well.
const FRAGILE := 256

const SHOOTABLE := WORLD | HITBOX
const BODIES := PLAYER | ENEMY | SLEEPER
