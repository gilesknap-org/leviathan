class_name WayBack extends Interactable
# A way to a level that has been played, or from there on towards the story: see Game.go_through. Origin on the wall, facing
# the player at -Z. It offers nothing while the way is not open.

const VERBS := {
	&"l1_station": "to go up to Station Nine",
	&"topside": "to climb back up to Topside",
	&"l4_fever": "to go back into the Fever",
	&"garden": "to go back to the Garden",
}

@export var to := &""
## The checkpoint to stand at over there, and the one here beside it, each by its path in its level.
@export var arrive := ""
@export var stop := ""
## Shut for good once this is set.
@export var until_flag := &""
@export var sound := &"lift_loop"
## There is something to be seen here already.
@export var bare := false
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
	if not bare and find_children("*", "MeshInstance3D", true, false).is_empty():
		_build()

func can_use(player: Player) -> bool:
	return not (until_flag and Game.flag(until_flag)) and (for_two or not Coop.active) and Game.leads_back(to, arrive) and not Game.in_combat() and super(player)

func _use(player: Player) -> void:
	player.set_control(false)
	if sound:
		Sfx.play(sound, global_position, -2.0)
	Game.go_through(to, arrive, stop)

## A call plate with one button.
func _build() -> void:
	Build.part(self, Build.block(Vector3(0.16, 0.26, 0.03), 0.008), WorldMaterials.find("steel_dark"))
	Build.part(self, Build.tube(0.032, 0.032, 0.03, 16), Build.paint("c23a24", 0.0, 0.4, 0.6), Vector3(0, 0, -0.02), Vector3(90, 0, 0))
