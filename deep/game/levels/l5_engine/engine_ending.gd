class_name EngineEnding extends Node3D
# Aboard the Nellie at sunset. Marks Mark_<who> hold the people; their models are used when they exist, a shape in a blanket until then.
# The island lifts its head, looks back once, and dives. Times are seconds from the start of cs_ending.

const PEOPLE := ["olwen", "kit", "lamb", "dobbs", "anselm", "tully", "marlow"]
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
var _boat_home := Transform3D.IDENTITY
var _thanked := false
var _sung := false

func _ready() -> void:
	Story.line_started.connect(_on_line)
	for id: String in PEOPLE:
		_seat(id)
	if ResourceLoader.exists("res://models/setpieces/creature.glb"):
		_creature = (load("res://models/setpieces/creature.glb") as PackedScene).instantiate()
		island_mark.add_child(_creature)
	if not _creature:
		if ResourceLoader.exists("res://models/setpieces/island.glb"):
			_island = (load("res://models/setpieces/island.glb") as PackedScene).instantiate()
			island_mark.add_child(_island)
		else:
			_take("IslandStand", island_mark)
		_take("HeadStand", head_mark)
		_island = island_mark
		_head = head_mark
	if ResourceLoader.exists("res://models/setpieces/nellie.glb"):
		boat.add_child((load("res://models/setpieces/nellie.glb") as PackedScene).instantiate())
		var own := Game.level.find_child("NellieStand", true, false) as Node3D
		if own:
			own.hide()
	else:
		_take("NellieStand", boat)
	_take("NellieBench", boat)
	_boat_home = boat.transform
	if not Game.level.get(&"viewing"):
		hide()

func _take(id: String, to: Node3D) -> void:
	var own := Game.level.find_child(id, true, false) as Node3D
	if own:
		own.reparent.call_deferred(to, true)

func _seat(id: String) -> void:
	var mark := find_child("Mark_" + id, true, false) as Node3D
	if not mark:
		return
	var path := "res://models/people/%s.glb" % id
	if not ResourceLoader.exists(path):
		_take("Shape_" + id, boat)
		return
	var who := (load(path) as PackedScene).instantiate()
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
	var stand := Game.level.find_child("Shape_" + id, true, false) as Node3D
	if stand:
		stand.hide()

## Called by a cue as the cutscene starts.
func begin() -> void:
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

## Her last phrase, once, and never before the line that says what it means.
func song() -> void:
	if not _thanked or _sung:
		return
	_sung = true
	EngineSound.play("goodbye", self, null, -2.0)

func _on_line(id: StringName) -> void:
	if id == &"end_07":
		_thanked = true
		song()

func close_down() -> void:
	_clock = -1.0
