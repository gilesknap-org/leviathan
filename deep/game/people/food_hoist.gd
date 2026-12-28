class_name FoodHoist extends WayBack
# The hoist between the Workings' yard and the Kettle. Placed in the Workings it goes up and comes
# back to this spot; placed in the Kettle it goes down again. Origin on the floor in front of it, where
# the player will stand; the hoist itself is behind, at +Z.

const UP := "Play/StopHoist"
const FOOT := "Play/CheckOffice"

## At the Kettle end.
@export var returns := false

func _enter_tree() -> void:
	to = &"l2_workings" if returns else &"kettle"
	arrive = FOOT if returns else UP
	# Before the level looks for the place to put the player.
	if not returns and not stop:
		var at := Checkpoint.new()
		at.name = "Stop"
		at.size = Vector3(2.4, 2.4, 2.4)
		at.position = Vector3(0, 1.2, 0)
		var mark := Marker3D.new()
		mark.name = "Return"
		mark.position = Vector3(0, -1.15, 0)
		at.add_child(mark)
		add_child(at)
		stop = Persistent.key(at)
	elif returns:
		stop = UP

func _ready() -> void:
	if verb == "Use":
		verb = "to go back down to the Workings" if returns else "to ride up to the Kettle"
	super()
	# Where it was taken from, when that is not known by name
	if returns and Game.looking.get("level") == String(to) and not Game.level_states.get(String(to), {}).get("items", {}).has(arrive):
		arrive = str(Game.looking.checkpoint)

func use_point() -> Vector3:
	return _point.global_position if _point else to_global(Vector3(0, 1.25, 0.55))

func _build() -> void:
	HoistModel.build(self)

## A level that built its own hoist, an Interactable named KettleHoist, gets it connected. The player
## comes back to the nearest checkpoint.
static func join(level: Node) -> void:
	var hoist := level.find_child("KettleHoist", true, false) as Interactable
	if not hoist or hoist is FoodHoist or not Game.has_level(&"kettle"):
		return
	if hoist.needs_flag:
		Game.set_flag(hoist.needs_flag)
	hoist.takes_all = true
	hoist.in_peace = true
	hoist.locked_text = "Clear the yard first"
	hoist.used.connect(func(player: Player) -> void:
		if not Game.leads_back(&"kettle", UP):
			return
		var near: Checkpoint
		for c: Checkpoint in level.get_tree().get_nodes_in_group(&"checkpoint"):
			if not near or c.global_position.distance_to(hoist.global_position) < near.global_position.distance_to(hoist.global_position):
				near = c
		if not near:
			return
		player.set_control(false)
		Sfx.play(&"lift_loop", hoist.global_position, -2.0)
		Game.go_through(&"kettle", UP, near.save_key()))
