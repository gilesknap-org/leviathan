class_name Meals extends Node
# What Olwen's cooking does for you. One is chosen before leaving and lasts until the end of the next
# level: soup is 10 more health, tea a quicker second dash, toast one more injector.
# Lives under Game, so that it works in every level. Of two, each has their own. Flags: meal, meal_level, and for
# Moss the same ones with _moss after them; see whose().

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

## A flag that each player has of their own. `who` is Coop.number(): 0 for whoever plays alone.
static func whose(flag: StringName, who: int) -> StringName:
	return StringName(flag + "_moss") if who else flag

static func eaten(who := 0) -> StringName:
	var meal: Variant = Game.flag(whose(&"meal", who))
	return StringName(meal) if meal is String or meal is StringName else &""

## On the host, for either.
static func eat(meal: StringName, player: Player) -> void:
	var who := Coop.number(player)
	Game.set_flag(whose(&"meal", who), String(meal))
	Game.set_flag(whose(&"meal_level", who), "")
	if meal == &"toast":
		pocket(Coop.supplies(player))
	if who and Coop.host:
		Coop.people.theirs_saved()		# for the save that follows

## Over the usual limit if need be: it is in the other pocket.
static func pocket(of: Loadout) -> void:
	of.injectors += 1
	of.changed.emit()

## How many injectors over the usual limit somebody may have by now: one from each table they have eaten at.
static func pockets(who: int) -> int:
	return Game.flags.keys().filter(func(id: String) -> bool: return id.begins_with("ate_k") and id.ends_with("_moss") == bool(who)).size()

## Host: until the end of 2026 the two had one order between them. A game saved then goes on with that: it was Moss's as well.
static func share_out() -> void:
	if Game.flag(&"own_meals"):
		return
	for id: String in Game.flags.keys():
		if id in ["meal", "meal_level"] or id.begins_with("ate_k"):
			Game.set_flag(whose(StringName(id), 1), Game.flags[id])
	Game.set_flag(&"own_meals")

## The same flags for a game that Moss carries on alone, as whoever plays alone.
static func change_over(flags: Dictionary) -> void:
	var ones := {}
	for id: String in flags:
		if id.begins_with("meal") or id.begins_with("ate_k"):
			ones[id.trim_suffix("_moss")] = true
	for one: String in ones:
		var was := [flags.get(one), flags.get(one + "_moss")]
		for i in 2:
			var id: String = [one + "_moss", one][i]
			if was[i] == null:
				flags.erase(id)
			else:
				flags[id] = was[i]

func _on_level(level: Node) -> void:
	FoodHoist.join(level)
	_player = level.get("player")
	_top_up = -1.0
	if Game.looking or not level is Level or (level as Level).get("serves_meals"):
		return
	var id := String((level as Level).level_id)
	var me := Coop.number(_player)
	for who in 2:
		var meal := eaten(who)
		if not meal:
			continue
		var level_flag := whose(&"meal_level", who)
		var bound := str(Game.flag(level_flag)) if Game.flag(level_flag) else ""
		# Whoever is away has it in what the host keeps for them
		if not bound:
			Game.set_flag(level_flag, id)
			# Whatever the meal before gave ended with its level
			var more := SOUP if meal == &"soup" else 0.0
			_health(who == me, more, Player.MAX_HEALTH + more)
		elif bound != id:
			Game.set_flag(whose(&"meal", who), "")
			Game.set_flag(level_flag, "")
			_health(who == me, 0.0, Player.MAX_HEALTH)
			continue
		if who == me and meal == &"soup" and not _player.healed.is_connected(_on_healed):
			_player.healed.connect(_on_healed)

func _health(mine: bool, more: float, most: float) -> void:
	if mine:
		_player.health = minf(_player.health + more, most)
		Game.loadout.health = _player.health
		_player.health_changed.emit(_player.health)
	elif Coop.active and Coop.host:
		Coop.people.theirs.health = minf(Coop.people.theirs.health + more, most)
		Coop.people.theirs_saved()

func _in_force(meal: StringName) -> bool:
	return is_instance_valid(_player) and eaten(Coop.number(_player)) == meal and is_instance_valid(Game.level) and str(Game.flag(whose(&"meal_level", Coop.number(_player)))) == String(Game.level_id)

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
