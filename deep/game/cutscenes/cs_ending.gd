extends Staging
# Everyone aboard. She lifts her head, looks back once, and goes home; and then, on a radio in an empty wheelhouse, the last word.
# The boat, the sky and the sea are the level's (EngineEnding, Play/EndingStage); she is her_at_last.gd, and answers "And the
# island?" by moving. Whenever we are aboard we are where Marlow stands; only for the last answer do we step back and see who gives it.
# The question and its answer are one frame, twice: first it holds an island, then it holds her.
# Music: `ending` comes in where its "looks back and dives", at 99 s, will be hers; its last note is over before anybody speaks.

const Her := preload("res://cutscenes/her_at_last.gd")
const PEOPLE := "res://models/people/%s.glb"
## Bench height on the port side, where Tully sits.
const BENCH := 1.40
const TULLY_AT := Vector3(-1.55, BENCH - 0.26, 2.95)
## In the boat's space, where their feet are. Whoever has a clip for it sits.
const PLACES := {olwen = Vector3(1.24, 0.96, 1.74), dobbs = Vector3(1.70, 0.94, 2.22), kit = Vector3(1.70, 0.94, 2.84), lamb = Vector3(1.70, 0.94, 3.44), anselm = Vector3(1.70, 0.94, 4.10)}
## Over Tully's shoulder, to where her head will be.
const SHOULDER := Vector3(-0.12, 2.26, 3.16)
const STERN := Vector3(0.0, 0.96, 4.3)
## A step back from there, for the one time that Marlow is seen.
const BEHIND := Vector3(0.75, 2.5, 3.15)
const AHEAD := Vector3(-9.0, 2.62, -1.45)

var _at: Vector3
var _boat: Node3D
var _stage: Node3D
var _marlow: CoopExtra
var _moss: CoopExtra
var _her: Node3D
var _folk := {}
var _air: Environment
var _fog := 0.0

func _init() -> void:
	pauses = {&"end_01": 7.0, &"end_02": 0.8, &"end_09": 3.2, &"end_10": 0.9, &"end_03": 1.6, &"end_04": 1.4, &"end_05": 0.9,
		&"end_06": 13.6, &"end_07": 31.0, &"end_08": 2.6}
	tail = 8.0

func _direct() -> void:
	_stage = Game.level.get_node("Play/EndingStage")
	_at = _stage.global_position
	_boat = _stage.get("boat")
	if WorldFx.current:
		WorldFx.current.beating = false
	_stage.call("begin")
	_bring_her()
	_seat_everybody()
	act(1.6, _music)
	_loops.erase(loop(&"sea", _boat, 5.0))
	fade(0.0, 0.0, 0.5, 2.2)

	# A small boat, a large island, and a breath.
	shot(0.0, _at + Vector3(36, 5.5, 27), _at + Vector3(-60, 10, 1), {to = _at + Vector3(28, 4.4, 21), fov = 40.0})
	act(0.0, _clear.bind(1.7))
	act(1.0, _her.breathe)
	# Two old friends.
	_cut(6.4, Vector3(-0.95, 2.14, 1.75), Vector3(-5.4, 2.12, 6.0), {to = Vector3(-1.07, 2.12, 1.81), fov = 46.0})
	act(6.3, _turn.bind(58.0))
	# All of them.
	act(on(&"end_09", -2.7), _turn.bind(86.0))
	_cut(on(&"end_09", -2.7), Vector3(-0.95, 2.0, 3.02), Vector3(1.45, 2.14, 2.92), {to = Vector3(-0.88, 2.03, 2.90), fov = 46.0, focus = 2.4})
	_cut(on(&"end_09", 1.6), Vector3(-3.35, 2.2, 3.5), Vector3(-1.55, 2.05, 3.05), {to = Vector3(-3.1, 2.18, 3.4), fov = 33.0, focus = 1.8})
	# What do we tell Halden.
	_cut(on(&"end_03", -1.2), SHOULDER, AHEAD, {fov = 46.0})
	# And the island?
	var rise := after(&"end_05", 0.9)
	act(rise, _her.rise)
	act(rise, _stage.rumble_up)
	var seen := rise + 2.8
	_cut(seen, Vector3(-0.98, 2.05, 2.90), Vector3(1.45, 2.34, 2.90), {fov = 48.0, focus = 2.4})
	for who: StringName in PLACES:
		act(seen - 0.4, _up.bind(who))
	shot(seen + 2.4, _at + Vector3(-8, 3.0, -5), _at + Vector3(-300, 34, -196), {look_to = _at + Vector3(-300, 58, -226), fov = 27.0, fov_to = 25.0})
	var last := on(&"end_06", -0.9)
	act(last, _at_the_rail.bind(true))
	# With Moss there too, a little further to the left
	_cut(last, BEHIND, BEHIND + (AHEAD - SHOULDER).rotated(Vector3.UP, deg_to_rad(3.0 if _moss else 0.0)), {fov = 50.0})
	# Once, back at them.
	var look := after(&"end_06", 0.8)
	act(look, _at_the_rail.bind(false))
	act(look, _her.look_back)
	act(look, _clear.bind(0.7))
	shot(look, _at + Vector3(-9, 3, -9), _at + Vector3(-215, 44, -212), {to = _at + Vector3(-9, 3.4, -9), look_to = _at + Vector3(-172, 41, -200), fov = 24.0, fov_to = 16.0})
	var wave := look + 9.4
	_cut(wave, Vector3(-1.0, 1.95, 2.92), Vector3(1.45, 2.38, 2.88), {to = Vector3(-1.08, 1.95, 2.88), fov = 49.0, focus = 2.5})
	act(wave + 0.2, _do.bind(&"olwen", &"wave"))
	act(wave + 0.7, _do.bind(&"kit", &"wave"))
	act(wave + 1.1, _do.bind(&"dobbs", &"wave"))
	act(wave + 1.4, _do.bind(&"lamb", &"wave"))
	act(wave + 0.4, _do.bind(&"anselm", &"wave"))
	# Down, all of her, to the tail. And there is the sun.
	var dive := wave + 3.7
	act(dive, _her.dive)
	act(dive, _clear.bind(1.2))
	shot(dive, _at + Vector3(17, 6.2, 15), _at + Vector3(-300, 24, -110), {to = _at + Vector3(12, 7.5, 13), look_to = _at + Vector3(-300, 26, 105), fov = 46.0, fov_to = 50.0})
	# Nobody in the wheelhouse.
	var radio := on(&"end_07", -2.0)
	act(radio, _wheelhouse)
	act(radio, _her.hide)
	sound(on(&"end_07", -1.3), &"radio_hiss", _boat, -8.0)
	_cut(radio, Vector3(-0.05, 2.86, -1.75), Vector3(-0.72, 2.72, -2.95), {to = Vector3(-0.32, 2.80, -2.12), fov = 44.0})
	_cut(after(&"end_07", 0.1), Vector3(-0.35, 2.3, 2.48), Vector3(1.7, 2.5, 2.49), {to = Vector3(-0.2, 2.3, 2.46), fov = 29.0, focus = 1.9})
	_cut(on(&"end_08", -0.7), Vector3(-3.05, 2.18, 3.3), Vector3(-1.55, 2.1, 3.02), {to = Vector3(-2.95, 2.18, 3.25), fov = 34.0, focus = 1.6})
	# A small boat.
	shot(after(&"end_08", 0.8), _at + Vector3(30, 5.0, 17), _at + Vector3(-60, 7.0, -4), {to = _at + Vector3(40, 9.0, 22), fov = 40.0, fov_to = 44.0})
	fade(finish_time() - 2.0, 1.8, 3.0, 0.0)

## A shot aboard.
func _cut(at: float, from: Vector3, look: Vector3, options := {}) -> void:
	options.ride = _boat
	shot(at, from, look, options)

func _music() -> void:
	Music.set_theme(&"ending")
	Music.set_state(&"calm")
	for p: AudioStreamPlayer in Music.get("_players").values():
		p.play(99.0 - (after(&"end_06", 0.8) - 1.6))

## The level has an island of its own there; now that she is here, she carries it.
func _bring_her() -> void:
	for it: Node in [_stage.get("island_mark"), _stage.get("head_mark"), Game.level.find_child("IslandStand", true, false), Game.level.find_child("HeadStand", true, false)]:
		if it is Node3D:
			(it as Node3D).hide()
	_her = Her.new()
	_her.water = (_stage.get("outdoors") as EngineOutdoors).ocean.material_override
	_stage.add_child(_her)
	_her.global_position = _at + Vector3(-300, 0, 40)
	# From here on the level only rocks the boat
	_stage.set("_creature", _her)
	# and leaves the last word to the radio: she sings it as she goes
	_stage.set("_sung", true)

## How much of the haze is left between them and her.
func _clear(share: float) -> void:
	if not _air and _camera.environment:
		_air = _camera.environment
		_fog = _air.fog_density
	if _air:
		_air.fog_density = _fog * share

func _seat_everybody() -> void:
	for who: String in ["tully", "marlow"] + PLACES.keys():
		for id: String in ["Shape_" + who, "Mark_" + who]:
			var it := Game.level.find_child(id, true, false) as Node3D
			if it:
				it.hide()
	var tully := actor(TULLY, TULLY_AT, 86.0, &"tully", _boat)
	tully.settle_into(&"sit", 0.0)
	_folk.tully = tully
	# In the stern by the winch, looking where they are all looking.
	var two := both(Vector3(-0.95, 0.96, 2.55), 57.0, STERN, 78.0, &"idle", _boat)
	for one in two:
		if one:
			one.lit(false)
			one.look(AHEAD)
	_marlow = two[0]
	_moss = two[1]
	_marlow.hide()
	lamp(Vector3(-0.55, 2.75, 2.75), Color("ffd9b8"), 0.5, 1.9, _boat)
	for who: String in PLACES:
		if ResourceLoader.exists(PEOPLE % who):
			var a := actor(PEOPLE % who, PLACES[who], 86.0, StringName(who), _boat)
			var clip := &"work" if who == "anselm" else &"sit"	# he knits; he always knits
			a.settle_into(clip if a.player and a.player.has_animation(clip) else &"idle", 0.0)
			_folk[StringName(who)] = a

func _do(who: StringName, clip: StringName) -> void:
	if _folk.has(who):
		(_folk[who] as Actor).play(clip)

## On their feet, and they stay there.
func _up(who: StringName) -> void:
	if _folk.has(who):
		(_folk[who] as Actor).rest = &"idle"
		(_folk[who] as Actor).play(&"startled")

## Marlow beside Tully, and Moss on the other side. Moss would hide Tully, who then sits further along, before the dark water.
func _at_the_rail(there: bool) -> void:
	_marlow.visible = there
	if _moss:
		_moss.position = Vector3(-1.0, 0.96, 3.4) if there else STERN
		_moss.rotation_degrees.y = 57.0 if there else 78.0
		(_folk.tully as Actor).position.z = 1.45 if there else TULLY_AT.z

func _turn(yaw: float) -> void:
	(_folk.tully as Actor).rotation_degrees.y = yaw

func _wheelhouse() -> void:
	lamp(Vector3(-0.72, 2.95, -2.45), Color("ffc27a"), 0.9, 2.2, _boat)
	lamp(Vector3(0.0, 3.45, -1.7), Color("ffb870"), 0.5, 3.5, _boat)

func _settle() -> void:
	if WorldFx.current:
		WorldFx.current.beating = false
	if _air:
		_air.fog_density = _fog
	if is_instance_valid(_her):
		_her.queue_free()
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
