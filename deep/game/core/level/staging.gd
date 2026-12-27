class_name Staging extends Cutscene
# A cutscene directed in code: res://cutscenes/<id>.gd extends this and lays out its shots in _direct(),
# timed by the recorded lines. It takes the place of a Cutscene node of the same id in the level, whose
# signals and flag it carries on. Positions are in the level's space unless the scene moves itself.
#
#	func _direct() -> void:
#		tully = actor(TULLY, Vector3(2, 0, 4), 180.0)
#		shot(0.0, Vector3(0, 2, 8), Vector3(2, 1, 4), {to = Vector3(1, 2, 7), fov = 40.0})
#		shot(on(&"x_02"), ...)
#		act(after(&"x_03"), tully.play.bind(&"point"))

const TULLY := "res://models/gear/tully.glb"
## Both bodies, named here so that Warmup reads them ahead for every scene: read at the first shot, they stop the picture for
## more than half a second.
const SUIT_MARLOW := "res://models/people/marlow.glb"
const SUIT_MOSS := "res://models/people/moss.glb"

## Silence before a line, in place of the script's own wait: line id to seconds.
var pauses := {}:
	set(value):
		pauses = value
		# The moments on() and after() give depend on these.
		_read_lines()
## Seconds after the last word.
var tail := 1.2
## Where the player stands afterwards; untouched when null. With two, Moss stands beside it.
var player_after: Variant
## The player's lamp lights nothing while the camera is elsewhere.
var lamp_out := true

var _on := {}
var _end := {}
var _last := 0.0
var _acts: Array[Dictionary] = []
var _fades: Array[Vector4] = []
var _views: Array[Dictionary] = []
var _cast: Dictionary = {}
## What `meanwhile` has changed: whose, which, and what it was.
var _changed: Array[Array] = []
var _loops: Array[Node] = []
var _lamps := {}
## For pictures of a scene (tests/cut.gd, moss=1): show this person as the other one, though nobody plays. 0 Marlow, 1 Moss.
static var stand_in := -1

## The other player's own body, out of the picture meanwhile.
var _unseen: Node3D
var _me: CoopExtra
var _other: CoopExtra
var _was: CameraAttributes
var _blur: CameraAttributesPractical

## Override. Called once as the scene begins.
func _direct() -> void:
	pass

## Override. Called when it ends, watched or skipped: leave the level as the scene leaves it.
func _settle() -> void:
	pass

# ---- timing ------------------------------------------------------------

## When a line begins, plus or minus some seconds.
func on(line: StringName, plus := 0.0) -> float:
	return _on[line] + plus

## When a line has been said.
func after(line: StringName, plus := 0.0) -> float:
	return _end[line] + plus

func finish_time() -> float:
	return _last + tail

func pause_before(entry: Dictionary) -> float:
	return pauses.get(StringName(entry.get("id", "")), float(entry.get("wait", 0.4)))

func _read_lines() -> void:
	var clock := 0.0
	for entry: Dictionary in Story.script_data.get("cutscenes", {}).get(String(id), []):
		var line := StringName(entry.get("id", ""))
		clock += pause_before(entry)
		_on[line] = clock
		clock += Story.voice_length(line, entry.get("text", ""))
		_end[line] = clock
		clock += 0.15
	_last = clock

# ---- what a scene is made of -------------------------------------------

## Cut to a camera at `from` looking at `look` (a point, or a Node3D to follow). It moves for as long as
## the shot lasts. Options: to, look_to, fov, fov_to, roll, focus (metres; what is far from it goes soft),
## near_soft (true to soften the foreground too), ease (ease() curve, 1 is steady), ride (Node3D the camera is fixed to;
## from, to and looks are then in its space).
func shot(at: float, from: Vector3, look: Variant, options := {}) -> void:
	_views.append({at = at, from = from, look = look, o = options, name = "shot %d" % (_views.size() + 1)})

## Do something at a moment. With `always`, also when the scene is skipped.
func act(at: float, what: Callable, always := false) -> void:
	_acts.append({at = at, what = what, always = always, done = false})

func sound(at: float, name_: StringName, where: Variant = null, db := 0.0) -> void:
	act(at, func() -> void: Sfx.play(name_, where.global_position if where is Node3D else where, db))

## Go black over `out` seconds, stay for `hold`, come back over `back`.
func fade(at: float, out: float, hold: float, back: float) -> void:
	_fades.append(Vector4(at, out, hold, back))

## Put a model on the set. `yaw` in degrees; models face -Z.
func prop(path: String, at: Vector3, yaw := 0.0, under: Node3D = self) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate()
	under.add_child(node)
	node.position = at
	node.rotation_degrees.y = yaw
	return node

## Somebody with clips. `who` makes them speak their own lines.
func actor(path: String, at: Vector3, yaw := 0.0, who := &"tully", under: Node3D = self) -> Actor:
	var a := Actor.new()
	under.add_child(a)
	a.position = at
	a.rotation_degrees.y = yaw
	a.setup(path)
	Lips.give(a, who)
	_cast[who] = a
	return a

## The other player, for this screen: each sees the other one here, never themselves. Null in a solo game, or while they are
## away. `clip` is any of the clips in models/people/*.json. `yaw` in degrees.
func other(at: Vector3, yaw := 0.0, clip := &"idle", under: Node3D = self) -> CoopExtra:
	if not Coop.together() and stand_in < 0:
		return null
	_other = _extra(Coop.number(Coop.people.partner) if Coop.together() else stand_in, at, yaw, clip, under)
	return _other

## Whoever plays on this screen, seen from outside: Marlow in a game for one. Helmet on, so no face. Leave a place for them in
## every shot that shows where they stand; the body is out of sight by itself while the camera looks out of its eyes.
func me(at: Vector3, yaw := 0.0, clip := &"idle", under: Node3D = self) -> CoopExtra:
	var number := 0
	if Coop.together():
		number = 1 - Coop.number(Coop.people.partner)
	elif stand_in >= 0:
		number = 1 - stand_in
	_me = _extra(number, at, yaw, clip, under)
	return _me

## The two of them on fixed marks, whoever of them plays on this screen: Marlow, and Moss or, in a game for one, null.
func both(marlow_at: Vector3, marlow_yaw: float, moss_at: Vector3, moss_yaw: float, moss_clip := &"idle", under: Node3D = self) -> Array[CoopExtra]:
	var i_am_moss := Coop.together() and Coop.number(Coop.people.partner) == 0 or stand_in == 0
	if i_am_moss:
		var moss := me(moss_at, moss_yaw, moss_clip, under)
		return [other(marlow_at, marlow_yaw, &"idle", under), moss]
	return [me(marlow_at, marlow_yaw, &"idle", under), other(moss_at, moss_yaw, moss_clip, under)]

func _extra(number: int, at: Vector3, yaw: float, clip: StringName, under: Node3D) -> CoopExtra:
	var extra := CoopExtra.new()
	under.add_child(extra)
	extra.position = at
	extra.rotation_degrees.y = yaw
	extra.setup(number, clip)
	extra.seated = true
	if under != self:
		_loops.append(extra)		# goes with the scene, not with what it stands on
	return extra

func lamp(at: Vector3, color: Color, energy: float, reach: float, under: Node3D = self, shadows := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = shadows
	under.add_child(l)
	l.position = at
	return l

func loop(name_: StringName, where: Node, db := 0.0) -> Node:
	var player := Sfx.loop(name_, where, db)
	if player:
		_loops.append(player)
	return player

## Something of the level's that is otherwise while the scene lasts, and as it was afterwards.
func meanwhile(what: Object, property: StringName, value: Variant) -> void:
	if what:
		_changed.append([what, property, what.get(property)])
		what.set(property, value)

## Nothing mirrors on wet ground while the scene lasts: some 1 ms at 4K. For scenes that are dear and where nobody can tell.
func no_mirrors() -> void:
	meanwhile(get_world_3d().environment, &"ssr_enabled", false)

## 0 clear, 1 black.
func darkness() -> float:
	var out := 0.0
	for f in _fades:
		var t := _time - f.x
		if t >= 0.0 and t < f.y + f.z + f.w:
			out = maxf(out, minf(t / maxf(f.y, 0.001), 1.0) if t < f.y else (1.0 if t < f.y + f.z else 1.0 - (t - f.y - f.z) / maxf(f.w, 0.001)))
	return out

# ---- running -----------------------------------------------------------

func begin(camera: Camera3D) -> void:
	_read_lines()
	_camera = camera
	_time = 0.0
	_direct()
	_views.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	_acts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	length = maxf(length, finish_time())
	_was = camera.attributes
	var world := get_world_3d().camera_attributes
	_blur = world.duplicate() if world is CameraAttributesPractical else CameraAttributesPractical.new()
	camera.attributes = _blur
	if lamp_out:
		for p: Player in get_tree().get_nodes_in_group(&"player"):
			_lamps[p] = p.view.lamp.visible
			p.view.lamp.hide()
			p.view.hands.hide()
	super(camera)
	if _views:
		_frame()
		camera.make_current()
		# Wherever they stood, it is not where the scene has them.
		if Coop.together():
			_unseen = Coop.people.partner.diver
			_unseen.hide()

func _plan() -> void:
	pass

func cue_line(line_id: StringName) -> void:
	# The voice is the clock: whatever has slipped is put right here.
	if _on.has(line_id):
		_time = _on[line_id]
	for entry: Dictionary in Story.script_data.cutscenes[String(id)]:
		if entry.id == String(line_id):
			for who: StringName in _cast:
				(_cast[who] as Actor).line(entry.who == String(who), _end[line_id] - _on[line_id])
			for extra: CoopExtra in [_me, _other]:
				if is_instance_valid(extra) and entry.who == CoopSuit.WHO[extra.number]:
					extra.speak(_end[line_id] - _on[line_id])
	super(line_id)

func _process(delta: float) -> void:
	_time += delta
	for a in _acts:
		if not a.done and _time >= a.at:
			a.done = true
			(a.what as Callable).call()
	if _views:
		_frame()

func _frame() -> void:
	var index := 0
	for i in _views.size():
		if _time >= _views[i].at:
			index = i
	var v := _views[index]
	var until: float = _views[index + 1].at if index + 1 < _views.size() else finish_time()
	var t := clampf(inverse_lerp(v.at, maxf(until, v.at + 0.01), _time), 0.0, 1.0)
	var o: Dictionary = v.o
	t = ease(t, o.get("ease", -1.25))
	var frame: Transform3D = (o.ride as Node3D).global_transform if o.get("ride") else global_transform
	var from: Vector3 = v.from
	var here := frame * from.lerp(o.get("to", from), t)
	var look := _point(v.look, frame)
	if o.has("look_to"):
		look = look.lerp(_point(o.look_to, frame), t)
	var up := frame.basis.y.normalized() if o.get("ride") else Vector3.UP
	if o.get("level", false):
		up = Vector3.UP
	var placed := Transform3D(Basis.IDENTITY, here).looking_at(look, up)
	var sway := Vector3.ZERO
	if not Settings.on(&"reduce_motion"):
		sway = Vector3(sin(_time * 0.7) * 0.3, sin(_time * 0.53 + 1.0) * 0.4, sin(_time * 0.41) * 0.2) * 0.01
	placed.basis = placed.basis * Basis.from_euler(sway + Vector3(0, 0, deg_to_rad(o.get("roll", 0.0))))
	_camera.global_transform = placed
	# Either of them: a scene may begin where the other one is to stand
	for body: CoopExtra in [_me, _other]:
		if is_instance_valid(body):
			body.suit.model().visible = placed.origin.distance_to(body.head()) > 0.55
	var fov: float = o.get("fov", 45.0)
	_camera.fov = lerpf(fov, o.get("fov_to", fov), t)
	var focus: float = o.get("focus", 0.0)
	_blur.dof_blur_far_enabled = focus > 0.0 and int(Settings.num(&"quality")) > 0
	_blur.dof_blur_far_distance = focus * 1.35
	_blur.dof_blur_far_transition = focus * 1.6
	_blur.dof_blur_near_enabled = _blur.dof_blur_far_enabled and o.get("near_soft", false)
	_blur.dof_blur_near_distance = focus * 0.7
	_blur.dof_blur_near_transition = focus * 0.45
	_blur.dof_blur_amount = 0.06

func _point(what: Variant, frame: Transform3D) -> Vector3:
	return (what as Node3D).global_position if what is Node3D else frame * (what as Vector3)

func shot_name() -> String:
	var name_ := ""
	for v in _views:
		if _time >= v.at:
			name_ = v.name
	return name_

func end(camera: Camera3D) -> void:
	for a in _acts:
		if not a.done and a.always:
			a.done = true
			(a.what as Callable).call()
	# Its own tweens would run once more before it is gone, and move what has just been put back.
	process_mode = Node.PROCESS_MODE_DISABLED
	_settle()
	camera.attributes = _was
	for row in _changed:
		if is_instance_valid(row[0]):
			row[0].set(row[1], row[2])
	for node in _loops:
		if is_instance_valid(node):
			node.queue_free()
	for p: Variant in _lamps:
		if is_instance_valid(p):
			(p as Player).view.lamp.visible = _lamps[p]
			(p as Player).view.hands.show()
	if is_instance_valid(_unseen):
		_unseen.show()
	if player_after is Transform3D and is_instance_valid(Game.level):
		var me := (Game.level as Level).player
		me.place(CoopPeople.beside(get_world_3d().direct_space_state, player_after) if Coop.number(me) or stand_in == 0 else player_after)
	super(camera)
