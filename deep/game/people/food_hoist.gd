class_name FoodHoist extends Interactable
# The hoist between the Workings' yard and the Kettle. Placed in the Workings it goes up and comes
# back to this spot; placed in the Kettle it goes down again. Origin on the floor in front of it, where
# the player will stand; the hoist itself is behind, at +Z.

@export var destination := &"kettle"
## At the Kettle end.
@export var returns := false

var _stop: Checkpoint

func _enter_tree() -> void:
	# Before the level looks for the place to put the player.
	if not returns and not _stop:
		_stop = Checkpoint.new()
		_stop.name = "Stop"
		_stop.size = Vector3(2.4, 2.4, 2.4)
		_stop.position = Vector3(0, 1.2, 0)
		var mark := Marker3D.new()
		mark.name = "Return"
		mark.position = Vector3(0, -1.15, 0)
		_stop.add_child(mark)
		add_child(_stop)

func _ready() -> void:
	super()
	if verb == "Use":
		verb = "to go back to your story" if Game.looking else "to go back down to the Workings" if returns else "to ride up to the Kettle"
	hold_time = 0.5
	takes_all = true
	if find_children("*", "MeshInstance3D", true, false).is_empty():
		HoistModel.build(self)

func use_point() -> Vector3:
	return _point.global_position if _point else to_global(Vector3(0, 1.25, 0.55))

func can_use(player: Player) -> bool:
	if returns and not Game.away and not Game.looking or not returns and (Game.looking or not Game.has_level(destination)):
		return false
	return super(player) and not Game.in_combat()

func _use(player: Player) -> void:
	player.set_control(false)
	Sfx.play(&"lift_loop", global_position, -2.0)
	if Game.looking:
		Game.back_to_story()
	elif returns:
		Game.come_back()
	else:
		_stop.activate()
		Game.visit(destination)

## A level that built its own hoist, an Interactable named KettleHoist, gets it connected. The player
## comes back to the nearest checkpoint.
static func join(level: Node) -> void:
	var hoist := level.find_child("KettleHoist", true, false) as Interactable
	if not hoist or hoist is FoodHoist or not Game.has_level(&"kettle"):
		return
	if Game.looking:
		hoist.enabled = false
		return
	if hoist.needs_flag:
		Game.set_flag(hoist.needs_flag)
	hoist.takes_all = true
	hoist.used.connect(func(player: Player) -> void:
		if Game.in_combat() or Game.away:
			return
		var stop: Checkpoint
		for c: Checkpoint in level.get_tree().get_nodes_in_group(&"checkpoint"):
			if not stop or c.global_position.distance_to(hoist.global_position) < stop.global_position.distance_to(hoist.global_position):
				stop = c
		if not stop:
			return
		player.set_control(false)
		Sfx.play(&"lift_loop", hoist.global_position, -2.0)
		stop.activate()
		Game.visit(&"kettle"))
