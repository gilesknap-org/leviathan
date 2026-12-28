extends Node
# Two-player parts that one process can check: who is let in, what is accepted from the other
# machine, smoothing, the size of fights, and solo levels without the co-op layer. Playing
# together is checked by coop/tests/pair.gd.

## Next to the one this run looks for games on, so that two runs never share it.
static var game_port := CoopLan.port + 1

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func run() -> Array[String]:
	_addresses()
	_plain()
	_track()
	_waves()
	_fights()
	_offered()
	await _solo()
	await _door()
	await _no_reply()
	await _beside()
	_words()
	_meals()
	_entrances()
	_failed_write()
	return bad

## Where a player coming in under way is put: beside the other, never through a wall or over an edge.
func _beside() -> void:
	var place := Node3D.new()
	place.position = Vector3(0, 900, 0)
	add_child(place)
	var slab := func(size: Vector3, at: Vector3) -> void:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
		body.collision_layer = Layers.WORLD
		body.position = at
		body.add_child(shape)
		place.add_child(body)
	slab.call(Vector3(10, 1, 10), Vector3(0, -0.5, 0))
	slab.call(Vector3(0.1, 3, 1), Vector3(1.0, 1.5, 0))
	for i in 3:
		await get_tree().physics_frame
	for one: Array in [[Vector3(-3, 0, 0), Vector3(1.2, 0, 0), "a step to the right on open floor"], [Vector3.ZERO, Vector3(-1.2, 0, 0), "to the left of a wall"],
			[Vector3(4.6, 0, 0), Vector3(-1.2, 0, 0), "not over an edge"], [Vector3(30, 0, 0), Vector3.ZERO, "the same spot where nothing fits"]]:
		var at: Vector3 = place.position + one[0]
		var got := CoopPeople.beside(place.get_world_3d().direct_space_state, Transform3D(Basis.IDENTITY, at)).origin - at
		check(got.distance_to(one[1]) < 0.05, "beside: %s, not %s" % [one[2], got])
	place.queue_free()

func _words() -> void:
	check(CoopScreen.waiting([]).contains("No address found"), "without a network the pause menu says so")
	check(CoopScreen.waiting(["10.0.0.4", "10.0.0.5"]).contains("10.0.0.4 or 10.0.0.5"), "and otherwise gives the addresses")
	check(Coop.skip_hint() == Coop.SKIP and not Coop.partner_skips(), "alone, a scene is skipped as it always was")
	var solo := CoopScreen.exit_warning()
	check(not solo.contains("Moss") and not solo.contains("Marlow"), "alone, leaving mentions nobody else")
	for text: String in ["…"]:
		check(Look.font(&"SemiBold").has_char(text.unicode_at(0)), "the font has %s" % text)

## Carrying on alone when the disk will not take the save.
func _failed_write() -> void:
	var was := CoopTale.SAVE
	var kept := FileAccess.get_file_as_string(was) if FileAccess.file_exists(was) else ""
	var solo := SaveFile.path
	# A folder where the temporary file should go: writing fails.
	DirAccess.make_dir_absolute(was + ".tmp")
	Coop.tale._copy = {level = "l1_station"}
	check(not Coop.tale.carry_on(), "a failed write is noticed")
	check(SaveFile.path == solo and not Game.is_busy(), "and nothing has changed")
	check((FileAccess.get_file_as_string(was) if FileAccess.file_exists(was) else "") == kept, "the save that was there still is")
	DirAccess.remove_absolute(was + ".tmp")
	Coop.tale._copy = {}

func _addresses() -> void:
	for text: String in ["192.168.1.20", " 10.0.0.4 ", "nellie-pc", "192.168.1.20:3000", "localhost"]:
		check(not CoopLan.parse(text, 5).is_empty(), "'%s' is an address" % text)
	for text: String in ["", "192.168.1", "192.168.1.999", "10.0.0.4:99999", "10.0.0.4:x", "a b", "http://x", "../etc", "$(x)"]:
		check(CoopLan.parse(text, 5).is_empty(), "'%s' is no address" % text)
	check(CoopLan.parse("10.0.0.4:3000", 5) == {host = "10.0.0.4", port = 3000}, "the port is read")
	for ip: String in ["192.168.0.3", "10.1.2.3", "172.16.0.1", "172.31.9.9", "127.0.0.1", "::ffff:192.168.0.3", "fe80::1"]:
		check(CoopLan.is_home(ip), "%s is at home" % ip)
	for ip: String in ["8.8.8.8", "172.32.0.1", "192.169.0.1", "::ffff:8.8.8.8", "2001:db8::1", ""]:
		check(not CoopLan.is_home(ip), "%s is not at home" % ip)
	var cards := [{name = "cni0", friendly = "cni0", addresses = ["10.42.1.1", "fe80::1"]}, {name = "docker0", friendly = "docker0", addresses = ["172.17.0.1"]},
		{name = "7", friendly = "vEthernet (WSL)", addresses = ["192.168.90.1"]}, {name = "lo", friendly = "lo", addresses = ["127.0.0.1"]},
		{name = "eno2", friendly = "eno2", addresses = ["10.0.0.7"]}, {name = "wlxc04a", friendly = "wlxc04a", addresses = ["192.168.1.20"]}]
	check(CoopLan.likely(cards) == (["192.168.1.20", "10.0.0.7", "192.168.90.1", "10.42.1.1", "172.17.0.1"] as Array[String]),
		"real network cards come before containers: %s" % [CoopLan.likely(cards)])
	var bag := Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 0}, reserve = {rivets = 0, shells = 0}})
	check(Arsenal.spent(bag), "nothing left to shoot")
	bag.reserve[&"rivets"] = 3
	check(not Arsenal.spent(bag), "rivets in the pocket")
	var other := CoopPartner.new()
	check(Coop.supplies(other) == Coop.people.theirs and Coop.supplies(null) == Game.loadout, "each player's supplies are their own")
	other.free()
	check(Coop.join("8.8.8.8") != "", "an address outside is refused")
	check(not Coop.active and Coop.link.state == CoopLink.OFF, "and nothing is left open")

## A game saved while the two had one order between them, and one that Moss carries on alone.
func _meals() -> void:
	var was := Game.flags
	Game.flags = {ate_k1 = true, meal = "tea", meal_level = "heights"}
	Meals.share_out()
	check(Meals.eaten(0) == &"tea" and Meals.eaten(1) == &"tea" and Game.flag(&"ate_k1_moss") and Game.flag(&"meal_level_moss") == "heights", "what one order was for both is not for both: %s" % Game.flags)
	Game.flags["ate_k2"] = true
	Meals.share_out()
	check(not Game.flag(&"ate_k2_moss"), "Marlow's own meal is given to Moss as well")
	Game.flags.meal = "soup"
	Meals.change_over(Game.flags)
	check(Meals.eaten(0) == &"tea" and Meals.eaten(1) == &"soup" and not Game.flag(&"ate_k2") and Game.flag(&"ate_k2_moss"), "Moss carries on with Marlow's meal: %s" % Game.flags)
	Game.flags = was

## Moss carries on alone and goes back to an earlier chapter: what they had as it began is theirs again, not Marlow's.
func _entrances() -> void:
	var save := {loadout = {injectors = 1}, flags = {own_meals = true, meal = "soup"}, level_states = {coop = {injectors = 2}}, level_starts = {
		heights = {loadout = {injectors = 3}, other = {injectors = 0}, flags = {own_meals = true, meal = "tea", meal_level = "heights", ate_k1 = true, meal_moss = "toast"}},
		l1_station = {loadout = {injectors = 2}, other = {}, flags = {meal = "soup"}}, kettle = {step = 1}}}
	Coop.tale._swapped(save)
	check(save.loadout.injectors == 2 and save.level_states.coop.injectors == 1, "Moss does not carry on with their own things")
	var start: Dictionary = save.level_starts.heights
	check(start.loadout.injectors == 0 and start.other.injectors == 3, "an earlier chapter begins with Marlow's things for Moss: %s" % start)
	check(start.flags.get("meal") == "toast" and start.flags.get("meal_moss") == "tea" and start.flags.get("ate_k1_moss") and not start.flags.has("ate_k1"), "or with Marlow's meal: %s" % start.flags)
	start = save.level_starts.l1_station
	check(start.loadout.injectors == 2 and not start.other and start.flags == {meal = "soup"}, "what one had alone was for both, and stays so: %s" % start)

func _plain() -> void:
	var node := Node.new()
	for value: Variant in [null, 3, "x", Vector3.ONE, [1, [2, {a = 3}]], PackedFloat32Array([1.0])]:
		check(CoopLink.plain(value), "%s may cross" % [value])
	for value: Variant in [node, NAN, Vector3(INF, 0, 0), [1, [node]], {a = node}, [[[[[[[1]]]]]]], "x".repeat(5000), Callable(node, &"free"), range(600)]:
		check(not CoopLink.plain(value), "%s may not cross" % [str(value).left(30)])
	node.free()
	check(not CoopEcho._fits(&"burst", [&"nonsense", Vector3.ZERO, Vector3.UP, 1.0]), "an unknown effect is dropped")
	check(not CoopEcho._fits(&"gibs", [Vector3.ZERO, Vector3.UP, 9000, false, 1.0]), "nine thousand gibs are dropped")

func _track() -> void:
	var track := CoopTrack.new()
	track.add(1.0, Vector3.ZERO)
	track.add(1.1, Vector3(1, 0, 0))
	check(track.sample(1.05).origin.is_equal_approx(Vector3(0.5, 0, 0)), "halfway in time is halfway there")
	var guess := track.sample(1.15).origin.x
	check(guess > 1.1 and guess < 2.1, "a guess ahead is a short one")
	track.add(1.2, Vector3(1, 0, 1))
	check(track.sample(1.15).origin.is_equal_approx(Vector3(guess, 0, 0)), "being wrong about it is not a jump")
	track.add(1.15, Vector3(9, 9, 9))
	for i in 4:
		track.add(1.4 + i * 0.2, Vector3(1, 0, 1))
	for i in 36:
		track.sample(1.25 + i / 60.0)
	check(track.sample(1.85).origin.distance_to(Vector3(1, 0, 1)) < 0.05, "and is soon forgotten, as is what came too late")
	track.add(2.1, Vector3(50, 0, 0))
	check(track.sample(2.05).origin.x == 50.0 and track.jumped, "a leap is not drawn out")
	for frozen: float in [0.2, 0.5, 0.7]:
		var most := _freeze(frozen)
		check(most < 25.0, "after %.1f s of standing still, what runs is caught up with, not leapt after (%.1f m/s)" % [frozen, most])
	var sleeper := CoopTrack.new()
	sleeper.add(1.0, Vector3.ZERO)
	sleeper.add(2.0, Vector3(0.3, 0, 0))
	check(sleeper.sample(1.9).origin == Vector3.ZERO, "what lay still until now did not creep")
	sleeper.add(3602.0, Vector3(0.6, 0, 0))
	check(sleeper.marks.size() < 6, "an hour without a word is one step, not %d" % sleeper.marks.size())
	check(sleeper.sample(3601.9).origin.x < 0.301, "and it did not creep then either")

## The highest speed seen of something running at 8 m/s, back and forth, when this machine stands
## still for a moment and all the messages of that time come in a frame after it wakes.
func _freeze(length: float) -> float:
	var track := CoopTrack.new()
	var where := func(t: float) -> Vector3: return Vector3(absf(fposmod(t * 8.0, 20.0) - 10.0), 0, 0)
	var said := 0.9
	var most := 0.0
	var was := Vector3.INF
	var now := 1.0
	var before := 1.0
	for tick in 240:
		now += 1.0 / 60.0 + (length if tick == 100 else 0.0)
		if tick != 100:
			while said < now - 0.02:
				track.add(said, where.call(said))
				said += 0.05
		var at := track.sample(now - 0.1).origin
		if tick > 10:
			most = maxf(most, at.distance_to(was) / maxf(now - before, 1.0 / 60.0) if not track.jumped else INF)
		was = at
		before = now
	return most

func _waves() -> void:
	var ids: Array[StringName] = [&"skitter", &"skitter", &"skitter", &"skitter"]
	var more := CoopScaling.wave(ids, null)
	check(more.size() == 6 and more.any(func(id: StringName) -> bool: return id != &"skitter"), "four become six, of more kinds: %s" % [more])
	var alone: Array[StringName] = [&"warden"]
	check(CoopScaling.wave(alone, null) == alone, "a warden stays the only one")
	check(Coop.wave(ids, null) == ids, "one player meets what the level says")

## The guest hears of a fight that a flag began as "running", in the words of a save. That is not yet won.
func _fights() -> void:
	var zone := EncounterZone.new()
	var won := [0]
	zone.completed.connect(func() -> void: won[0] += 1)
	Coop.world.show(zone, "running")
	check(not zone.done and won[0] == 0, "a fight under way counts as won for the guest")
	Coop.world.show(zone, true)
	check(zone.done and won[0] == 1, "a fight won is not won for the guest")
	zone.free()

## What two are offered, before and after the story is theirs from its beginning.
func _offered() -> void:
	var names := func() -> Array: return Coop.chapters().map(func(entry: Dictionary) -> StringName: return entry.id)
	check(names.call()[0] == &"l1_station" and &"induction" not in names.call(), "the story does not begin at Station Nine: %s" % [names.call()])
	Coop.trying = [&"induction"]
	check(names.call().slice(0, 2) == [&"induction", &"l1_station"], "the course cannot be tried: %s" % [names.call()])
	Coop.trying = []

func _solo() -> void:
	var level := Level.new()
	for group: StringName in [&"coop_only", &"solo_only"]:
		var node := Node3D.new()
		node.name = String(group)
		node.add_to_group(group)
		node.add_child(Node3D.new())
		level.add_child(node)
	Coop.prepare(level)
	check(level.get_node_or_null("coop_only") == null and level.get_node_or_null("solo_only") != null, "alone, only the solo layer is there")
	level.free()
	check(Coop.may_skip() and Coop.may_move_on(), "alone, nobody is waited for")
	check(not Coop.relay(self, Hit.make(1.0, &"rivet", null, Vector3.ZERO, Vector3.UP)), "alone, hits land here")
	check(SaveFile.path == "user://save.json", "alone, the solo save is used")
	await get_tree().process_frame

# ---- who is let in -----------------------------------------------------

## A bare connection, as somebody else's program might make.
class Caller:
	var api := SceneMultiplayer.new()
	var peer := ENetMultiplayerPeer.new()
	var answer := {}
	var inside := false
	var over := false

	func _init(port: int, says: PackedByteArray) -> void:
		peer.create_client("127.0.0.1", port)
		api.auth_callback = func(_id: int, bytes: PackedByteArray) -> void:
			answer = JSON.parse_string(bytes.get_string_from_utf8())
			if answer.ok:
				api.complete_auth(1)
		api.peer_authenticating.connect(func(_id: int) -> void: api.send_auth(1, says))
		api.connected_to_server.connect(func() -> void: inside = true)
		api.server_disconnected.connect(func() -> void: over = true)
		api.peer_authentication_failed.connect(func(_id: int) -> void: over = true)
		api.multiplayer_peer = peer

	func close() -> void:
		peer.close()

func _call(says: Variant, wait := 0.5) -> Caller:
	var bytes: PackedByteArray = says if says is PackedByteArray else JSON.stringify(says).to_utf8_buffer()
	var caller := Caller.new(game_port, bytes)
	var until := Time.get_ticks_msec() + wait * 1000
	while Time.get_ticks_msec() < until and not caller.inside:
		caller.api.poll()
		await get_tree().process_frame
	return caller

func _door() -> void:
	var state := [Game.level_id, SaveFile.path]
	check(Coop.open_game(game_port) == "", "a game can be opened")
	check(SaveFile.path != "user://save.json", "with a save of its own")
	await _seek()
	var me := {protocol = CoopLink.PROTOCOL, build = CoopBuild.id(), token = "a".repeat(32)}
	var wrong := await _call(me.merged({build = "0.0-old"}, true))
	check(not wrong.inside and str(wrong.answer.get("why", "")).contains("same version"), "another version is turned away with a reason: %s" % wrong.answer)
	wrong.close()
	for junk: Variant in [PackedByteArray([0, 255, 3, 9]), "[1,2]".to_utf8_buffer(), {protocol = "1", build = 5, token = []}, {ok = true}, me.merged({protocol = 1.5e300}, true), me.merged({token = 7}, true), me.merged({token = "zz"}, true),
			("[".repeat(900)).to_utf8_buffer(), var_to_bytes_with_objects(Resource.new())]:
		var caller := await _call(junk, 0.25)
		check(not caller.inside, "%s does not open the door" % [str(junk).left(40)])
		caller.close()
	check(Coop.link.other == 0, "nobody is in yet")
	var friend := await _call(me)
	check(friend.inside and Coop.link.other != 0, "the same version is let in")
	var third := await _call(me.merged({token = "b".repeat(32)}, true))
	check(not third.inside and str(third.answer.get("why", "")).contains("full"), "a third is told that it is full")
	third.close()
	# Bytes that are no message at all, from someone who is in.
	for junk: PackedByteArray in [PackedByteArray([]), PackedByteArray([0]), PackedByteArray([0, 9, 9, 9, 9, 9]), PackedByteArray([32, 1, 2, 3])]:
		friend.peer.set_target_peer(1)
		friend.peer.put_packet(junk)
	var first := Coop.link.other
	var again := await _call(me)
	check(again.inside and Coop.link.other != first, "the same person gets their own seat back")
	friend.close()
	again.close()
	Coop.leave()
	check(not Coop.active and SaveFile.path == state[1], "and closed again, back to the solo save")

## A wrong address: said once, and the search for games goes on.
func _no_reply() -> void:
	var screen := CoopJoinScreen.new()
	add_child(screen)
	var said: Array[String] = []
	var hear := func(text: String) -> void: said.append(text)
	Coop.link.failed.connect(hear)
	screen._joining = true
	Coop.join("127.0.0.1:1")
	Coop.link._deadline = 0.0
	for i in 5:
		await get_tree().process_frame
	check(said.size() == 1 and said[0].begins_with("No reply"), "no reply is said once: %s" % [said])
	check(Coop.link.state == CoopLink.OFF and Coop.link.lan._voice != null, "and it goes on looking for games")
	said.clear()
	var before := Time.get_ticks_msec()
	Coop.join("no-such-computer.invalid")
	check(Time.get_ticks_msec() - before < 60, "looking up a name holds nothing up (%d ms)" % (Time.get_ticks_msec() - before))
	while Coop.link.state == CoopLink.JOINING:
		await get_tree().process_frame
	check(said.size() == 1 and (said[0].begins_with("Could not find") or said[0].begins_with("No reply")), "and a wrong one is said once: %s" % [said])
	Coop.link.failed.disconnect(hear)
	screen.back()
	await get_tree().process_frame

## Somebody looking for games on the network finds this one.
func _seek() -> void:
	var seeker := CoopLan.new()
	add_child(seeker)
	seeker.here_only = true
	seeker.look()
	var until := Time.get_ticks_msec() + 3000
	while seeker.games.is_empty() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	check(seeker.games.size() == 1 and seeker.games[0].port == game_port and seeker.games[0].build == CoopBuild.id() and not seeker.games[0].full,
		"an open game is found: %s" % [seeker.games])
	for text: String in ["", "NELLIE!", "NELLIE! 1 2 3 4 5", "NELLIE! x y 0", "NELLIE! 80 abc 7"]:
		check(not seeker._note(text, "192.168.1.9"), "'%s' is no game" % text)
	check(not seeker._note("NELLIE! 80 abc 0", "8.8.8.8"), "nor is one from outside")
	seeker.stop()
	check(not seeker.failing, "looking worked")
	seeker.answer(game_port)
	check(seeker.failing, "a second game on one machine knows that it cannot be found")
	seeker.stop()
	seeker.queue_free()
	check(not Coop.link.lan.failing, "the first can be")
