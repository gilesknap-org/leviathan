class_name HeightsGate extends Node3D
# The gate in the turnstile: it lets everybody in and nobody out until the parade is over. Then it folds back for good, with a bell,
# lamps round it and the loudspeaker's word. Which side of it a player is on is kept for each player by itself, so whoever is out in
# the passage can always come in, whatever the other one does. The way in is -X.

## Half as wide as the gap between the counters.
const HALF := 0.95
const HIGH := 4.4
## This far past it one counts as in. Nobody inside comes past the bars, so whoever stands beyond the middle was set down there and is
## let in once more.
const PAST := 0.75
## It opens for somebody this near, coming in.
const NEAR := 9.0
## After the parade: the music and the fireworks first.
const AFTER := 10.5
const FOLD := 0.13

## For good.
var open := false
var _out := {}
var _wide := 0.0
var _was := false
var _leaves: Array[Node3D] = []
var _body := HeightsParts.body(&"metal")
var _shape: CollisionShape3D
var _lamps: Node3D
var _light := OmniLight3D.new()

func _ready() -> void:
	for side in 2:
		var leaf := HeightsParts.part(self, "gateleaf")
		leaf.position.z = HALF * (side * 2 - 1)
		leaf.rotation.y = PI * side
		add_child(leaf)
		_leaves.append(leaf)
	_body.name = "Bars"
	add_child(_body)
	_shape = HeightsParts.block(_body, Vector3(0.12, HIGH, HALF * 2.0), Vector3(0, HIGH * 0.5, 0))
	_lamps = HeightsParts.part(self, "gatelamps")
	add_child(_lamps)
	_light.light_color = Color("ffd98a")
	_light.light_energy = 3.0
	_light.omni_range = 9.0
	_light.position = Vector3(-1.6, 3.4, 0)
	add_child(_light)
	_show_lamps()
	if Game.flag(&"heights_parade_done"):
		_free()
		_wide = 1.0
		_fold()
	else:
		Game.flag_changed.connect(_on_flag)

func _on_flag(id: StringName, value: Variant) -> void:
	if id != &"heights_parade_done" or not value or open:
		return
	Game.flag_changed.disconnect(_on_flag)
	await get_tree().create_timer(AFTER, false).timeout
	_free()
	Sfx.play(&"turnstile", global_position + Vector3.UP, 6.0)
	HeightsParts.chirp(self, "bell")
	Story.direct(&"dh_leave", true)

func _free() -> void:
	open = true
	_shape.set_deferred(&"disabled", true)
	_show_lamps()

func _show_lamps() -> void:
	_lamps.visible = open
	_light.visible = open

func _physics_process(delta: float) -> void:
	var wanted := open
	if not open:
		var held := false
		for p in Coop.players():
			var x := p.global_position.x - global_position.x
			var id := p.get_instance_id()
			var outside: bool = _out.get(id, x > 0.0)
			if x < -PAST:
				outside = false
			elif x > 0.0:
				outside = true
			if not _out.has(id) or _out[id] != outside:
				_out[id] = outside
				if outside:
					p.add_collision_exception_with(_body)
				else:
					p.remove_collision_exception_with(_body)
			wanted = wanted or outside and x < NEAR
			held = held or not outside and x > -2.5
		# Drawn back it is in nobody's way, unless somebody stands ready to slip out past the one who comes in
		_shape.disabled = wanted and not held
	if wanted != _was:
		_was = wanted
		if not open:
			Sfx.play(&"turnstile", global_position + Vector3.UP, -4.0)
	if _wide != float(wanted):
		_wide = move_toward(_wide, float(wanted), delta / 0.7)
		_fold()

func _fold() -> void:
	for leaf in _leaves:
		leaf.scale.z = lerpf(1.0, FOLD, smoothstep(0.0, 1.0, _wide))
