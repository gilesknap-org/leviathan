class_name MeasureDoor extends TableGame
# Stand against the door frame and be measured. Mr Lamb comes over with his tape; the words are
# `chatter.measure.<stage>` in script.json. Heard to the end, it leaves a pencil mark (flag
# measured_marlow) and an entry in the register. Tully comes over from the jukebox if he has a line, and is
# there in time for it. Origin on the floor at the foot of the frame, the room at -Z. Leaving early costs
# nothing: it can be asked for again.

const SECTION := &"measure"
## Metres from the wall to the middle of whoever stands against it.
const OUT := 0.42
const TULLY_CLIPS := "res://models/gear/tully_door.glb"
## Metres a second: a trundle, and what he makes of it when somebody hurries the words along.
const TRUNDLE := 0.9
const HURRY := 2.2
## Metres from which he is heard.
const CALLING := 7.0
## The last picture is held this long.
const HOLD := 1.6
## How much of the player's lamp is left for it: the whole would bleach every face at this distance, and without
## any Mr Lamb is a dark shape before a bright room.
const LAMP_LOW := 0.08
## Whose marks are on the door, for the register: those who are here, and one who is not.
const ON_THE_DOOR: Array[StringName] = [&"marlow", &"tully", &"olwen", &"kit", &"lamb", &"iri", &"dobbs", &"anselm"]

## Where Mr Lamb stands to do it, and the corner he goes round to get there. In the level's space.
@export var corner := Vector3.ZERO
@export var stand := Vector3.ZERO
## Tully's way over, from the jukebox to beside Mr Lamb.
@export var tullys_way := PackedVector3Array([Vector3(11.0, 0.6, 2.6), Vector3(10.5, 0.6, 5.0), Vector3(9.0, 0.6, 5.0), Vector3(8.1, 0.0, 5.0), Vector3(7.5, 0.0, 6.9), Vector3(6.1, 0.0, 7.0), Vector3(4.5, 0.0, 8.3), Vector3(3.1, 0.0, 8.35), Vector3(2.6, 0.0, 8.2)])
## One step nearer, to be measured.
@export var tullys_mark := Vector3(2.05, 0, 8.15)

var _chat: Chat
var _lamb: Survivor
var _tully: Survivor
var _hurried := false
var _aim := Vector3.ZERO
var _lamp := true
var _last := 0.0
## They are here for it, on this machine.
var _on := false
## Mr Lamb is wanted here, so nobody else sends him back to his stamping.
static var fetched := false
var _tape: Array[Node] = []

func _ready() -> void:
	super()
	fetched = false
	verb = "Stand against the door"
	extra_reach = 0.4

func use_point() -> Vector3:
	return to_global(Vector3(0, 1.45, -0.05))

func _lines() -> Array:
	var sets := People.conversations(SECTION, People.stage())
	return sets[0] if sets else []

func _heard() -> StringName:
	return StringName("measured_" + People.stage())

func can_use(player: Player) -> bool:
	var lamb := People.find(get_tree(), &"lamb")
	# Of two it is Marlow who is asked, and the other one hears it
	return super(player) and not Coop.guest and not Game.flag(_heard()) and not _lines().is_empty() and lamb != null and not lamb.startled and not lamb.strolling

func _opened() -> void:
	_lamb = People.find(get_tree(), &"lamb")
	_aim = to_global(Vector3(0, 1.45, -4.0))
	_lamp = guest.view.lamp_on
	guest.view.lamp_on = false
	guest.view.lamp_low = LAMP_LOW
	# Turned round and stood up straight, so that this is also where the player is afterwards.
	guest.place(Transform3D(global_basis.orthonormalized(), to_global(Vector3(0, 0, -OUT))))
	hint.set_text("{fire} Go on      {interact} Step away", 22)
	_chat = Chat.start(_lamb, guest, _lines())
	if not _chat:
		leave()
		return
	_chat.reach = 20.0
	_last = 0.0
	_chat.finished.connect(_done_measuring)
	_chat.ended.connect(func() -> void:
		if _last <= 0.0:
			leave())
	_chat.not_yet = _wait_for_tully
	Coop.tell(self, &"begin")

func _closed() -> void:
	if is_instance_valid(guest):
		guest.view.lamp_on = _lamp
		guest.view.lamp_low = 0.0
	if is_instance_valid(_chat) and Chat.current == _chat:
		_chat.stop()
	_chat = null
	Coop.tell(self, &"end")

## Of two, both see them come and go; the words are the host's.
func coop_told(what: StringName, _value: Variant) -> void:
	match what:
		&"begin":
			_come()
		&"hurry":
			# Not the one step up to be measured
			if _on and is_instance_valid(_tully) and _tully.position.distance_to(tullys_mark) > 1.0:
				_tully.hurry(HURRY)
		&"end":
			if _on:
				_go()

func _come() -> void:
	_on = true
	fetched = true
	_hurried = false
	_lamb = People.find(get_tree(), &"lamb")
	Story.line_started.connect(_on_line)
	_lamb.stroll([corner, stand])
	# There is no desk here to stamp things on
	_lamb.pastime = "listen"
	_take_tape()
	_tully = People.find(get_tree(), &"tully")
	if not _lines().any(func(l: Dictionary) -> bool: return l.who == "tully"):
		_tully = null
	if _tully:
		_tully.body.learn(TULLY_CLIPS)
		# He may still be on his way home from the last time: from where he is, and not from the jukebox
		var way := tullys_way.duplicate()
		while way.size() > 1 and way[0].distance_to(tullys_mark) > _tully.position.distance_to(tullys_mark):
			way.remove_at(0)
		_tully.stroll(way, false, HURRY if _lines()[0].who == "tully" else TRUNDLE)

func _go() -> void:
	_on = false
	fetched = false
	Story.line_started.disconnect(_on_line)
	if is_instance_valid(_lamb):
		_lamb.gaze = null
		# Of two, one may be at the dominoes: no stamping among the tiles
		_lamb.pastime = "listen" if TableGame.current is DominoTable else "work"
		_lamb.stroll([corner, _lamb.home], true)
		_put_away_tape()
	if is_instance_valid(_tully):
		_tully.gaze = null
		# Back the way he came, from as far as he got
		var back := PackedVector3Array()
		for i in range(tullys_way.size() - 1, -1, -1):
			if tullys_way[i].distance_to(_tully.home) < _tully.position.distance_to(_tully.home) - 0.1:
				back.append(tullys_way[i])
		back.append(_tully.home)
		_leave_after(_tully, back)
	_tully = null

## Mr Lamb goes first: they have the same way home.
func _leave_after(who: Survivor, way: PackedVector3Array) -> void:
	if who.strolling:
		who.stroll([who.position])
	await get_tree().create_timer(1.6, false).timeout
	if is_instance_valid(who) and not _on:
		who.stroll(way, true, TRUNDLE)

## Nobody speaks for him while he is on his way, and he can tell when he is being waited for.
func _wait_for_tully(line: Dictionary) -> bool:
	if line.who != "tully" or not is_instance_valid(_tully) or not _tully.strolling:
		return false
	# What opens the talk he calls out as he comes; anything else he says beside Mr Lamb
	if line == _lines()[0] and _tully.position.distance_to(tullys_mark) < CALLING:
		return false
	_hurry()
	return true

func _hurry() -> void:
	if not _hurried:
		_hurried = true
		Coop.tell(self, &"hurry")

func _on_line(id: StringName) -> void:
	match id:
		&"msr_08":
			# Extra material: three boxes, three ticks
			_after(id, func() -> void: _lamb.act(&"habit"))
		&"msr_09", &"msr_12", &"msr_14":
			if _tully:
				_lamb.gaze = _tully.talk_point
				_tully.gaze = _lamb.talk_point
				_stand_tall()
		&"msr_10":
			# Down over the form, at the feet. Tully looks too
			if _tully:
				_lamb.gaze = _tully.global_position
				_tully.gaze = _tully.to_global(Vector3(0.12, 0.0, -0.5))
		&"msr_11":
			if _tully:
				_last = maxf(_tully.act(&"more/foot") - Story.voice_length(id, ""), HOLD)
				get_tree().create_timer(2.75, false).timeout.connect(func() -> void:
					if _on and is_instance_valid(_tully):
						Sfx.play(&"spanner_hit_metal", _tully.global_position, -16.0, 1.3)
						_tully.gaze = _lamb.talk_point)
				# At the foot, and then at the form
				get_tree().create_timer(3.2, false).timeout.connect(func() -> void:
					if _on:
						_lamb.gaze = null)

func _stand_tall() -> void:
	if not _tully.strolling and _tully.position.distance_to(tullys_mark) > 0.1:
		_tully.stroll([tullys_mark], false, 0.6)
	while is_instance_valid(_tully) and _tully.strolling:
		await get_tree().physics_frame
	if _on and is_instance_valid(_tully):
		_tully.act(&"more/tall")

## Once a line has been said, if we are still at it.
func _after(id: StringName, what: Callable) -> void:
	await get_tree().create_timer(Story.voice_length(id, ""), false).timeout
	if _on:
		what.call()

## Mr Lamb's tape hangs from the hand under the clipboard while he is out measuring.
func _take_tape() -> void:
	if _tape:
		return
	var hand := BoneAttachment3D.new()
	(_lamb.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(hand)
	hand.bone_name = "prop_l"
	var hang := Node3D.new()
	_lamb.add_child(hang)
	var hold := RemoteTransform3D.new()
	hold.update_rotation = false
	hold.update_scale = false
	hand.add_child(hold)
	hold.remote_path = hold.get_path_to(hang)
	Build.part(hang, Build.tube(0.03, 0.03, 0.022, 24), WorldMaterials.find("brass"), Vector3.ZERO, Vector3(90, 0, 0))
	Build.part(hang, Build.block(Vector3(0.0012, 0.24, 0.014)), Build.paint("e0b83c", 0.0, 0.6), Vector3(0.029, -0.12, 0))
	_tape = [hand, hang]

func _put_away_tape() -> void:
	while is_instance_valid(_lamb) and _lamb.strolling:
		await get_tree().physics_frame
	if _on:
		return
	for part in _tape:
		if is_instance_valid(part):
			part.queue_free()
	_tape = []

func _done_measuring() -> void:
	Game.set_flag(_heard())
	Game.set_flag(&"measured_marlow")
	HouseSound.play(&"pencil", self)
	var known := Game.measured_so_far()
	for who in ON_THE_DOOR:
		if String(who) not in known and (who not in People.RESCUED or People.saved(who)):
			Game.measure(who)

func leave(at_once := false) -> void:
	if current == self and is_instance_valid(guest):
		_from = guest.view.camera.global_transform
	super(at_once)

func _tick(delta: float) -> void:
	if is_instance_valid(_chat):
		if yes():
			_chat.next()
			_hurry()
	elif _last > 0.0:
		# Nobody has anything to add
		_last -= delta
		if _last <= 0.0 or yes():
			_last = 0.0
			leave()

## Eyes at the player's own height, back to the frame, following whoever has something to say.
func _seat() -> Transform3D:
	var eyes := to_global(Vector3(0, PlayerMotor.EYE, -OUT))
	var want := _aim
	if is_instance_valid(_lamb):
		var face := _lamb
		if is_instance_valid(_chat) and is_instance_valid(_chat.speaker):
			face = _chat.speaker
		want = face.global_position + Vector3.UP * face.body.tall * 0.88
		if is_instance_valid(_tully) and is_instance_valid(_chat) and _chat.line_now() in [&"msr_10", &"msr_11"] or _last > 0.0:
			# Between his face and his feet, with Mr Lamb still in the corner
			want = _tully.global_position.lerp(_lamb.global_position, 0.25) + Vector3.UP * 0.5
	_aim = _aim.lerp(want, 1.0 - exp(-2.2 * get_process_delta_time()))
	return Transform3D(Basis.looking_at(_aim - eyes), eyes)

func _lens() -> float:
	return 62.0
