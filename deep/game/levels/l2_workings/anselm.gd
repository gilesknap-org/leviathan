class_name Anselm extends Node3D
# A driller who shut himself in behind the props when the skitters came. Clear the store, knock, and he opens. The first press
# hears who he is, the second tells him where the soup is; he knits on, and goes once nobody is watching: of two, neither.

const QUIET := &"l2_store_quiet"
const SAVED := &"saved_anselm"
## He has opened. Of two the host opens, and the guest learns it from this, even one who comes in later.
const OPENED := &"l2_anselm_open"

## The boarded mouth, from here.
@export var boards := Vector3(0, 0, -4)
## The ground under his boots, from here. His seat is 0.46 above that.
@export var feet := 0.0

var _figure: Survivor
var _planks: Array[Node3D] = []
var _sign: Node3D
var _wall := StaticBody3D.new()
var _knock := Interactable.new()
var _ask := Interactable.new()
var _down := false                 # the boards
var _leaving := false
var _gone := false
var _look := 0.0

func _ready() -> void:
	var stand_in := owner.find_child("AnselmStandIn", true, false) as Node3D if owner else null
	if stand_in:
		stand_in.hide()
	_sign = owner.find_child("AnselmSign", true, false) as Node3D if owner else null
	_figure = (load("res://people/anselm.tscn") as PackedScene).instantiate()
	_figure.name = "Himself"
	_figure.position.y = feet
	_figure.seated = true              # and knits
	_figure.can_talk = false
	_figure.stage = &"store"
	add_child(_figure)
	_figure.talk_point.position = Vector3(0, 1.3 - feet, -0.5)
	_figure.talk_point.in_peace = true
	add_to_group(&"persistent")
	if Game.flag(SAVED) and not Coop.guest:
		_go()
		return
	_ask_him()
	Game.flag_changed.connect(_on_flag)
	# Told, but still on his crate: a guest who comes in then sees him there until the host says otherwise
	if Game.flag(OPENED) or Coop.active and Game.flag(SAVED):
		_down = true
		_sign.hide()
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

func _ask_him() -> void:
	_ask.name = "Ask"
	_ask.verb = "Tell Anselm about the Kettle"
	_ask.once = true
	_ask.enabled = false
	_ask.in_peace = true
	_ask.extra_reach = 0.8
	_ask.position = Vector3(0, 1.3, -0.5)
	add_child(_ask)
	_ask.used.connect(func(p: Player) -> void: _tell(p))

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
	var middle := Build.joint(self, "SignPivot")      # the sign's own origin is the level's
	middle.global_position = _sign.global_transform * (_sign as MeshInstance3D).get_aabb().get_center()
	_sign.reparent(middle)
	_planks.append(middle)                            # nailed on last, so it is the first to go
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
	Game.set_flag(OPENED)
	_fall()

func _on_flag(id: StringName, value: Variant) -> void:
	if value and Coop.guest and id == OPENED and is_instance_valid(_wall) and _wall.is_inside_tree():
		_fall()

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
	_down = true

## His things come with his answer, or at once when that is cut short.
func _tell(player: Player) -> void:
	if Game.flag(SAVED):
		return                         # both have pressed at once
	Game.set_flag(SAVED)
	_figure.stage = &"told"
	var chat := Chat.start(_figure, player, People.conversations(&"anselm", &"tell")[0])
	while is_instance_valid(chat) and chat.speaker != _figure:
		await get_tree().process_frame
	for gift: Array in [[&"amber", 3], [&"injector", 1], [&"shells", 8], [&"rivets", 24]]:
		var side := Vector3(randf_range(-0.9, 0.9), 0.8, -1.4 - randf() * 0.5)
		Pickup.drop(owner, to_global(side), gift[0], gift[1])
	Sfx.play(&"pickup_amber", _figure.talk_point.global_position)      # whoever told him may have left the game
	_leaving = true

func _process(delta: float) -> void:
	var chat := Chat.current if Chat.busy() and Chat.current.partner == _figure else null
	_figure.gaze = null
	if chat or _figure.speaking():
		var who: Player = chat.player if chat and is_instance_valid(chat.player) else Coop.nearest(_figure.global_position)
		_figure.gaze = who.eye_position() + Vector3.UP * 0.7      # a look is reckoned from standing eyes; he sits, bent over his knitting
	if Coop.guest:
		return                         # what can be pressed comes from the host
	if chat and Game.in_combat():
		chat.stop()
		if not Game.flag(SAVED):
			Game.set_flag(&"chat_anselm_store", 0)      # from the beginning, when it is quiet again
		return
	var more := _figure.left_to_say() > 0
	_figure.talk_point.enabled = _down and (more or chat != null)
	_ask.enabled = _down and not more and not chat and not Game.flag(SAVED)
	_look -= delta
	if not _leaving or chat or _look > 0.0:
		return
	_look = 0.3
	for eyes in Coop.watchers(get_viewport().get_camera_3d()):
		var to := _figure.global_position + Vector3.UP - eyes.global_position
		if to.length() < 7.0 or (-eyes.global_basis.z).dot(to.normalized()) > 0.4:
			return
	Coop.tell(self, &"gone")

func coop_told(_what: StringName, _value: Variant) -> void:
	(Game.level.hud as Hud).notice("Anselm is on his way to the Kettle")
	_go()

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return _gone

func load_state(value: Variant) -> void:
	if value:
		_go()

## For the tests: whether somebody bumps into him.
func in_the_way() -> bool:
	var at := _figure.global_position + Vector3.UP * 1.2
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at - global_basis.z, at + global_basis.z, Layers.WORLD))
	return hit and _figure.is_ancestor_of(hit.collider)

func _go() -> void:
	_gone = true
	if _planks.is_empty():
		_sign.hide()
	_ask.enabled = false
	_figure.talk_point.enabled = false
	_figure.hide()
	_figure.process_mode = Node.PROCESS_MODE_DISABLED
	set_process(false)
