class_name WayBack extends Interactable
# A way to a level that has been played, or from there on towards the story: see Game.go_through. Origin on the wall, facing
# the player at -Z. It offers nothing while the way is not open.

const VERBS := {&"l1_station": "to go up to Station Nine"}

@export var to := &""
## The checkpoint to stand at over there, and the one here beside it, each by its path in its level.
@export var arrive := ""
@export var stop := ""
## Two can go through together.
var for_two := false

func _ready() -> void:
	super()
	verb = VERBS.get(to, verb)
	hold_time = 0.5
	takes_all = true
	var mark := ObjectiveMarker.new()
	mark.leads_to = to
	mark.active = false
	add_child(mark)
	if find_children("*", "MeshInstance3D", true, false).is_empty():
		_build()

func can_use(player: Player) -> bool:
	return (for_two or not Coop.active) and Game.leads_back(to, arrive) and not Game.in_combat() and super(player)

func _use(player: Player) -> void:
	player.set_control(false)
	Sfx.play(&"lift_loop", global_position, -2.0)
	Game.go_through(to, arrive, stop)

## A call plate with one button.
func _build() -> void:
	Build.part(self, Build.block(Vector3(0.16, 0.26, 0.03), 0.008), WorldMaterials.find("steel_dark"))
	Build.part(self, Build.tube(0.032, 0.032, 0.03, 16), Build.paint("c23a24", 0.0, 0.4, 0.6), Vector3(0, 0, -0.02), Vector3(90, 0, 0))
