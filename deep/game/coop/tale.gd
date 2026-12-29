class_name CoopTale extends Node
# Where both players are in the story: which level, which flags and objective, what is being said
# or shown, and the saves. The host leads through Game and Story as in a solo game; this follows
# their signals and repeats them on the guest.

const SAVE := "user://save_coop.json"
const CREDITS := "res://ui/credits.tscn"
## Longest wait for the other to load a level. The first time on a slow disk takes most of a minute.
const LOAD_TIME := 120.0
## Alone for this long, the next checkpoint brings back the solo way through.
const ALONE := 30.0
## A scene is told once for certain, and from so long after its beginning or end so often again, for a while: what is told for certain
## can hang for many seconds behind a packet that got lost.
const AGAIN := {after = 0.5, every = 0.25, over = 3.0}

signal readied
## Guest, in the lobby: which game the host has there to go on with.
signal offered

## The chapter that game is in, by its title; empty when there is none.
var offer := ""

## Counts level loads; a message about an earlier one is dropped.
var epoch := 0
## True on the host while it plays out what the partner read.
var for_partner := false
## True on the guest while an objective from the host is taken over.
var giving_objective := false

var _solo_save := ""
var _here_now := false
## Host: the level has come as far as gather(), and hears what happens in it from the next moment on. Nobody is let in before.
var _open := false
var _met := false
## Host: the guest has all it was told on its arrival.
var _knows := false
## The host's level is running, or was as this one came.
var _goes := false
var _next := {}
var _copy := {}
var _alone := 0.0
var _heart := 0.0
var _layered := false
## Host: the running level was laid out for two, also while one of them carries on alone in it.
var _for_two := false
## The level's own script is listening. What the guest is told before that waits for it.
var _begun := false
## Guest: what changed too early, flag -> value, and who heard it even so.
var _early := {}
var _heard: Array[Callable] = []
var _alone_now := false
var _scene := &""
var _over := &""
var _over_at := 0
## Guest: this very moment the host's word begins a scene.
var showing := false
## Host: how many scenes there have been; guest: the last of them it has begun. And for how long it is so.
var _shown := 0
var _since := 0.0
var _word := 0.0
var _holding := 0.0
var _their_hold := false
var _said_hold := false
var _done := false
var _their_done := false
## The last chapter there is for two is over, and the card that says so is up.
var _resting := false
## On the way from there to the page where a game is chosen, or on it.
var _home := false

func _ready() -> void:
	Game.entering.connect(_on_entering)
	Game.level_started.connect(_on_started)
	Game.flag_changed.connect(_on_flag)
	Game.objective_changed.connect(_on_objective)
	Game.difficulty_changed.connect(_on_difficulty)
	Game.toast.connect(_on_toast)
	Game.secret_found.connect(_on_secret)
	Game.log_opened.connect(_on_log)
	Game.saved.connect(_on_saved)
	Game.checkpoint_reached.connect(_on_checkpoint)
	Game.leaving_for.connect(_on_leaving_for)
	Story.line_started.connect(_on_line)
	Story.line_cut.connect(_on_cut)
	Story.cutscene_started.connect(_on_scene)
	Story.cutscene_finished.connect(_on_scene_over)
	Coop.partner_joined.connect(_on_joined)
	Coop.partner_left.connect(_on_left)
	Coop.link.lost.connect(_on_lost)

## This machine is in the level that `at` counts.
func here(at: int) -> bool:
	return at == epoch and _here_now and is_instance_valid(Game.level)

## The level's own script has begun to listen.
func begun() -> bool:
	return _begun

## Both are in it and the host has said how things stand.
func settled() -> bool:
	return _here_now and _met

func _leads() -> bool:
	return Coop.active and not Coop.guest

func _talks() -> bool:
	return _leads() and settled() and Coop.link.other != 0

# ---- saves -------------------------------------------------------------

## The co-op game has its own save, and only the host writes it.
func use_coop_save() -> void:
	if _solo_save.is_empty():
		_solo_save = SaveFile.path
		SaveFile.path = SAVE

func use_solo_save() -> void:
	if _solo_save:
		SaveFile.path = _solo_save
		_solo_save = ""

func stop() -> void:
	_next = {}
	_copy = {}
	_met = false
	_here_now = false
	_scene = &""
	_resting = false
	_home = false
	use_solo_save()

## Host: what a level looks like now, for the guest to load.
func _snapshot(fresh: bool) -> Dictionary:
	var out := Game.snapshot()
	var id := String(Game.level_id)
	var now: Dictionary = out.level_states.get(id, {})
	if not fresh and is_instance_valid(Game.level):
		now = (Game.level as Level).save_state()
	# The others too: whether a way back leads to a place depends on what was reached there
	out.level_states.merge({id: now, "coop": Coop.people.theirs_saved()}, true)
	# Not the story's place, but the one they are going to
	out.merge({checkpoint = Game.checkpoint_id, looking = Game.looking, crossing = Game.crossing}, true)
	return out

## Host: this save as the guest would carry on from it, with the two loadouts changed over.
func _swapped(save: Dictionary) -> Dictionary:
	var mine: Dictionary = save.loadout
	# Asked for only if need be: it puts back what the partner had before both went down
	save.loadout = save.level_states.coop if save.level_states.has("coop") else Coop.people.theirs_saved()
	save.level_states["coop"] = mine
	_meals_over(save)
	# And in each chapter as it began, for going back to it. What only one had there was for both
	for start: Dictionary in save.level_starts.values():
		if start.get("other"):
			mine = start.get("loadout", {})
			start.loadout = start.other
			start.other = mine
		_meals_over(start)
	return save

## In a save from before each had their own meal, the one there is was for both.
static func _meals_over(of: Dictionary) -> void:
	var flags: Dictionary = of.get("flags", {})
	if flags.get("own_meals", false):
		Meals.change_over(flags)

## Every save, not only those at a checkpoint: a level that has just begun has none yet.
func _on_saved() -> void:
	if _talks():
		_send_copy(Game.snapshot())

## Packed, as on a visit one goes with every single thing that is found, and it holds every level they have been in.
func _send_copy(save: Dictionary) -> void:
	_saved.rpc_id(Coop.link.other, var_to_bytes(_swapped(save)).compress(FileAccess.COMPRESSION_GZIP))

## Host: for a guest who has just come in, what was saved here before. A level not yet saved will be in a moment.
func _catch_up() -> void:
	var save := SaveFile.read()
	if save.level != str(Game.looking.get("level", Game.level_id)):
		return
	save.clues = Game.clues
	_send_copy(save)

func _on_checkpoint() -> void:
	if not _leads():
		return
	if _talks():
		_checkpoint.rpc_id(Coop.link.other)
	# On a visit no solo way is needed, and the save would take them away from it. While the level is still coming up it cannot be
	# laid out anew: the next checkpoint does it
	elif Coop.paired and _alone > ALONE and not needs_two() and not Coop.cleared() and not Game.is_busy():
		go_alone()

@rpc("authority", "call_remote", "reliable")
func _saved(packed: PackedByteArray) -> void:
	var copy: Dictionary = bytes_to_var(packed.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP))
	# Saved after the last chapter there is for two: alone from there, its end would not come again
	if copy.get("waiting", false):
		return
	_copy = copy
	# One of them may have been said while this machine could not hear it.
	Game.clues = (copy.get("clues", []) as Array).duplicate(true)

@rpc("authority", "call_remote", "reliable")
func _checkpoint() -> void:
	Sfx.play(&"checkpoint")
	Game.checkpoint_reached.emit()

## Host: carry on without the partner, with the solo way through the level.
func go_alone() -> void:
	Coop.paired = false
	if _layered:
		_alone_now = true
		Game.continue_game()
	else:
		Game.toast.emit("Carrying on alone", &"")

## Host: the other has been gone for good, and the one who is left stands in this room and needs it opened. Never from afar:
## a room that opens may save the game there.
func stranded(room: AABB) -> bool:
	if not Coop.active or not Coop.host or Coop.together() or _alone <= ALONE or Game.is_busy():
		return false
	var level := Game.level as Level
	return level and is_instance_valid(level.player) and room.has_point(level.player.global_position)

## The running level is laid out differently for one and for two.
func is_layered() -> bool:
	return _layered

func layered() -> void:
	_layered = true

## A level in group `two_only` cannot be played alone at all.
func needs_two() -> bool:
	return is_instance_valid(Game.level) and Game.level.is_in_group(&"two_only")

## Guest: the host has gone. Take the last checkpoint and go on as a solo game would.
func can_carry_on() -> bool:
	return not _copy.is_empty() and not needs_two()

## Returns false, with nothing lost, when the save could not be written.
func carry_on() -> bool:
	Coop.link.close()
	use_coop_save()
	if not SaveFile.write(SaveFile.upgrade(_copy)):
		use_solo_save()
		return false
	Coop.paired = false
	Game.continue_game()
	return true

## Carrying on alone would write over a two-player game hosted on this machine.
func would_replace() -> bool:
	return FileAccess.file_exists(SAVE) or FileAccess.file_exists(SAVE + ".bak")

## Guest: the host is gone. Offer to go on alone.
func _on_lost(_text: String) -> void:
	while Game.is_busy():
		await get_tree().process_frame
	Coop.link.close()
	var level := Game.level as Level
	if not level or not is_instance_valid(level.hud):
		return
	_show(level, "res://coop/ui/lost_screen.gd")

## In place of whatever menu is open.
func _show(level: Level, path: String, args := {}) -> void:
	if level.hud._open:
		level.hud._open.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	if is_instance_valid(level) and level.is_inside_tree():
		level.hud.open_screen(path, args)

# ---- levels ------------------------------------------------------------

## Host, in the lobby: the chapter of the game that can be carried on, or nothing.
func tell_offer(id: StringName) -> void:
	if _leads() and Coop.link.other:
		_offer.rpc_id(Coop.link.other, String(id))

@rpc("authority", "call_remote", "reliable")
func _offer(id: String) -> void:
	offer = Game.title_of(StringName(id))
	offered.emit()

func _on_joined() -> void:
	_alone = 0.0
	offer = ""
	# Whoever carried on alone did it in the level as it stands. It is for two again, or the one who comes would build another
	if _leads() and _for_two and not _layered:
		Coop.paired = true
	if _leads() and not _home and (is_instance_valid(Game.level) or Game.is_busy()):
		_send_level(Game.is_busy() and not _here_now)

func _on_left() -> void:
	_met = false
	_knows = false
	_wants_in = -1
	_their_done = false
	_their_hold = false
	if not Coop.guest and is_instance_valid(Game.level):
		_say_they_left()

func _say_they_left() -> void:
	# Notices do not show in a scene or while loading.
	while Story.in_cutscene or Game.is_busy():
		await get_tree().process_frame
	if not _leads() or Coop.link.other:
		return
	if needs_two():
		_wait_for_two()
		return
	Game.toast.emit("%s left the game" % Coop.partner_name(), &"")
	if Coop.paired and _layered and not Coop.cleared():
		Game.toast.emit("Solo routes open at a checkpoint if %s stays away" % Coop.partner_name(), &"")

## Host, alone in a level for two: say so, and offer to wait or to leave. Not over a death: the retry comes back here.
func _wait_for_two() -> void:
	while Game.is_busy():
		await get_tree().process_frame
	await get_tree().process_frame
	var level := Game.level as Level
	if not _leads() or Coop.link.other or not level or level.finished or not level.player.alive:
		return
	_show(level, "res://coop/ui/alone_screen.gd")

func _on_entering(_id: StringName) -> void:
	if not Coop.active:
		return
	_here_now = false
	_open = false
	_met = false
	_knows = false
	_goes = false
	_done = false
	_their_done = false
	_resting = false
	_home = false
	_scene = &""
	_over = &""
	_layered = false
	_begun = false
	_early = {}
	if Coop.guest:
		_shown = 0
		return
	epoch += 1
	if Coop.link.other:
		Coop.paired = true
	_for_two = Coop.paired
	Coop.people.recall()
	if Coop.link.other:
		_send_level(true)

func _send_level(fresh: bool) -> void:
	_go.rpc_id(Coop.link.other, epoch, String(Game.level_id), _snapshot(fresh), Coop.paired, not fresh)

@rpc("authority", "call_remote", "reliable")
func _go(at: int, id: String, snapshot: Dictionary, paired: bool, late: bool) -> void:
	if not ResourceLoader.exists(Game.level_path(StringName(id))):
		return
	_next = {epoch = at, id = id, snapshot = snapshot, paired = paired, late = late}

## Guest: load what the host is loading, once whatever is loading here has finished.
func _follow() -> void:
	var to := _next
	_next = {}
	var data := SaveFile.upgrade(to.snapshot)
	var theirs: Dictionary = data.level_states.get("coop", {})
	data.level_states.erase("coop")
	Game.restore(data)
	Game.looking = to.snapshot.looking
	Game.crossing = to.snapshot.crossing
	Game.loadout = Loadout.from_dict(theirs)
	epoch = to.epoch
	Coop.paired = to.paired
	Coop.people.late = to.late
	Game.enter_level(StringName(to.id))

func _on_started(level: Level) -> void:
	if not Coop.active:
		return
	_here_now = true
	# The level before may have begun after this one was asked for: a save loaded during its opening
	_begun = false
	level.began.connect(_on_begun)
	level.ended.connect(_on_ended)
	Coop.world.enter(level)
	Coop.foes.enter(level)
	Coop.people.enter(level)
	level.hud._root.add_child(CoopHud.new())
	if Coop.guest:
		_say_arrived()
	elif not Coop.link.other and needs_two():
		_wait_for_two()
	if _alone_now:
		_alone_now = false
		while Game.is_busy():
			await get_tree().process_frame
		Game.toast.emit("Carrying on alone. Solo routes are open.", &"")

## Guest: the level's script came to listen after the host had said how things stand. It hears now what it missed, in the same order.
func _on_begun() -> void:
	_begun = true
	if not Coop.guest:
		return
	Coop.world.begin_showing()
	# What it hears late may be over with the host by now. A scene of its own would hold somebody who has just come back
	Coop.telling = false
	for c: Dictionary in Game.flag_changed.get_connections():
		if c.callable not in _heard:
			for id: StringName in _early:
				c.callable.call(id, _early[id])
	Coop.world.end_showing()
	_early = {}
	_heard = []
	Coop.world.catch_up()

var _wants_in := -1

@rpc("any_peer", "call_remote", "reliable")
func _arrived(at: int) -> void:
	if not Coop.link.heard() or Coop.guest or at != epoch or not Coop.link.allow(&"arrived", 2):
		return
	_wants_in = at
	if _here_now and _open:
		_let_in()

## Guest: here, and the line fit for what comes next.
func _say_arrived() -> void:
	var at := epoch
	await Coop.link.steady()
	if at == epoch and _here_now and Coop.active and Coop.link.other:
		_arrived.rpc_id(1, at)

func _let_in() -> void:
	var at := epoch
	var who := Coop.link.other
	await Coop.link.steady()
	# Meanwhile either may have gone, or somebody have been let in
	if at == epoch and at == _wants_in and who and who == Coop.link.other and here(at):
		_welcome()

func _welcome() -> void:
	_wants_in = -1
	_met = true
	var level := Game.level as Level
	Coop.people.arrive(level)
	_begin.rpc_id(Coop.link.other, epoch, Game.flags, Game.objective, Coop.people.spot_for_partner())
	_on_difficulty()
	_catch_up()
	Coop.world.greet()
	Coop.foes.greet()
	_beat()
	if Story.in_cutscene and _scene:
		_play_scene.rpc_id(Coop.link.other, epoch, _shown, _scene, false)
	elif level.finished:
		# Back when all is over: only the last pages are left.
		_on_ended()
		if _resting:
			_rest.rpc_id(Coop.link.other, epoch)
	_told.rpc_id(Coop.link.other, epoch)
	if _goes:
		_go_on.rpc_id(Coop.link.other, epoch)
	readied.emit()

## Guest: everything said on its arrival has come. The host's level begins only then, or its first scene would run without the guest;
## and the guest's only after the host's, or what is done here would come before anything there listens.
@rpc("authority", "call_remote", "reliable")
func _told(at: int) -> void:
	if at == epoch:
		_heard_all.rpc_id(1, at)

@rpc("any_peer", "call_remote", "reliable")
func _heard_all(at: int) -> void:
	if Coop.link.heard() and not Coop.guest and at == epoch and _met:
		_knows = true

@rpc("authority", "call_remote", "reliable")
func _go_on(at: int) -> void:
	if at == epoch:
		_goes = true

## Still waiting for the other before the level begins.
func _awaits() -> bool:
	return Coop.active and Coop.link.other != 0 and not (settled() and (_goes if Coop.guest else _knows))

@rpc("authority", "call_remote", "reliable")
func _begin(at: int, flags: Dictionary, objective: String, spot: Transform3D) -> void:
	if at != epoch or not is_instance_valid(Game.level):
		return
	_met = true
	Coop.telling = true
	for id: String in flags:
		Game.set_flag(StringName(id), flags[id])
	Coop.telling = false
	_take_objective(objective)
	Coop.people.arrive(Game.level as Level)
	if Coop.people.late:
		(Game.level as Level).player.place(spot)
	readied.emit()

## Both begin together. Until then the world stands still for whoever is there first: the level's own script listens only from its
## _start() on, and a lever thrown before that would stay up and count for nothing.
func gather() -> void:
	var level := Game.level as Level
	var left := LOAD_TIME
	_open = true
	if _leads() and _wants_in == epoch:
		_let_in()
	var holds := _awaits()
	if holds:
		level.player.set_control(false)
		# The way to the pause menu, and the word that the other one is coming
		level.hud.process_mode = Node.PROCESS_MODE_ALWAYS
	while _awaits() and left > 0.0 and is_instance_valid(level):
		# Not under the black: the first picture of everything is drawn there
		if holds and not Game.is_busy():
			get_tree().paused = true
		left -= get_process_delta_time()
		await get_tree().process_frame
	if _leads() and is_instance_valid(level):
		_goes = true
		_since = 0.0
		if _talks():
			_go_on.rpc_id(Coop.link.other, epoch)
	if holds and is_instance_valid(level):
		level.hud.process_mode = Node.PROCESS_MODE_INHERIT
		# A guest may be let in by the opening scene
		if not Story.in_cutscene and not level.finished:
			level.player.set_control(true)
		# Under the black it was never held. A menu that is open goes on holding it for whoever is left alone
		if not Game.is_busy():
			get_tree().paused = level.hud._open != null and not Coop.together()

func _on_leaving_for(path: String) -> void:
	if path == CREDITS and _leads() and Coop.link.other:
		_credits.rpc_id(Coop.link.other)

@rpc("authority", "call_remote", "reliable")
func _credits() -> void:
	Game.to_scene(CREDITS)

func _on_ended() -> void:
	if _talks():
		_finished.rpc_id(Coop.link.other, epoch, Game.completed, Game.stats.kills, Game.stats.deaths)

@rpc("authority", "call_remote", "reliable")
func _finished(at: int, completed: Dictionary, kills: int, deaths: int) -> void:
	if not here(at):
		return
	var level := Game.level as Level
	level.finished = true
	Game.completed = completed
	Game.stats.kills = kills
	Game.stats.deaths = deaths
	level.player.set_control(false)
	level.hud.show_summary(level)

## Someone has read the summary. Both must have, or the other must have dawdled.
func may_move_on() -> bool:
	if not Coop.link.other:
		return true
	if not _done:
		_done = true
		Game.toast.emit("Waiting for %s" % Coop.partner_name(), &"")
		_done_here.rpc_id(Coop.link.other, epoch)
		get_tree().create_timer(25.0).timeout.connect(_move_on.bind(epoch, true))
	_move_on(epoch, false)
	return false

@rpc("any_peer", "call_remote", "reliable")
func _done_here(at: int) -> void:
	if Coop.link.heard() and here(at) and (Game.level as Level).finished:
		_their_done = true
		_move_on(at, false)
		if not _done:
			Game.toast.emit("%s is ready to go on" % Coop.partner_name(), &"")

func _move_on(at: int, anyway: bool) -> void:
	if _leads() and at == epoch and here(at) and not _resting and not Game.is_busy() and (_done and _their_done or anyway):
		Game.next_level()

## Host: there is no more for two yet. Say so to both, and wait here for this one to have read it.
func rest(saved: bool) -> void:
	_resting = true
	if Coop.link.other:
		_rest.rpc_id(Coop.link.other, epoch)
	_show(Game.level as Level, "res://coop/ui/rest_screen.gd", {} if saved else {trouble = Game.SAVE_FAILED})

@rpc("authority", "call_remote", "reliable")
func _rest(at: int) -> void:
	if here(at):
		_show(Game.level as Level, "res://coop/ui/rest_screen.gd")

## Host: both go back to where a game is chosen, still joined.
func go_home() -> void:
	if Game.is_busy():
		return
	if Coop.link.other:
		_go_home.rpc_id(Coop.link.other)
	_leave_level()

@rpc("authority", "call_remote", "reliable")
func _go_home() -> void:
	while Game.is_busy():
		await get_tree().process_frame
	if Coop.active and is_instance_valid(Game.level):
		_leave_level()

func _leave_level() -> void:
	_home = true
	_resting = false
	_here_now = false
	_met = false
	_next = {}
	_copy = {}
	Coop.paired = true
	Game.to_scene(Game.TITLE_SCENE)

# ---- flags, objective, notices -----------------------------------------

func _on_flag(id: StringName, value: Variant) -> void:
	if Coop.guest and _here_now and not _begun:
		if _early.is_empty():
			_heard = []
			for c: Dictionary in Game.flag_changed.get_connections():
				_heard.append(c.callable)
		_early[id] = value
	if _talks():
		_flag.rpc_id(Coop.link.other, epoch, id, value)

@rpc("authority", "call_remote", "reliable")
func _flag(at: int, id: StringName, value: Variant) -> void:
	if at == epoch:
		Coop.world.begin_showing()
		Game.set_flag(id, value)
		Coop.world.end_showing()

func _on_objective(text: String) -> void:
	if _talks():
		_objective.rpc_id(Coop.link.other, epoch, text)

@rpc("authority", "call_remote", "reliable")
func _objective(at: int, text: String) -> void:
	if at == epoch:
		_take_objective(text)

func _take_objective(text: String) -> void:
	giving_objective = true
	Game.set_objective(text)
	giving_objective = false

## The host may choose another in the pause menu, also while the guest is still loading.
func _on_difficulty() -> void:
	if _talks():
		_difficulty.rpc_id(Coop.link.other, Game.difficulty)

@rpc("authority", "call_remote", "reliable")
func _difficulty(now: int) -> void:
	Game.difficulty = now
	if _copy:
		_copy.difficulty = now

func _on_toast(text: String, icon: StringName) -> void:
	if _talks() and not text.contains(Coop.partner_name()):
		_toast.rpc_id(Coop.link.other, text, icon)

@rpc("authority", "call_remote", "reliable")
func _toast(text: String, icon: StringName) -> void:
	Game.toast.emit(text, icon)

## Host: whoever stands in a way out is told on their own screen that the other one is missing.
func ask_to_wait(who: Player) -> void:
	if Coop.mine(who):
		Game.toast.emit(Coop.wait_for_them(), &"")
	elif _talks():
		_toast.rpc_id(Coop.link.other, "Wait for " + Coop.name_of((Game.level as Level).player), &"")

## Guest: a score at one of the games that each plays on their own machine.
func post(game: StringName, value: int) -> void:
	if settled():
		_post.rpc_id(1, epoch, game, value)

@rpc("any_peer", "call_remote", "reliable")
func _post(at: int, game: StringName, value: int) -> void:
	if not Coop.link.heard() or Coop.guest or not here(at) or not Coop.link.allow(&"post", 5):
		return
	var most: int = {&"darts": 180, &"dominoes": maxi(Scores.best(&"dominoes"), 0) + 1}.get(game, -1)
	if value >= 0 and value <= most:
		Scores.post(game, value)

func _on_secret(title: String, found: int, total: int) -> void:
	if _talks():
		_secret.rpc_id(Coop.link.other, title, found, total)

@rpc("authority", "call_remote", "reliable")
func _secret(title: String, found: int, total: int) -> void:
	Sfx.play(&"secret")
	Game.secret_found.emit(title, found, total)

func _on_log(id: StringName, title: String, text: String) -> void:
	if _talks():
		_log.rpc_id(Coop.link.other, id, title, text, for_partner)

@rpc("authority", "call_remote", "reliable")
func _log(id: StringName, title: String, text: String, yours: bool) -> void:
	for_partner = not yours
	Game.log_opened.emit(id, title, text)
	for_partner = false

# ---- speech and scenes -------------------------------------------------

func _on_line(id: StringName) -> void:
	if _talks() and not Story.in_cutscene:
		_line.rpc_id(Coop.link.other, epoch, id, Story.playing_recording() == id)

@rpc("authority", "call_remote", "reliable")
func _line(at: int, id: StringName, recorded: bool) -> void:
	if not here(at) or Story.in_cutscene:
		return
	Coop.telling = true
	if recorded:
		Story.recording(id)
	else:
		Story._say(id, Story.find_line(id))
	Coop.telling = false

func _on_cut() -> void:
	if _talks() and not Story.in_cutscene:
		_cut.rpc_id(Coop.link.other, epoch)

@rpc("authority", "call_remote", "reliable")
func _cut(at: int) -> void:
	if here(at) and not Story.in_cutscene:
		Story.hush()

func _on_scene(id: StringName) -> void:
	_scene = id
	_over = &""
	_since = 0.0
	if _leads():
		_shown += 1
	_their_hold = false
	if Coop.active:
		Coop.people.stand_up()
	if _talks():
		_play_scene.rpc_id(Coop.link.other, epoch, _shown, id, Story.passing)

@rpc("authority", "call_remote", "reliable")
func _play_scene(at: int, count: int, id: StringName, seen: bool) -> void:
	if not here(at) or Story.in_cutscene or count <= _shown:
		return
	# Back in the middle of it: whoever is in it stands there only once the level has begun. It is told again in a moment
	if not _begun and id != (Game.level as Level).intro_cutscene:
		return
	_shown = count
	Coop.telling = true
	showing = true
	Story.cutscene(id, seen)
	showing = false
	Coop.telling = false

func _on_scene_over(id: StringName) -> void:
	_scene = &""
	_over = id
	_over_at = Time.get_ticks_msec()
	_since = 0.0
	if _talks():
		_end_scene.rpc_id(Coop.link.other, epoch, _shown)

@rpc("authority", "call_remote", "reliable")
func _end_scene(at: int, count: int) -> void:
	if at == epoch and Story.in_cutscene and count == _shown:
		Story.end_cutscene()

## What plays now, or that nothing does, and that the level has begun. It gets lost at times, but never hangs: the next one comes at once.
func _say_scene(delta: float) -> void:
	_since += delta
	_word -= delta
	if _goes and _since > AGAIN.after and (_scene or _since < AGAIN.over) and _word <= 0.0:
		_word = AGAIN.every
		_scene_now.rpc_id(Coop.link.other, epoch, _shown, _scene)

@rpc("authority", "call_remote", "unreliable")
func _scene_now(at: int, count: int, id: StringName) -> void:
	if not here(at) or not _met or count < _shown:
		return
	_goes = true
	# The count of one that is over and never came is not taken: it comes yet, and leaves everything where it belongs
	if Story.in_cutscene and (not id or count > _shown):
		Story.end_cutscene()
	if id:
		_play_scene(at, count, id, false)

## On the guest, a level script that asks for a scene waits for the host's. It may just have ended; what ended long ago was an earlier
## showing: some are shown twice.
func scene(id: StringName) -> void:
	var left := 3.0
	while left > 0.0 and _scene != id and not (_over == id and Time.get_ticks_msec() - _over_at < 5000):
		left -= get_process_delta_time()
		await get_tree().process_frame
	while _scene == id and Story.in_cutscene:
		await get_tree().process_frame

func may_skip() -> bool:
	_holding = 0.25
	return _leads() and (_their_hold or not Coop.link.other)

## The partner is holding the button and waiting for this one.
func partner_skips() -> bool:
	return _their_hold and Coop.link.other != 0

func skip_hint() -> String:
	if not Coop.link.other:
		return Coop.SKIP
	if _their_hold:
		return "%s is waiting to skip. Hold {interact} to agree" % Coop.partner_name()
	if _holding > 0.0:
		return "Waiting for %s to hold {interact} too" % Coop.partner_name()
	return "Both players must hold {interact} to skip"

@rpc("any_peer", "call_remote", "reliable")
func _hold(on: bool) -> void:
	if Coop.link.heard():
		_their_hold = on

# ---- time --------------------------------------------------------------

func _process(delta: float) -> void:
	if _next and not Game.is_busy():
		_follow()
	_holding = maxf(_holding - delta, 0.0)
	if (_holding > 0.0) != _said_hold and Coop.link.other:
		_said_hold = _holding > 0.0
		_hold.rpc_id(Coop.link.other, _said_hold)
	if not Coop.link.other:
		_alone += delta
	if _talks():
		_say_scene(delta)
		_heart -= delta
		if _heart <= 0.0:
			_heart = 1.0
			_beat()

## The world's own rhythm: tide, breath, thump and wind are all counted from these.
func _beat() -> void:
	if not is_instance_valid(Game.level):
		return                               # the credits
	var world: WorldFx = WorldFx.current
	var winds := []
	for wind in Game.level.find_children("*", "Area3D", true, false):
		if wind is WindVolume:
			winds.append([CoopWorld.path_of(wind), wind._clock, wind.active])
	_pulse.rpc_id(Coop.link.other, epoch, Coop.link.clock(), world.time if world else 0.0, world.since if world else 0.0,
		world.beating if world else true, Game.seconds, winds)

@rpc("authority", "call_remote", "reliable")
func _pulse(at: int, sent: float, time: float, since: float, beating: bool, seconds: float, winds: Array) -> void:
	if not here(at):
		return
	var late := maxf(Coop.link.clock() - sent, 0.0)
	Game.seconds = seconds + late
	var world: WorldFx = WorldFx.current
	if world:
		if absf(world.time - time - late) > 0.03:
			world.time = time + late
		world.beating = beating
		if absf(world.since - since - late) > 0.05 and since + late < world.interval - 0.1:
			world.since = since + late
	for w: Array in winds:
		var wind := CoopWorld.node_at(w[0]) as WindVolume
		if wind:
			wind._clock = w[1] + late
			wind.active = w[2]
