class_name HeightsParts
# Finds the meshes the layout made for moving things (Geo/part__<name>) and hands out copies.

const PATH := "res://levels/heights/"

static func geo(near: Node) -> Node:
	var n := near
	while n:
		var g := n.get_node_or_null("Geo")
		if g:
			return g
		n = n.get_parent()
	return null

## A copy standing on its own origin. Empty when the part does not exist, never null.
static func part(near: Node, name: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = name
	var g := geo(near)
	var source := g.get_node_or_null("part__" + name) as MeshInstance3D if g else null
	if source:
		var m := MeshInstance3D.new()
		m.mesh = source.mesh
		m.position = source.position
		m.set_instance_shader_parameter(&"loose", 1.0)
		holder.add_child(m)
	else:
		push_warning("heights: no part called " + name)
	return holder

static func material(name: String) -> ShaderMaterial:
	return load(PATH + "materials/%s.tres" % name)

static func body(surface := &"wood") -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	b.collision_layer = Layers.WORLD
	b.collision_mask = 0
	b.set_meta(&"surface", surface)
	b.add_to_group(&"nav_ignore")
	return b

static func block(to: Node3D, size: Vector3, at: Vector3) -> CollisionShape3D:
	var s := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	s.shape = box
	s.position = at
	to.add_child(s)
	return s

## The game's own recordings, by this level's names for them. Everything else is in audio/.
const SHARED := {coin = "token", duck = "tin_duck", golf_tap = "golf_putt", golf_cup = "golf_hole", wheel_organ = "big_wheel", tower_bell = "striker_bell", puck = "striker",
	tannoy = "tannoy", cabinet = "arcade_wake", jingle = "haldie_jingle", jingle_slow = "haldie_jingle_slow", float_roll = "haldie_roll", haldie_down = "haldie_death",
	haldie_dizzy = "haldie_hurt", hatch = "haldie_hatch", swan = "swan_boat", gulls = "gull", cable_car = "cable_car", look = "telescope", turnstile = "turnstile", mill = "windmill"}

static func loudness(name: String) -> float:
	return Sfx.level(SHARED[name]) if SHARED.has(name) else 0.0

static func sound(name: String) -> AudioStream:
	if SHARED.has(name):
		return Sfx.pick(SHARED[name])
	var path := PATH + "audio/%s.ogg" % name
	return load(path) if ResourceLoader.exists(path) else null

## Plays one of the level's own sounds in the world.
static func play(parent: Node3D, name: String, at := Vector3.ZERO, volume_db := 0.0, pitch := 1.0, reach := 45.0, loop := false) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = sound(name)
	p.volume_db = volume_db + loudness(name)
	p.pitch_scale = pitch
	p.max_distance = reach
	p.unit_size = 7.0
	p.bus = &"Sfx"
	parent.add_child(p)
	p.position = at
	if not p.stream:
		return p
	if loop and p.stream is AudioStreamOggVorbis:
		p.stream.loop = true
	else:
		p.finished.connect(p.queue_free)
	p.play()
	return p

## A lone flat blip: scores, notes, coins.
static func chirp(parent: Node, name: String, pitch := 1.0, volume_db := -6.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = sound(name)
	p.pitch_scale = pitch
	p.volume_db = volume_db + loudness(name)
	p.bus = &"Sfx"
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	if not p.stream:
		p.queue_free()

## The same, for something only the host's copy of the level does: the other one hears it as well.
static func share(parent: Node, name: String, pitch := 1.0, volume_db := -6.0) -> void:
	if Coop.together() and Game.level is HeightsLevel:
		Coop.tell(Game.level, &"chirp", [CoopWorld.path_of(parent), name, pitch, volume_db])
	else:
		chirp(parent, name, pitch, volume_db)

## What whoever plays here has done, for the other machine: the host is asked, the guest told.
static func pass_on(node: Node, what: StringName, value: Variant = null, often := false) -> void:
	if not Coop.together():
		return
	if Coop.guest:
		Coop.ask(node, what, value, often)
	else:
		Coop.tell(node, what, value, often)

## Of two, a menu does not stop the world: true while this player has one open. Closing it gives them their legs back,
## which whatever holds them has to take again.
static func in_menu(p: Player) -> bool:
	if not p is CoopPlayer:
		return false
	if p.controlled:
		p.set_control(false)
	return p.in_menu

## Hands and view back to whoever has finished with something.
static func let_go(p: Player) -> void:
	if not is_instance_valid(p):
		return
	p.view.hands.show()
	p.view.camera.make_current()
	# The press that ends it must not begin it again, when no tick of the legs has come between
	p.interact._armed = false
	if p.alive and not Story.in_cutscene:
		p.set_control(true)

## Whether anybody is that near.
static func anyone(near: Node, at: Vector3, reach: float) -> bool:
	var me := player(near)
	return me and me.global_position.distance_to(at) <= reach or Coop.together() and Coop.people.partner.global_position.distance_to(at) <= reach

static func player(near: Node) -> Player:
	return near.get_tree().get_first_node_in_group(&"player") as Player
