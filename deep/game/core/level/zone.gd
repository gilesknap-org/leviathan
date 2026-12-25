class_name Zone extends TriggerVolume
# A named place. Entering opens Story's quiet window and sets ambience and music.

@export var title := ""
## Show the title on screen the first time.
@export var announce := true
@export var ambience := &""
## Resting music state here; combat takes over by itself.
@export_enum("silence", "calm", "tense") var music := "calm"
## In-play line to ask for on first entry. Story decides when, and whether, it is said.
@export var direct := &""
@export var objective := ""
@export var set_flag := &""
@export var environment: Environment

func _ready() -> void:
	add_to_group(&"zone")

## Back over the edge into a zone the player never fully left.
func _left(player: Player) -> void:
	var level := Game.level as Level
	if not level or level.zone != self:
		return
	for other: Zone in get_tree().get_nodes_in_group(&"zone"):
		if other != self and other.has_player():
			other._entered(player)
			return

func _entered(_player: Player) -> void:
	var level := Game.level as Level
	if not level or level.zone == self:
		return
	var first := level.enter_zone(self)
	Music.set_state(StringName(music))
	Music.set_ambience(ambience)
	if environment:
		level.blend_environment(environment)
	if not first:
		return
	Story.enter_zone()
	if direct:
		Story.direct(direct)
	if objective:
		Game.set_objective(objective)
	if set_flag:
		Game.set_flag(set_flag)
