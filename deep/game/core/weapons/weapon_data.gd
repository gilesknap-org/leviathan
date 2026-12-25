class_name WeaponData extends Resource
# Everything that makes a weapon what it is. One .tres per weapon in core/weapons/data.

enum Kind { MELEE, GUN, BEAM, FLARE, GRAPPLE }

@export var id := &""
@export var title := ""
@export_multiline var blurb := ""
@export var kind := Kind.GUN
## Quick slot 1-4, or 0 for tools with their own button.
@export var slot := 0

@export_group("Damage")
@export var damage := 16.0
@export var hit_kind := &"rivet"
@export var pellets := 1
@export var reach := 90.0
## Full damage to `falloff_start` metres, `falloff_floor` of it from `falloff_end`.
@export var falloff_start := 25.0
@export var falloff_end := 60.0
@export_range(0.0, 1.0) var falloff_floor := 0.6
@export var stagger := 0.0
@export var force := 2.0
@export var pierce := 0

@export_group("Handling")
@export var interval := 0.16
@export var automatic := false
@export var spread := 1.0
@export var spread_aim := 0.12
@export var spread_move := 0.9
@export var bloom := 0.45
@export var bloom_recovery := 6.0
@export var recoil := 1.1
@export var recoil_side := 0.4
## How many times larger things look through the sights.
@export var zoom := 1.0
@export var aim_time := 0.13
@export var draw_time := 0.36
@export var noise := 34.0

@export_group("Aim assist")
## Degrees from the edge of a target. See AimAssist.
@export var autoaim := 2.0
@export var magnetism := 5.5
@export var assist_range := 38.0

@export_group("Ammunition")
@export var ammo := &""
@export var magazine := 12
@export var reload_time := 1.6
## What it throws out (see Fx.casing), and whether at each shot or when it is opened to reload.
@export var casing := &""
@export var casing_on_shot := true
## When rounds go in, as fractions of reload_time. Cancel after any of them and keep those rounds.
@export var reload_stages: PackedFloat32Array = PackedFloat32Array([0.62])

@export_group("Heat")
@export var heat_rate := 0.34
@export var cool_rate := 0.42
@export var vent_time := 2.2

@export_group("Feel")
@export var shake := 0.16
@export var hit_stop := 0.0
@export var rumble_weak := 0.2
@export var rumble_strong := 0.35
@export var rumble_time := 0.08
@export var flash_color := Color("ffb45c")
@export var flash_energy := 3.0

@export_group("Upgrades")
@export var upgrades: Array[UpgradeData] = []

const DIR := "res://core/weapons/data/%s.tres"
const ALL: Array[StringName] = [&"spanner", &"rivet_gun", &"breacher", &"arc_lance", &"flare", &"grapple"]

static func load_id(weapon: StringName) -> WeaponData:
	return load(DIR % weapon)

## A copy with the bought upgrades applied.
func upgraded(owned: Array) -> WeaponData:
	var out: WeaponData = duplicate()
	for u in upgrades:
		if u.id not in owned:
			continue
		for key: String in u.multiply:
			var value: Variant = out.get(key)
			out.set(key, roundi(value * u.multiply[key]) if value is int else value * u.multiply[key])
		for key: String in u.add:
			out.set(key, out.get(key) + u.add[key])
	return out

func effects(owned: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for u in upgrades:
		if u.effect and u.id in owned:
			out.append(u.effect)
	return out

func damage_at(distance: float) -> float:
	return damage * lerpf(1.0, falloff_floor, clampf(inverse_lerp(falloff_start, falloff_end, distance), 0.0, 1.0))
