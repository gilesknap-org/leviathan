extends "res://levels/l4_fever/test/pair_descent.gd"
# The last of the bore for two who come back there with next to nothing: 18 rivets in all, no shells, no injector, little health in the
# save. Both fall once on purpose, and from then on what counts is what a death leaves everyone. How often do both fall before they are through?
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l4_fever/test/pair_poor.gd delay=40 loss=2 most=1200 rooms=poor[+swap][+seed3][+trace]

const LAST := "BoreSave2"
const FIGHT := 20

var _fell := false

func play(args: PackedStringArray) -> void:
	Game.checkpoint_reached.connect(func() -> void:
		if host and not _fell and Game.checkpoint_id.get_file() == LAST:
			_take_away())
	await super(PackedStringArray([args[0], args[1], args[2] + "+calm+from19+to21"]))
	_good(_fell, "they did come back with next to nothing")
	_say("TRIES: both fell %s after the time on purpose" % [retries_in])

## The save as it would be for two who used everything up on the way.
func _take_away() -> void:
	var save := SaveFile.read()
	for things: Dictionary in [save.loadout, save.level_states.get("coop", {})]:
		if not things:
			continue
		things.health = 20.0
		things.injectors = 0
		things.loaded.rivet_gun = 7
		things.loaded.breacher = 0
		things.reserve.rivets = 11
		things.reserve.shells = 0
	# The save may fall between two waves. Here it is what comes after that fight that counts
	save.level_states.l4_fever.items["Play/Bore2"] = true
	_good(save.level_states.has("coop") and SaveFile.write(save), "the save holds next to nothing for either")

func _whole_step(i: int) -> void:
	if i < FIGHT or _fell:
		await super(i)
		return
	_bot.set_physics_process(true)
	await _walk(Vector3(-5.2, -4.1, -149.6), "the last save", 1.6)
	_good(await _ticks_until(func() -> bool: return Game.checkpoint_id.get_file() == LAST or not host, 60.0), "the last save is made")
	await _meet("both fall")
	_fell = true
	calm = false
	_player.invulnerable = false
	helping = true
	Coop.people.hurting = true
	_player.health = 20.0
	_player.take_hit(Hit.make(500.0, &"claw", _player, _player.global_position, Vector3.FORWARD))
	Coop.people.hurting = false
	while not dead:
		await get_tree().physics_frame

func _again() -> bool:
	var on_purpose := _fell and retries == 0
	if not await super():
		return false
	var floor_ := Game.retry_floor()
	var things := Game.loadout
	var rivets: int = things.loaded.get(&"rivet_gun", 0) + things.reserve.get(&"rivets", 0)
	_say("   comes back with %d health, %d injectors, %d rivets, %d shells" % [_player.health, things.injectors, rivets, things.loaded.get(&"breacher", 0) + things.reserve.get(&"shells", 0)])
	if on_purpose:
		_good(is_equal_approx(_player.health, floor_.health) and things.injectors == floor_.injectors and rivets == floor_.rivets, "with the least there is, and no more")
		retries_in.clear()
	return true
