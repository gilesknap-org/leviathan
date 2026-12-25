extends Staging
# Everyone aboard. She lifts her head, looks back once, and goes home; and then, on a radio in an empty wheelhouse, the last word.
# The boat, the island and its head are the level's (EngineEnding, Play/EndingStage); this scene keeps its clock, so that she
# answers "And the island?" by moving. The sun stands behind her until she dives, and then it is theirs.
# Music: `ending` is wound to 54 s (the tune in D major), so that its "looks back and dives" at 99 s is hers and its last note is over
# before anybody speaks.

const TUNE := 54.4
const DECK := 0.97
const BENCH := 1.40
const PEOPLE := "res://models/people/%s.glb"
## In the boat's space: who sits if they can, who stands, and where their feet are.
const PLACES := {olwen = Vector3(1.22, 0.96, 1.86), dobbs = Vector3(1.70, 0.94, 2.62), lamb = Vector3(1.70, 0.94, 3.5), kit = Vector3(0.35, 1.03, 4.75), anselm = Vector3(1.15, 1.04, 5.3)}

var _at: Vector3
var _boat: Node3D
var _stage: Node3D
var _folk := {}
var _air: Environment
var _fog := 0.0

func _init() -> void:
	pauses = {&"end_01": 7.0, &"end_02": 0.8, &"end_09": 3.2, &"end_10": 0.9, &"end_03": 1.6, &"end_04": 1.4, &"end_05": 0.9,
		&"end_06": 10.0, &"end_07": 28.6, &"end_08": 2.6}
	tail = 8.0

func _direct() -> void:
	_stage = Game.level.get_node("Play/EndingStage")
	_at = _stage.global_position
	_boat = _stage.get("boat")
	if WorldFx.current:
		WorldFx.current.beating = false
	_stage.call("begin")
	_music()
	_seat_everybody()
	var tully: Actor = _folk.tully
	_loops.erase(loop(&"sea", _boat, -6.0))
	fade(0.0, 0.0, 0.5, 2.2)

	# A small boat and a large island.
	shot(0.0, _at + Vector3(36, 5.5, 27), _at + Vector3(-60, 10, 1), {to = _at + Vector3(28, 4.4, 21), fov = 40.0})
	# Two old friends.
	_cut(6.4, Vector3(0.95, 1.95, 2.62), Vector3(-6.0, 2.1, 2.45), {to = Vector3(0.6, 1.95, 2.58), fov = 44.0, focus = 40.0})
	# All five.
	_cut(on(&"end_09", -2.7), Vector3(-0.75, 2.0, 3.0), Vector3(1.45, 2.18, 2.28), {to = Vector3(-0.7, 2.05, 2.5), fov = 40.0, focus = 2.4})
	var mine := on(&"end_09", 1.6)
	_cut(mine, Vector3(-3.35, 2.2, 3.5), Vector3(-1.55, 2.05, 3.05), {to = Vector3(-3.1, 2.18, 3.4), fov = 33.0, focus = 1.8})
	act(mine, _marlow.bind(false))
	# What do we tell Halden.
	var ask := on(&"end_03", -1.2)
	act(ask, _marlow.bind(true))
	_cut(ask, Vector3(0.85, 2.75, 2.55), Vector3(-40, 1.0, -2.0), {to = Vector3(0.45, 2.6, 2.6), look_to = Vector3(-40, 1.8, -5.0), fov = 46.0})
	# And the island?
	var rise := after(&"end_05", 0.9)
	act(rise, _clock.bind(9.0))
	act(rise, _stage.rumble_up)
	var seen := rise + 2.8
	shot(seen, Vector3(-0.8, 2.05, 2.75), Vector3(1.45, 2.2, 2.25), {ride = _boat, fov = 36.0, focus = 2.4})
	for who: StringName in [&"olwen", &"dobbs"]:
		act(seen - 0.4, _do.bind(who, &"startled"))
	shot(seen + 2.4, _at + Vector3(-8, 3.0, -5), _at + Vector3(-330, 22, -150), {look_to = _at + Vector3(-330, 32, -165), fov = 22.0, fov_to = 19.0})
	shot(on(&"end_06", -0.9), Vector3(0.95, 1.9, 3.62), Vector3(-10.0, 2.9, -1.3), {ride = _boat, to = Vector3(0.8, 1.9, 3.56), fov = 40.0})
	# Once, back at them.
	var look := after(&"end_06", 0.9)
	act(look, _clock.bind(20.6))
	act(look, _clear.bind(0.45))
	shot(look, _at + Vector3(-9, 3, -9), _at + Vector3(-318, 26, -168), {to = _at + Vector3(-9, 3.4, -9), look_to = _at + Vector3(-300, 27, -166), fov = 20.0, fov_to = 14.0})
	var wave := look + 7.6
	shot(wave, Vector3(-0.95, 1.95, 2.9), Vector3(1.45, 2.25, 2.2), {ride = _boat, to = Vector3(-1.0, 1.95, 2.7), fov = 42.0, focus = 2.5})
	act(wave + 0.2, _do.bind(&"olwen", &"wave"))
	act(wave + 1.1, _do.bind(&"dobbs", &"wave"))
	# Down. And there is the sun.
	var dive := wave + 3.7
	act(dive, _clock.bind(34.4))
	act(dive, _clear.bind(0.8))
	shot(dive, _at + Vector3(17, 6.2, 15), _at + Vector3(-300, 21, -45), {to = _at + Vector3(15, 7.5, 13), look_to = _at + Vector3(-300, 12, -30), fov = 46.0, fov_to = 52.0})
	sound(dive + 8.5, &"phrase_thanks", null, -4.0)
	act(dive + 7.0, _under)
	# Nobody in the wheelhouse.
	var radio := on(&"end_07", -2.0)
	act(radio, _wheelhouse)
	sound(on(&"end_07", -1.3), &"radio_hiss", _boat, -8.0)
	_cut(radio, Vector3(-0.05, 2.86, -1.75), Vector3(-0.72, 2.72, -2.95), {to = Vector3(-0.32, 2.80, -2.12), fov = 44.0})
	var heard := after(&"end_07", 0.1)
	_cut(heard, Vector3(-0.1, 2.15, 2.95), Vector3(1.7, 2.2, 2.55), {to = Vector3(0.0, 2.15, 2.9), fov = 30.0, focus = 1.7})
	act(heard, _marlow.bind(false))
	_cut(on(&"end_08", -0.7), Vector3(-3.05, 2.18, 3.3), Vector3(-1.55, 2.1, 3.02), {to = Vector3(-2.95, 2.18, 3.25), fov = 34.0, focus = 1.6})
	# A small boat.
	var last := after(&"end_08", 0.8)
	act(last, _marlow.bind(true))
	shot(last, _at + Vector3(30, 5.0, 17), _at + Vector3(-60, 7.0, -4), {to = _at + Vector3(40, 9.0, 22), fov = 40.0, fov_to = 44.0})
	fade(finish_time() - 2.0, 1.8, 3.0, 0.0)

## A shot aboard. The level's clock is wound back at each until she stirs.
func _cut(at: float, from: Vector3, look: Vector3, options := {}) -> void:
	options.ride = _boat
	shot(at, from, look, options)
	if at < 28.0:
		act(at, _clock.bind(0.0))

func _clock(seconds: float) -> void:
	_stage.set("_clock", seconds)

func _music() -> void:
	Music.set_theme(&"ending")
	Music.set_state(&"calm")
	for p: AudioStreamPlayer in Music.get("_players").values():
		p.play(TUNE)

## All of her, to the last rock.
func _under() -> void:
	var mark: Node3D = _stage.get("island_mark")
	for part in mark.get_children():
		if part is Node3D and part != _stage.get("head_mark"):
			create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(part, "position:y", -75.0, 9.0).as_relative()

## How much of the haze is left between them and her.
func _clear(share: float) -> void:
	if not _air and _camera.environment:
		_air = _camera.environment
		_fog = _air.fog_density
	if _air:
		_air.fog_density = _fog * share

func _seat_everybody() -> void:
	var tully := actor(TULLY, Vector3(-1.55, BENCH - 0.26, 2.95), 86.0, &"tully", _boat)
	tully.settle_into(&"sit", 0.0)
	_folk.tully = tully
	_away("Shape_tully")
	# The level's first hill still stands behind the real island. It joins her neck to it; let it go down with her.
	var hill := Game.level.find_child("IslandStand", true, false) as Node3D
	var isle: Node3D = _stage.get("island_mark")
	if hill and not isle.is_ancestor_of(hill):
		hill.reparent(isle)
	for who: String in PLACES:
		if not ResourceLoader.exists(PEOPLE % who):
			continue
		var mark := _stage.find_child("Mark_" + who, true, false) as Node3D
		if mark:
			mark.hide()
		_away("Shape_" + who)
		var a := actor(PEOPLE % who, PLACES[who], 86.0, StringName(who), _boat)
		a.settle_into(&"sit" if a.player and a.player.has_animation(&"sit") else &"idle", 0.0)
		_folk[StringName(who)] = a
	# A woollen hat, and that is all anybody gets to see of Marlow.
	var shape := Game.level.find_child("Shape_marlow", true, false) as Node3D
	if shape:
		var hat := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.142
		ball.height = 0.30
		hat.mesh = ball
		var wool := StandardMaterial3D.new()
		wool.albedo_color = Color("27343c")
		wool.roughness = 1.0
		hat.material_override = wool
		_boat.add_child(hat)
		hat.position = Vector3(-1.55, 1.42 + 0.715, 2.15)
		_folk[&"hat"] = hat

func _away(id: String) -> void:
	var it := Game.level.find_child(id, true, false) as Node3D
	if it:
		it.hide()

func _marlow(on_: bool) -> void:
	for it: Node3D in [Game.level.find_child("Shape_marlow", true, false), _folk.get(&"hat")]:
		if it:
			it.visible = on_

func _do(who: StringName, clip: StringName) -> void:
	if _folk.has(who):
		(_folk[who] as Actor).play(clip)

func _wheelhouse() -> void:
	lamp(Vector3(-0.72, 2.95, -2.45), Color("ffc27a"), 0.9, 2.2, _boat)
	lamp(Vector3(0.0, 3.45, -1.7), Color("ffb870"), 0.5, 3.5, _boat)

func _settle() -> void:
	if WorldFx.current:
		WorldFx.current.beating = false
	if _air:
		_air.fog_density = _fog
	for who: Variant in _folk:
		if is_instance_valid(_folk[who]):
			_folk[who].queue_free()
	if is_instance_valid(_stage):
		_stage.call("close_down")
		_stage.hide()
		var outside: EngineOutdoors = _stage.get("outdoors")
		if outside:
			var water: ShaderMaterial = outside.ocean.material_override
			water.set_shader_parameter(&"wake", 0.0)
			water.set_shader_parameter(&"swell", 0.45)
