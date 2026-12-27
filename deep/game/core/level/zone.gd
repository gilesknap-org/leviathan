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

## Somebody else came here first, so its name is still to be shown.
var unannounced := false

func _ready() -> void:
	add_to_group(&"zone")

## Back over the edge into a zone the player never fully left.
func _left(player: Player) -> void:
	var level := Game.level as Level
	if not level or (level.zone if Coop.mine(player) else level.their_zone) != self:
		return
	for other: Zone in get_tree().get_nodes_in_group(&"zone"):
		if other != self and other.has_player() and (not Coop.active or other.overlaps_body(player)):
			other._entered(player)
			return

func _entered(player: Player) -> void:
	var level := Game.level as Level
	if not level:
		return
	if not Coop.mine(player):
		# The place is the partner's to look at, but what it sets going is for both.
		if Coop.guest or level.their_zone == self:
			return
		level.their_zone = self
		var new_here := level.see_zone(self)
		if new_here:
			unannounced = true
			_reached()
		level.zone_entered.emit(self, new_here)
		return
	if level.zone == self:
		return
	var first := level.enter_zone(self)
	Music.set_state(StringName(music))
	Music.set_ambience(ambience)
	if environment:
		level.blend_environment(environment)
	if not first:
		return
	_reached()

func _reached() -> void:
	Story.enter_zone()
	if direct:
		Story.direct(direct)
	if objective:
		Game.set_objective(objective)
	if set_flag:
		Game.set_flag(set_flag)
