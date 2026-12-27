class_name Overheard extends Node
# What people say to each other while the player is about: `chatter.overheard.<stage>` in script.json, one group after another and
# each of them once a game (flag overheard_<stage>: how many have been heard). Never over a talk, a scene or another voice, and
# whoever is spoken to in the middle of it answers: the group then comes again later. The host's; the other one hears it as well.

## Seconds of peace before each group.
const WAITS: Array[float] = [16.0, 45.0, 30.0]

var stage := &"k1"
## Asked before a group: whether it is the time for it.
var fits := func(_group: int) -> bool: return true

func _ready() -> void:
	if not Coop.guest:
		_run()

func _run() -> void:
	var groups := People.conversations(&"overheard", stage)
	var flag := StringName("overheard_" + stage)
	while int(Game.flag(flag)) < groups.size():
		var i := int(Game.flag(flag))
		var peace := 0.0
		while peace < WAITS[mini(i, WAITS.size() - 1)] or not fits.call(i):
			await get_tree().create_timer(0.5, false).timeout
			if not is_inside_tree():
				return
			peace = peace + 0.5 if _quiet() else minf(peace, WAITS[mini(i, WAITS.size() - 1)] - 4.0)
		if await _say(groups[i]):
			Game.set_flag(flag, i + 1)
		if not is_inside_tree():
			return

func _quiet() -> bool:
	return not Chat.busy() and not Story.in_cutscene and not Story.speaking() and not Game.is_busy() \
			and not get_tree().get_nodes_in_group(&"survivor").any(func(s: Survivor) -> bool: return s.startled)

func _say(lines: Array) -> bool:
	var who := lines.map(func(l: Dictionary) -> Survivor: return People.find(get_tree(), StringName(l.who)))
	if who.has(null):
		return false
	for i in lines.size():
		await get_tree().create_timer(float(lines[i].get("wait", 0.6)), false).timeout
		if not is_inside_tree() or not _quiet():
			return false
		var id := StringName(lines[i].id)
		Story.say_line(lines[i])
		var left := Story.voice_length(id, lines[i].text)
		while left > 0.0:
			await get_tree().process_frame
			if not is_inside_tree():
				return false
			left -= get_process_delta_time()
			if Chat.busy() or Story.in_cutscene or who[i].startled:
				if not Chat.busy() and not Story.in_cutscene:
					Story.hush()
				return false
	return true
