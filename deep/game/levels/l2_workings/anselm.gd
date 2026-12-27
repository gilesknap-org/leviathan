class_name Anselm extends Node3D
# A driller who shut himself in behind the props when the skitters came. Clear the store, knock, and he opens; tell him where
# the soup is and he goes, once nobody is watching.

const MODEL := "res://models/people/anselm.glb"
const QUIET := &"l2_store_quiet"
const SAVED := &"saved_anselm"
## For two only: he has opened. The host opens, and the guest learns it from this, even one who comes in later.
const OPENED := &"l2_anselm_open"

## The boarded mouth, from here.
@export var boards := Vector3(0, 0, -4)

var _figure: Node3D
var _planks: Array[MeshInstance3D] = []
var _wall := StaticBody3D.new()
var _knock := Interactable.new()
var _ask := Interactable.new()
var _leaving := false
var _look := 0.0
var _clock := 0.0

func _ready() -> void:
	_figure = owner.find_child("AnselmStandIn", true, false) as Node3D if owner else null
	if ResourceLoader.exists(MODEL):
		if _figure:
			_figure.hide()
		_figure = (load(MODEL) as PackedScene).instantiate()
		add_child(_figure)
		_figure.rotation.y = PI
		Lips.give(_figure, &"anselm")
	if Game.flag(SAVED):
		_go()
		return
	Game.flag_changed.connect(_on_flag)
	if Coop.active and Game.flag(OPENED):
		_ask_him(true)
		return
	_board_up()
	_knock.name = "Knock"              # by name: whoever comes back later has not had the boards, and would count otherwise
	_knock.verb = "Knock"
	_knock.needs_flag = QUIET
	_knock.locked_text = "Somebody is holding their breath in there"
	_knock.once = true
	_knock.position = boards + Vector3(0, 1.2, -0.3)
	add_child(_knock)
	_knock.used.connect(func(_p: Player) -> void: _open())
	_ask_him(false)

func _ask_him(now: bool) -> void:
	_ask.name = "Ask"
	_ask.verb = "Tell Anselm about the Kettle"
	_ask.once = true
	_ask.enabled = now
	_ask.extra_reach = 0.6
	_ask.position = Vector3(0, 1.3, -0.5)
	add_child(_ask)
	_ask.used.connect(func(p: Player) -> void: _thank(p))

func _board_up() -> void:
	var wood := WorldMaterials.find("wood")
	for side: float in [-1.0, 1.0]:         # what the boards are nailed to; first in the list, so last to fall
		var upright := MeshInstance3D.new()
		upright.mesh = Build.block(Vector3(0.16, 2.44, 0.06), 0.01)
		upright.material_override = wood
		upright.position = boards + Vector3(side * 0.95, 1.18, -0.03)
		add_child(upright)
		_planks.append(upright)
	for i in 6:
		var plank := MeshInstance3D.new()
		plank.mesh = Build.block(Vector3(2.7, 0.27, 0.05), 0.01)
		plank.material_override = wood
		plank.position = boards + Vector3(0.08 * sin(i * 2.3), 0.2 + i * 0.39, 0.02 * (i % 2))
		plank.rotation = Vector3(0, 0, deg_to_rad(5.0 * sin(i * 1.7)))
		add_child(plank)
		_planks.append(plank)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.8, 2.5, 0.2)
	shape.shape = box
	_wall.position = boards + Vector3(0, 1.25, 0)
	_wall.add_child(shape)
	add_child(_wall)

func _open() -> void:
	Sfx.play(&"distant_knock", _knock.global_position)
	await get_tree().create_timer(1.1, false).timeout
	var said: Array = Story.script_data.get("chatter", {}).get("anselm", {}).get("found", [[]])
	for entry: Dictionary in said[0]:
		await Story.say_line(entry)
	if Coop.active:
		Game.set_flag(OPENED)
	_fall()

func _on_flag(id: StringName, value: Variant) -> void:
	if not value or not Coop.guest:
		return
	if id == OPENED and is_instance_valid(_wall) and _wall.is_inside_tree():
		_fall()
	elif id == SAVED:
		_ask.enabled = false
		(Game.level.hud as Hud).notice("Anselm is on his way to the Kettle")
		_leaving = true

func _fall() -> void:
	_knock.enabled = false
	_wall.queue_free()
	for i in _planks.size():
		var plank := _planks[_planks.size() - 1 - i]
		Sfx.play(&"land", plank.global_position, -6.0)
		var tween := plank.create_tween().set_parallel()
		tween.tween_property(plank, "position", Vector3(boards.x - 1.0 + 0.1 * i, 0.06 + 0.05 * i, boards.z + 1.3), 0.45).set_ease(Tween.EASE_IN)
		tween.tween_property(plank, "rotation", Vector3(PI * 0.5, 1.4 + 0.1 * sin(i * 3.0), 0), 0.45)
		await get_tree().create_timer(0.22, false).timeout
	_ask.enabled = true

func _thank(player: Player) -> void:
	Game.set_flag(SAVED)
	for gift: Array in [[&"amber", 3], [&"injector", 1], [&"shells", 8], [&"rivets", 24]]:
		var side := Vector3(randf_range(-0.9, 0.9), 0.8, -1.4 - randf() * 0.5)
		Pickup.drop(owner, to_global(side), gift[0], gift[1])
	Sfx.play(&"pickup_amber", player.global_position)
	(Game.level.hud as Hud).notice("Anselm is on his way to the Kettle")
	_leaving = true

func _process(delta: float) -> void:
	_clock += delta
	if _figure and _figure.visible:
		_figure.scale.y = 1.0 + 0.006 * sin(_clock * 1.5)
	if not _leaving:
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.3
	var view := (Game.level.player as Player).view
	var to := _figure.global_position + Vector3.UP - view.global_position
	if to.length() > 7.0 and view.forward().dot(to.normalized()) < 0.4:
		_go()

func _go() -> void:
	_leaving = false
	if _figure:
		_figure.hide()
	set_process(false)
