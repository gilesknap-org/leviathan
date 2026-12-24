class_name Hit extends RefCounted
# One instance of damage. Passed to `take_hit(hit)` on anything hurtable.

var damage := 0.0
var position := Vector3.ZERO
var direction := Vector3.FORWARD
var force := 0.0
var kind := &"rivet"
var source: Node
## Filled in by the Hitbox that received it.
var part := &"body"
var weak := false
## Turned by armour.
var blocked := false
## Extra stagger on top of the damage itself.
var stagger := 0.0
## Effects carried by upgrades, e.g. &"ignite".
var effects: Array[StringName] = []

static func make(damage_: float, kind_: StringName, source_: Node, position_: Vector3, direction_: Vector3, force_ := 0.0) -> Hit:
	var h := Hit.new()
	h.damage = damage_
	h.kind = kind_
	h.source = source_
	h.position = position_
	h.direction = direction_
	h.force = force_
	return h

func scaled(multiplier: float, part_: StringName) -> Hit:
	var h := Hit.make(damage * multiplier, kind, source, position, direction, force)
	h.part = part_
	h.weak = multiplier > 1.2
	h.stagger = stagger
	h.effects = effects
	return h
