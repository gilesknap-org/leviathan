class_name Survivor extends Node3D
# Someone who is left. Stands at their spot doing what they do, looks at the player, and talks when
# spoken to. Place res://people/<who>.tscn; the origin is at the feet and they face -Z.

signal talked(conversation: int)
## Everything they had to say at this stage has been heard.
signal talked_out

@export var who := &"olwen"
## Which part of script.json's `chatter` to use. Empty asks the level, see People.stage().
@export var stage := &""
## Another name for `stage`, which the beach camp uses.
var place: StringName:
	set(value):
		stage = value
	get:
		return stage
## Section of `chatter`, when it is not their own name.
@export var section := &""
@export_enum("idle", "work", "listen") var pastime := "work"
## How far they turn on the spot towards someone they talk to, in degrees.
@export var turn := 40.0
@export var can_talk := true
## Seconds between one glance at the player and the next.
@export var shyness := 5.0
## Stands in the way like a person. Off where furniture does it already.
@export var solid := true
## On a chair: goes on with `pastime` while talking, and turns only the head.
@export var seated := false

var body: SurvivorBody
var talk_point: Interactable
## Set by the room: everyone stops and looks up.
var startled := false

## Where they belong, and whether they are on their way somewhere.
var home := Vector3.ZERO
var strolling := false
## What they look at instead of the player: a Node3D or a point in the world. Null for the player.
var gaze: Variant = null

var _home := 0.0
var _spot_yaw := 0.0
var _turned := 0.0
var _clip := &""
var _route := 0
var _gesture := 0.0
var _glance := 0.0
var _glancing := false
var _fear := Vector3.INF
var _clock := randf() * 10.0
# A line of theirs in a cutscene: seconds left, whether it is recorded, how loud now.
var _line_left := 0.0
var _line_voiced := false
var _line_level := 0.0

func _ready() -> void:
	add_to_group(&"survivor")
	if not section:
		section = who
	_home = rotation.y
	_spot_yaw = _home
	home = position
	body = SurvivorBody.make(who)
	body.name = "Body"
	add_child(body)
	if solid:
		_make_solid()
	talk_point = TalkPoint.new()
	talk_point.name = "Talk"
	(talk_point as TalkPoint).survivor = self
	talk_point.verb = "Talk to " + String(People.NAMES.get(who, "them"))
	talk_point.position = Vector3(0, body.tall * 0.86, 0)
	talk_point.extra_reach = 0.8
	talk_point.enabled = can_talk
	add_child(talk_point)
	_play(StringName(pastime))
	Story.line_started.connect(_on_line)
	Story.line_cut.connect(func() -> void: _line_left = 0.0)

func _on_line(id: StringName) -> void:
	# A chat runs on the host; on the other machine only its lines are heard. What is overheard is no chat anywhere
	if not Story.in_cutscene and not Coop.guest and not String(id).begins_with("ovh_"):
		return
	var line := Story.find_line(id)
	var mine: bool = line.get("who", "") == String(who)
	_line_left = Story.voice_length(id, line.get("text", "")) if mine else 0.0
	_line_voiced = ResourceLoader.exists("res://audio/voice/%s.ogg" % id)

func _make_solid() -> void:
	var post := StaticBody3D.new()
	post.collision_layer = Layers.WORLD
	post.collision_mask = 0
	post.set_meta(&"surface", &"wood")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = body.wide * 0.5
	capsule.height = body.tall
	shape.shape = capsule
	shape.position.y = body.tall * 0.5
	post.add_child(shape)
	add_child(post)

func stage_now() -> StringName:
	return stage if stage else People.stage()

func _heard_flag() -> StringName:
	return StringName("chat_%s_%s" % [section, stage_now()])

## Conversations not had yet.
func left_to_say() -> int:
	return maxi(People.conversations(section, stage_now()).size() - int(Game.flag(_heard_flag())), 0)

## The next conversation, or a nod when there is none.
func talk(player: Player) -> void:
	if Chat.busy():
		if Chat.current.partner == self:
			Chat.current.next()
		return
	if startled:
		return
	var list := People.conversations(section, stage_now())
	var heard := int(Game.flag(_heard_flag()))
	if heard >= list.size():
		nod()
		return
	var chat := Chat.start(self, player, list[heard])
	if not chat:
		return
	Game.set_flag(_heard_flag(), heard + 1)
	talked.emit(heard)
	if heard + 1 == list.size():
		chat.ended.connect(func() -> void: talked_out.emit(), CONNECT_ONE_SHOT)

## In the middle of a line, as far as this machine knows.
func speaking() -> bool:
	return _line_left > 0.0

func nod() -> void:
	if _gesture <= 0.0:
		_sign(&"nod")

func wave() -> void:
	_sign(&"wave")

## Seen by both, but for an answer to a game that only this machine plays.
func _sign(what: StringName) -> void:
	if Coop.guest:
		coop_told(what, null)
	else:
		Coop.tell(self, what)

func coop_told(what: StringName, _value: Variant) -> void:
	act(body.farewell() if what == &"nod" else &"wave")

## Play a clip once, from its beginning, over whatever they would do. Returns its length.
func act(clip: StringName) -> float:
	if seated:
		return 0.0
	_clip = &""
	_gesture = body.play(clip, true)
	return _gesture

## Stop and look towards something; `calm` ends it.
func startle(at: Vector3) -> void:
	startled = true
	_fear = at
	if Chat.busy() and Chat.current.partner == self:
		Chat.current.stop()
	_gesture = 0.0
	_play(&"startled")

func calm() -> void:
	startled = false
	_fear = Vector3.INF
	_play(StringName(pastime))

## Walk to the last of these places, in the level's space. `settle` turns them back to their usual way.
## A second call takes over from the first. The feet keep time with the pace.
## Whoever is on the way walks as fast as hurry() last said.
func stroll(path: PackedVector3Array, settle := false, pace := 1.35) -> void:
	_route += 1
	var mine := _route
	strolling = true
	_gesture = 0.0
	body.pace = pace
	for to in path:
		while Vector2(to.x - position.x, to.z - position.z).length() > 0.06:
			await get_tree().physics_frame
			if mine != _route or not is_inside_tree():
				return
			if startled:
				continue
			var way := to - position
			_home = lerp_angle(_home, atan2(-way.x, -way.z), 0.12)
			position = position.move_toward(to, body.pace / Engine.physics_ticks_per_second)
	while settle and absf(angle_difference(_home, _spot_yaw)) > 0.03:
		await get_tree().physics_frame
		if mine != _route or not is_inside_tree():
			return
		_home = lerp_angle(_home, _spot_yaw, 0.1)
	if settle:
		_home = _spot_yaw
	strolling = false

## Faster, or slower, from the next step on.
func hurry(pace: float) -> void:
	if strolling and body.pace != pace:
		body.pace = pace
		_clip = &""		# the walk starts again, in time with it

func _play(clip: StringName) -> void:
	if clip != _clip:
		_clip = clip
		body.play(clip)

func _process(delta: float) -> void:
	_clock += delta
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var chat := Chat.current if Chat.busy() else null
	var mine := chat != null and chat.partner == self
	_gesture -= delta
	if startled:
		body.look(_fear, 1.0, delta)
	elif strolling:
		_play(&"walk")
	elif seated:
		_play(StringName(pastime))
	elif _gesture <= 0.0:
		if _line_left > 0.0:
			_play(_talk_clip())
		elif mine:
			_play(_talk_clip() if chat.speaker == self else &"listen")
		else:
			_play(StringName(pastime))
	_line_left = maxf(_line_left - delta, 0.0)
	_line_level = Chat.follow(_line_level, Chat.level(_line_voiced, _clock, _line_left) if _line_left > 0.0 else 0.0, delta)
	body.speak(chat.loudness if chat and chat.speaker == self else _line_level)
	var want := 0.0
	if gaze != null and not startled:
		body.look((gaze as Node3D).global_position if gaze is Node3D else gaze, 1.0, delta)
	elif not startled and player:
		var to := to_local(player.eye_position())
		var near := Vector2(to.x, to.z).length()
		_glance -= delta
		if _glance <= 0.0:
			_glancing = not _glancing
			_glance = randf_range(1.6, 3.0) if _glancing else shyness * randf_range(0.6, 1.5)
		var look := mine or _gesture > 0.0 or near < 4.5 and _glancing
		body.look(player.eye_position(), 1.0 if look else 0.0, delta)
		if mine and not strolling and not seated:
			var angle := wrapf(atan2(-to.x, -to.z) + _turned, -PI, PI)
			want = clampf(angle, -deg_to_rad(turn), deg_to_rad(turn))
	_turned = lerpf(_turned, want, 1.0 - exp(-3.0 * delta))
	rotation.y = _home + _turned

func _talk_clip() -> StringName:
	return &"talk_a" if fmod(_clock, 9.0) < 5.0 else &"talk_b"
