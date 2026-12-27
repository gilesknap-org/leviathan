class_name PairTunnel extends Node3D
# Live Wire in the service tunnel, for two (group coop_only): the shutters in its bulkheads are dead, and open only near a
# suit at the far end of a live Line. One is plugged in and owns the slack; the other wades. Then they change over: the
# second socket is past the second shutter, and what opens everything for good is past the third. Only then does the
# tunnel's fight begin. Nothing hurts anybody before that. The course's room is levels/coop_test/room_3.gd.

const SOLVED := &"l1_live"
## Floor centre and yaw of the bulkheads, as in pair.py; -Z leads on.
const BULKHEADS := [[Vector3(6.7, -6.26, -31.6), -29.0], [Vector3(5.8, -6.63, -41.5), 40.0], [Vector3(-0.9, -6.3, -47.9), 57.0]]
## As the level has the water, and as two find it: a Line that ends at somebody's belt must hang clear of it.
const DEEP := -4.95
const LOW := -6.25
const PAUSE := 1.5
## The opening under the plate, and the height of the frame. Above it two pipes go through the bulkheads.
const TALL := 2.0
const FRAME := 3.12
## Of each bulkhead, where a pipe crosses the plate and which way it goes, in the bulkhead's space, and how thick it is. The
## pipes are in layout.py.
const PIPES := [
	[[Vector3(0.36, 2.91, 0.27), Vector3(0.11, -0.16, -0.98), 0.22], [Vector3(-0.67, 2.5, 0.27), Vector3(-0.16, -0.14, -0.98), 0.12]],
	[[Vector3(0.77, 2.56, 0.27), Vector3(0.02, 0.01, -1.0), 0.22], [Vector3(-1.2, 2.35, 0.27), Vector3(0.01, 0.01, -1.0), 0.12]],
	[[Vector3(0.39, 2.71, 0.27), Vector3(-0.08, 0.1, -0.99), 0.22]]]
## Where the feed runs along the wall on the right, from the first socket to the shutter it does not reach any more: points in
## the middle of the way, at the height of the cable.
const FEED: Array[Vector3] = [Vector3(1.0, -2.6, -25.6), Vector3(2.1, -2.9, -26.4), Vector3(3.2, -3.2, -27.2), Vector3(4.1, -3.45, -28.05),
	Vector3(5.0, -3.7, -28.9), Vector3(5.45, -3.75, -29.55), Vector3(5.9, -3.8, -30.2)]
const SUMP := AABB(Vector3(-8, -9, -54), Vector3(24, 8.5, 32))

var sockets: Array[PowerSocket] = []
var shutters: Array[LiveShutter] = []
var release: Latch
var hatch: Node3D
var water: WaterVolume

var _fight: EncounterZone
var _kept: Checkpoint

func _ready() -> void:
	sockets.append(_socket("Socket1", Vector3(-0.42, -2.7, -24.4), -90.0))
	for i in BULKHEADS.size():
		var s := LiveShutter.new()
		s.name = "Shutter%d" % (i + 1)
		s.size = Vector3(2.3, TALL, 0.14)
		s.travel = Vector3(0, TALL, 0)
		s.head = FRAME - TALL
		s.crank_side = -1 if i < 2 else 0
		s.open_for_good = SOLVED
		s.transform = place(i, Vector3(0, TALL * 0.5 + 0.01, 0.27))
		add_child(s)
		for pipe: Array in PIPES[i]:
			s.sleeve(pipe[0] - Vector3(0, TALL * 0.5 + 0.01, 0.27), pipe[1], pipe[2])
		shutters.append(s)
	var far := place(1, Vector3(1.45, 1.3, -0.3))
	sockets.append(_socket("Socket2", far.origin, BULKHEADS[1][1] + 180.0))
	release = Latch.new()
	release.name = "Release"
	release.verb = "to lock the shutters open"
	release.transform = place(2, Vector3(1.45, 1.2, -0.27)).rotated_local(Vector3.UP, PI)
	add_child(release)
	# On a bar that is let into the concrete.
	var bar := Build.part(self, Build.block(Vector3(0.9, 0.12, 0.07), 0.01), Build.paint("3d4448", 0.7, 0.5))
	bar.transform = place(2, Vector3(1.6, 1.2, -0.17))
	# Yellow behind it and a lamp above, for whoever is past the shutter when it falls: it has no crank.
	var plate := Build.part(self, Build.block(Vector3(0.5, 0.8, 0.03), 0.01), Build.paint("b98a25", 0.3, 0.7))
	plate.transform = place(2, Vector3(1.45, 1.22, -0.225))
	CoopKit.lamp(self, place(2, Vector3(1.45, 2.1, -0.95)).origin, "ffd9a0", 5.0, 1.4)
	release.thrown.connect(_opened)
	_hatch()
	_drain.call_deferred()
	_feed.call_deferred()
	_hold_the_fight.call_deferred()

func _physics_process(_delta: float) -> void:
	Pair.hear(&"d1_tunnel_two", not release.on and sockets.all(func(s: PowerSocket) -> bool: return s.user < 0) and Pair.both_in(SUMP))
	# With nobody at the other end there is no other way through.
	if not release.on and Coop.tale.stranded(SUMP):
		release.take(true, false)

## A place in the space of one bulkhead.
func place(which: int, at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(BULKHEADS[which][1])), BULKHEADS[which][0]) * Transform3D(Basis.IDENTITY, at)

func _socket(id: String, at: Vector3, turn: float) -> PowerSocket:
	var s := PowerSocket.new()
	s.name = id
	s.position = at
	s.rotation_degrees.y = turn
	add_child(s)
	return s

func _drain() -> void:
	for sheet: Node3D in get_tree().get_nodes_in_group(&"water"):
		if absf(sheet.global_position.y - DEEP) < 0.01:
			sheet.global_position.y = LOW
			if sheet is WaterVolume:
				water = sheet
				water.add_to_group(&"live_water")

## A cable from the first socket to the first dead shutter: what belongs together, for whoever looks where it goes.
func _feed() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var way := PackedVector3Array([sockets[0].to_global(Vector3(0, 0.24, 0.02)), sockets[0].to_global(Vector3(0, 0.6, 0.05))])
	for i in FEED.size():
		var along := FEED[mini(i + 1, FEED.size() - 1)] - FEED[maxi(i - 1, 0)]
		var right := along.cross(Vector3.UP).normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(FEED[i], FEED[i] + right * 4.0, Layers.WORLD))
		if hit:
			var at: Vector3 = hit.position + hit.normal * 0.05
			# It hangs a little between its clips.
			way.append(way[-1].lerp(at, 0.5) + Vector3.DOWN * 0.07)
			way.append(at)
	var head := place(0, Vector3(1.32, FRAME - 0.42, 0.42))
	way.append(way[-1].lerp(head.origin, 0.5) + Vector3.DOWN * 0.1)
	way.append(head.origin)
	way.append(place(0, Vector3(0.95, FRAME - 0.42, 0.34)).origin)
	LaidCable.make(self, "Feed", way)

## The other way to the breaker, down the ladder from the safe room, is bolted from below until this is done.
func _hatch() -> void:
	hatch = Node3D.new()
	hatch.name = "Hatch"
	hatch.position = Vector3(-18, 0.0, -46)
	add_child(hatch)
	var steel := load("res://world/materials/grate.tres") as Material
	Build.part(hatch, Build.block(Vector3(3.9, 0.06, 3.9), 0.01), steel, Vector3(0, -0.04, 0))
	for x: float in [-1.0, 0.0, 1.0]:
		Build.part(hatch, Build.block(Vector3(0.12, 0.1, 3.9), 0.01), Build.paint("4a5055", 0.7, 0.5), Vector3(x, -0.12, 0))
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.set_meta(&"surface", &"metal")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 0.2, 4)
	shape.shape = box
	body.add_child(shape)
	body.position.y = -0.11
	hatch.add_child(body)
	var use := Interactable.new()
	use.name = "Use"
	use.needs_flag = SOLVED
	use.locked_text = "Bolted from below"
	use.position = Vector3(0, 0.1, -1.4)
	hatch.add_child(use)

func _hold_the_fight() -> void:
	_fight = get_node_or_null(^"../TunnelFight") as EncounterZone
	_kept = get_node_or_null(^"../CheckTunnel") as Checkpoint
	if Coop.cleared():
		Game.set_flag(SOLVED)
		if Coop.host:
			release.take(true, true)
	if not Game.flag(SOLVED) and _fight:
		_fight.trigger = EncounterZone.Trigger.MANUAL
	elif is_instance_valid(hatch):
		hatch.queue_free()

## Thrown just now, on either machine, or found so in a save.
func _opened() -> void:
	if is_instance_valid(hatch):
		hatch.queue_free()
	if Game.flag(SOLVED):
		return
	Game.set_flag(SOLVED)
	if Coop.guest or not is_instance_valid(_fight):
		return
	# Kept before the fight, or a fall in it would cost the whole tunnel.
	if _kept:
		_kept.activate()
	await get_tree().create_timer(PAUSE, false).timeout
	_fight.start()
