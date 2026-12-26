class_name Meals extends Node
# What Olwen's cooking does for you. One is chosen before leaving and lasts until the end of the next
# level: soup is 10 more health, tea a quicker second dash, toast one more injector.
# Lives under Game, so that it works in every level. Flags: meal, meal_level.

const MENU := {
	&"soup": {title = "Soup", good = "10 extra health for the next level"},
	&"tea": {title = "Strong tea", good = "dash again sooner in the next level"},
	&"toast": {title = "Toast", good = "one more injector, wrapped in a napkin"},
}
const SOUP := 10.0
## How much faster the dash comes back, over the usual rate.
const TEA := 0.7

var _player: Player
var _top_up := -1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	Game.level_started.connect(_on_level)
	# One order for the table: of two, both have it
	Game.flag_changed.connect(func(id: StringName, value: Variant) -> void:
		if Coop.guest and id == &"meal" and str(value) == "toast" and is_instance_valid(_player):
			_pocket(Game.loadout))

static func eaten() -> StringName:
	var meal: Variant = Game.flag(&"meal")
	return StringName(meal) if meal is String or meal is StringName else &""

static func eat(meal: StringName) -> void:
	Game.set_flag(&"meal", String(meal))
	Game.set_flag(&"meal_level", "")
	if meal == &"toast":
		_pocket(Game.loadout)
		if Coop.together():
			_pocket(Coop.people.theirs)

## Over the usual limit if need be: it is in the other pocket.
static func _pocket(of: Loadout) -> void:
	of.injectors += 1
	of.changed.emit()

func _on_level(level: Node) -> void:
	FoodHoist.join(level)
	_player = level.get("player")
	_top_up = -1.0
	var meal := eaten()
	if not meal or not level is Level or (level as Level).get("serves_meals"):
		return
	var id := String((level as Level).level_id)
	var bound := str(Game.flag(&"meal_level")) if Game.flag(&"meal_level") else ""
	if not bound:
		Game.set_flag(&"meal_level", id)
		if meal == &"soup":
			_player.health += SOUP
			Game.loadout.health = _player.health
			_player.health_changed.emit(_player.health)
	elif bound != id:
		Game.set_flag(&"meal", "")
		Game.set_flag(&"meal_level", "")
		_player.health = minf(_player.health, Player.MAX_HEALTH)
		return
	if meal == &"soup" and not _player.healed.is_connected(_on_healed):
		_player.healed.connect(_on_healed)

func _in_force(meal: StringName) -> bool:
	return is_instance_valid(_player) and eaten() == meal and is_instance_valid(Game.level) and str(Game.flag(&"meal_level")) == String(Game.level_id)

## An injector fills to 100 as always; with soup, the last of it goes a little further.
func _on_healed() -> void:
	if _in_force(&"soup"):
		_top_up = 1.15

func _physics_process(delta: float) -> void:
	if _top_up > 0.0:
		_top_up -= delta
		if _top_up <= 0.0 and _in_force(&"soup") and _player.alive and _player.health >= Player.MAX_HEALTH - 0.5:
			_player.health = maxf(_player.health, Player.MAX_HEALTH + SOUP)
			Game.loadout.health = _player.health
			_player.health_changed.emit(_player.health)
	if _in_force(&"tea") and _player.motor.dash_ready > 0.0:
		_player.motor.dash_ready = maxf(_player.motor.dash_ready - delta * TEA, 0.0)
