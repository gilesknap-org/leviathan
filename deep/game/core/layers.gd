class_name Layers
# Physics layer bits, matching [layer_names] in project.godot.

const WORLD := 1
const PLAYER := 2
const ENEMY := 4
const HITBOX := 8
const INTERACT := 16
const TRIGGER := 32
const DEBRIS := 64

const SHOOTABLE := WORLD | HITBOX
const BODIES := PLAYER | ENEMY
