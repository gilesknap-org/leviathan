class_name EngineEnding extends Node3D
# Aboard the Nellie at sunset. Marks Mark_<who> hold the people; their models are used when they exist, a shape in a blanket until then.
# The island lifts its head, looks back once, and dives. Times are seconds from the start of cs_ending.

const PEOPLE := ["olwen", "kit", "lamb", "dobbs", "anselm", "tully", "marlow"]
const PERSON := "res://models/people/%s.glb"
const NELLIE := "res://models/setpieces/nellie.glb"
const CREATURE := "res://models/setpieces/creature.glb"
const ISLAND := "res://models/setpieces/island.glb"
## The Nellie's deck, over the water.
const DECK := 0.97
const RISE := 9.0
const LOOK := 21.0
const DIVE := 37.0

@export var outdoors: EngineOutdoors
@export var island_mark: Node3D
@export var head_mark: Node3D
@export var boat: Node3D

var _clock := -1.0
var _island: Node3D
var _head: Node3D
var _creature: Node3D
var _eye: OmniLight3D
var _here := {}
var _boat_home := Transform3D.IDENTITY

func _ready() -> void:
	for id: String in PEOPLE:
		if find_child("Mark_" + id, true, false):
			_stand_in("Shape_" + id, PERSON % id, boat)
	if not ResourceLoader.exists(CREATURE):
		if not ResourceLoader.exists(ISLAND):
			_take("IslandStand", island_mark)
		_take("HeadStand", head_mark)
		_island = island_mark
		_head = head_mark
	_stand_in("NellieStand", NELLIE, boat)
	_take("NellieBench", boat)
	_boat_home = boat.transform
	if Game.level.get(&"viewing"):
		_all_now()
	else:
		hide()

## What the scene needs and nobody sees before it: seven people and a boat, over a gigabyte of pictures on the card.
func _things() -> Array[String]:
	var paths: Array[String] = [NELLIE, CREATURE if ResourceLoader.exists(CREATURE) else ISLAND]
	for id: String in PEOPLE:
		paths.append(PERSON % id)
	return paths.filter(func(path: String) -> bool: return not _here.has(path) and ResourceLoader.exists(path))

## Brings them while the player is on the way out. Whoever waits for this may go on when everybody is aboard.
func prepare() -> void:
	for path in _things():
		var scene := await EngineLater.fetch(path)
		if not is_inside_tree():
			return
		_bring(path, scene)

func _all_now() -> void:
	for path in _things():
		_bring(path, load(path))

func _bring(path: String, scene: PackedScene) -> void:
	if _here.has(path) or not scene:
		return
	_here[path] = true
	var it := scene.instantiate()
	match path:
		NELLIE:
			boat.add_child(it)
		CREATURE:
			_creature = it
			island_mark.add_child(it)
		ISLAND:
			island_mark.add_child(it)
		_:
			_seat(path.get_file().get_basename(), it)

## The plain shape gives way to the model, or goes aboard in its place.
func _stand_in(id: String, path: String, to: Node3D) -> void:
	if not ResourceLoader.exists(path):
		_take(id, to)
		return
	var own := Game.level.find_child(id, true, false) as Node3D
	if own:
		own.hide()

func _take(id: String, to: Node3D) -> void:
	var own := Game.level.find_child(id, true, false) as Node3D
	if own:
		own.reparent.call_deferred(to, true)
		RestPaint.hold.call_deferred(own)

func _seat(id: String, who: Node) -> void:
	var mark := find_child("Mark_" + id, true, false) as Node3D
	if not mark:
		who.free()
		return
	mark.add_child(who)
	# The marks are at seat height; the models have their feet at 0. Whoever cannot sit stands in front of the bench.
	var sits := who.find_children("*", "AnimationPlayer", true, false).any(func(p: AnimationPlayer) -> bool: return p.has_animation(&"sit"))
	who.position = Vector3(0, DECK - mark.position.y, 0.0 if sits else -0.45)
	for player: AnimationPlayer in who.find_children("*", "AnimationPlayer", true, false):
		for clip: StringName in [&"sit", &"idle"]:
			if player.has_animation(clip):
				player.play(clip)
				player.seek(randf() * 2.0)
				break

## Called by a cue as the cutscene starts.
func begin() -> void:
	_all_now()
	show()
	_clock = 0.0
	outdoors.ocean.material_override.set_shader_parameter(&"wake", 0.0)
	Music.set_ambience(&"")
	if head_mark:
		head_mark.position.y = -46.0

func _process(delta: float) -> void:
	if _clock < 0.0:
		return
	_clock += delta
	var t := _clock
	# The boat rides it
	boat.transform = _boat_home * Transform3D(Basis.from_euler(Vector3(sin(t * 0.55) * 0.025, sin(t * 0.13) * 0.02, sin(t * 0.8 + 1.0) * 0.035)), Vector3(0, sin(t * 0.7) * 0.14, 0))
	if _creature:
		return
	var up := smoothstep(RISE, RISE + 9.0, t)
	var under := smoothstep(DIVE, DIVE + 13.0, t)
	island_mark.position.y = 3.5 * up - 105.0 * under * under
	island_mark.rotation.x = -0.16 * under
	island_mark.rotation.z = 0.012 * sin(t * 0.35) * up
	# Up out of the water, round to look, and away
	var look := smoothstep(LOOK, LOOK + 3.5, t) * (1.0 - smoothstep(LOOK + 8.5, LOOK + 13.0, t))
	head_mark.position.y = lerpf(-46.0, 0.0, ease(up, -1.7)) - 90.0 * pow(smoothstep(DIVE - 2.0, DIVE + 8.0, t), 1.6)
	head_mark.rotation.y = lerpf(0.0, -1.15, look)
	head_mark.rotation.x = 0.10 * up - 0.75 * smoothstep(DIVE - 2.0, DIVE + 6.0, t)
	var water: ShaderMaterial = outdoors.ocean.material_override
	var at := head_mark.global_position if t < DIVE else island_mark.global_position
	water.set_shader_parameter(&"wake_at", Vector2(at.x, at.z))
	var first := clampf((t - RISE - 2.0) / 14.0, 0.0, 1.0)
	var last := clampf((t - DIVE - 4.0) / 16.0, 0.0, 1.0)
	water.set_shader_parameter(&"wake", last if last > 0.0 else first)
	water.set_shader_parameter(&"swell", 0.45 + 1.3 * first * (1.0 - first) * 2.0 + 2.2 * last * (1.0 - last) * 2.0)

func rumble_up() -> void:
	EngineSound.play("rise", self, null, 0.0)
	Fx.shake(0.25)
	Settings.rumble(0.4, 0.3, 2.0)

func close_down() -> void:
	_clock = -1.0
