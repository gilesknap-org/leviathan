extends Node
# Two players on a home network. Autoload `Coop`. In a solo game nothing here runs, and every
# question below has its solo answer, so level and puzzle code needs no "if co-op".
# How to use it, by example: deep/docs/COOP_API.md.

signal partner_joined
signal partner_left
## The session began or ended.
signal changed
## Someone pointed at something, or made a gesture: &"wave" &"wait" &"now" &"five".
signal pointed(player: Player, at: Vector3)
signal gestured(player: Player, what: StringName)

const SKIP := "Hold {interact} to skip"

## A two-player session is on, whether or not the partner is here at this moment.
var active := false
## This machine is the second one. The host decides; this one asks and shows.
var guest := false
## True where the world is decided: in solo and on the host.
var host: bool:
	get: return not guest
## Which layer the running level was loaded with: `coop_only` (true) or `solo_only` (false).
var paired := false
## True while this machine carries out what the host said.
var telling := false

## Story chapters to offer before they are marked `pair` in Game.LEVELS: for tests.
var trying: Array[StringName] = []

var link := CoopLink.new()
var world := CoopWorld.new()
var foes := CoopFoes.new()
var people := CoopPeople.new()
var tale := CoopTale.new()
var echo := CoopEcho.new()
var signs := CoopSigns.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Before anything in a level, so that what arrived is in place when the level's own tick runs.
	process_physics_priority = -10
	for part: Array in [[link, "Link"], [world, "World"], [foes, "Foes"], [people, "People"], [tale, "Tale"], [echo, "Echo"], [signs, "Signs"]]:
		part[0].name = part[1]
		add_child(part[0])
	_run(false)

func _run(on: bool) -> void:
	for part in get_children():
		part.set_process(on)
		part.set_physics_process(on)
	link.set_process(true)

# ---- who ---------------------------------------------------------------

## Everyone in the level, Marlow first, in the same order on both machines. One in a solo game.
func players() -> Array[Player]:
	var out: Array[Player] = []
	var level := Game.level as Level
	if not level or not is_instance_valid(level.player):
		return out
	out.append(level.player)
	if is_instance_valid(people.partner):
		out.insert(0 if guest else 1, people.partner)
	return out

## Whoever of those still standing is nearest to this place. Alone, always the player.
func nearest(at: Vector3) -> Player:
	var best: Player
	for p in players():
		if p.alive and (not best or at.distance_to(p.global_position) < at.distance_to(best.global_position)):
			best = p
	return best if best else (Game.level as Level).player

## The other one, or null.
func partner_of(player: Player) -> Player:
	for p in players():
		if p != player:
			return p
	return null

## Whether this machine's own person moves this player.
func mine(player: Node) -> bool:
	return player is Player and not player is CoopPartner

## 0 for Marlow, 1 for Moss.
func number(player: Node) -> int:
	return int(guest == mine(player)) if active else 0

## What this player carries. The host knows it of both.
func supplies(player: Node) -> Loadout:
	return people.theirs if player is CoopPartner else Game.loadout

func name_of(player: Node) -> String:
	return "Moss" if number(player) else "Marlow"

func partner_name() -> String:
	return "Marlow" if guest else "Moss"

## The partner is connected and has loaded the level.
func together() -> bool:
	return active and link.other != 0 and is_instance_valid(people.partner)

## Everyone in the level is on their feet. Alone, whether the player is.
func all_up() -> bool:
	return players().all(func(p: Player) -> bool: return p.alive)

## For what the story does next: a partner who is down has not lost, so it waits until they are helped up. False when it is
## over for them: then nothing should follow. Alone it answers at once.
func until_up() -> bool:
	while together() and not all_up():
		await get_tree().create_timer(0.25, false).timeout
	return all_up()

## Everyone is on their feet and near enough to leave from here. Alone nobody is asked to come.
func gathered(at: Vector3, reach := 5.0) -> bool:
	return not together() or players().all(func(p: Player) -> bool: return p.alive and p.global_position.distance_to(at) < reach)

## What a way out says until then.
func wait_for_them() -> String:
	return "Wait for " + partner_name()

## What two may play: every story chapter marked safe for two. The course made for two comes first when it is tried.
func chapters() -> Array[Dictionary]:
	var out: Array[Dictionary] = Game.LEVELS.filter(func(l: Dictionary) -> bool: return l.pair or l.id in trying)
	if Game.COURSE.id in trying:
		out.push_front(Game.COURSE)
	return out

## The story goes on after the last chapter that two may play.
func more_to_come() -> bool:
	return chapters()[-1] != Game.LEVELS[-1]

# ---- things in the level -----------------------------------------------

## Something the player here did to `node`, for the host to decide. Runs
## `node.coop_asked(player, what, value)` on the host (at once in solo). `value` is plain data.
## `often` is for steering and the like, many times a second, where only the newest matters.
func ask(node: Node, what: StringName, value: Variant = null, often := false) -> void:
	if guest:
		world.ask(node, what, value, often)
	elif is_instance_valid(Game.level) and Game.level.player:
		node.coop_asked(Game.level.player, what, value)

## The host's word: runs `node.coop_told(what, value)` on both machines. For moments, such as a
## spark or a slam; anything that lasts belongs in save_state(). Ignored on the guest.
func tell(node: Node, what: StringName, value: Variant = null, often := false) -> void:
	if guest:
		return
	if active:
		world.tell(node, what, value, often)
	node.coop_told(what, value)

## First line of take_hit() on anything that can be hurt. True when the host has been asked
## instead and there is nothing more to do here.
func relay(node: Node, hit: Hit, how := &"hit") -> bool:
	if not guest or telling:
		return false
	people.pass_on(node, hit, how)
	return true

## Seconds on a clock both machines share. For rhythms, counts and anything that swings.
func clock() -> float:
	return link.clock() if active else Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)

## The running level is behind them, and they are only back to look in. What takes two there was done then, or was not in the way of
## the one who came through alone: it stands done.
func cleared() -> bool:
	return not Game.looking.is_empty()

# ---- hooks called by the game ------------------------------------------

## From Level, before its children wake: take out what belongs to the other mode.
func prepare(level: Level) -> void:
	var unwanted := &"solo_only" if active and paired else &"coop_only"
	for node in level.find_children("*", "", true, false):
		if not is_instance_valid(node):
			continue
		if node.is_in_group(unwanted):
			node.free()
			tale.layered()
		elif node.is_in_group(&"coop_only") or node.is_in_group(&"solo_only"):
			tale.layered()
	if unwanted == &"solo_only":
		_walk_as_two(level)

## Where one player has a stair and two have none, two have a walking map of their own: nobody goes up on air.
func _walk_as_two(level: Level) -> void:
	var region := level.get_node_or_null(^"Navigation") as NavigationRegion3D
	if not region or not region.navigation_mesh:
		return
	var path := region.navigation_mesh.resource_path.get_base_dir().path_join("nav_two.res")
	if path.is_absolute_path() and ResourceLoader.exists(path):
		region.navigation_mesh = load(path)

## The player this machine moves.
func new_player() -> Player:
	return CoopPlayer.new() if active else Player.new()

## Wait until both have loaded the level.
func gather() -> void:
	if active:
		await tale.gather()

## The enemies of one wave, more and more varied when two are playing.
func wave(ids: Array[StringName], zone: EncounterZone) -> Array[StringName]:
	return CoopScaling.wave(ids, zone) if together() else ids

## Every pair of eyes that new arrivals had better stay out of. `mine_` is this machine's camera.
func watchers(mine_: Camera3D) -> Array[Camera3D]:
	var out: Array[Camera3D] = []
	if mine_:
		out.append(mine_)
	if together():
		out.append(people.partner.eyes)
	return out

## Share something found, or give it to whoever took it. See CoopPeople.share().
func share(what: Pickup, taker: Player) -> bool:
	return people.share(what, taker)

## The partner stands at a workbench: open the screen on their machine instead of here.
func bench_is_theirs(who: Player) -> bool:
	if mine(who):
		return false
	people.open_bench()
	return true

## Whether a skipped cutscene may end: both must be holding the button.
func may_skip() -> bool:
	return tale.may_skip() if active else true

## What a cutscene says about skipping it, and whether the partner is waiting for an answer.
func skip_hint() -> String:
	return tale.skip_hint() if active else SKIP

func partner_skips() -> bool:
	return active and tale.partner_skips()

## Whether to leave the finished level: when both are ready.
func may_move_on() -> bool:
	return tale.may_move_on() if active else true

## End the session and go back to being a solo game. Safe to call at any time.
func leave() -> void:
	if active or link.state != CoopLink.OFF:
		link.close()
	tale.stop()

## Open a co-op game on this machine. Returns "" or what went wrong. Then start or continue one.
func open_game(port := CoopLink.PORT) -> String:
	leave()
	var wrong := link.host(port)
	if wrong.is_empty():
		tale.use_coop_save()
		_begin(false)
		Game.open_what_waited()
	return wrong

## Join the game at an address. link.connected or link.failed follows.
func join(address: String) -> String:
	leave()
	return link.join(address)

func _begin(as_guest: bool) -> void:
	active = true
	guest = as_guest
	paired = true
	_run(true)
	changed.emit()

func _end() -> void:
	if not active:
		return
	people._send_away()
	active = false
	guest = false
	paired = false
	telling = false
	_run(false)
	changed.emit()
