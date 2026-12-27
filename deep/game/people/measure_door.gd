class_name MeasureDoor extends TableGame
# Stand against the door frame and be measured. Mr Lamb comes over with his tape; the words are
# `chatter.measure.<stage>` in script.json, and `chatter.measure.moss` for Moss's own turn, whenever it
# comes. Heard to the end, it leaves a pencil mark (flags measured_marlow, measured_moss) and an entry in the
# register. Tully comes over from the jukebox if he has a line, and is
# there in time for it. Of two, either stands there on their own machine; the words are the host's. Origin on the floor at the foot of the frame, the room at -Z. Leaving early costs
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
## Whose marks are on the door besides, for the register: those who are here, and one who is not.
const ON_THE_DOOR: Array[StringName] = [&"tully", &"olwen", &"kit", &"lamb", &"iri", &"dobbs", &"anselm"]

## Where Mr Lamb stands to do it, and the corner he goes round to get there. In the level's space.
@export var corner := Vector3.ZERO
@export var stand := Vector3.ZERO
## Tully's way over, from the jukebox to beside Mr Lamb.
@export var tullys_way := PackedVector3Array([Vector3(11.0, 0.6, 2.6), Vector3(10.5, 0.6, 5.0), Vector3(9.0, 0.6, 5.0), Vector3(8.1, 0.0, 5.0), Vector3(7.5, 0.0, 6.9), Vector3(6.1, 0.0, 7.0), Vector3(4.5, 0.0, 8.3), Vector3(3.1, 0.0, 8.35), Vector3(2.6, 0.0, 8.2)])
## One step nearer, to be measured.
@export var tullys_mark := Vector3(2.05, 0, 8.15)

## The host's.
var _chat: Chat
## Who stands there, and what is said to them, on both machines.
var _whom: Player
var _number := 0
var _said_here: Array = []
var _heard_here := &""
## Something is still to be said.
var _talking := false
var _speaker: Survivor
var _line := &""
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
	Coop.partner_left.connect(_on_left)

## Host: it was Moss who stood there.
func _on_left() -> void:
	if _number:
		_stop()

func use_point() -> Vector3:
	return to_global(Vector3(0, 1.45, -0.05))

## What there is to say to this player: Moss's own measuring first, else what this visit has for whoever asks.
func _section(player: Player) -> StringName:
	return &"moss" if Coop.number(player) and not Game.flag(&"measured_moss") else People.stage()

func _lines(of: StringName) -> Array:
	var sets := People.conversations(SECTION, of)
	return sets[0] if sets else []

func can_use(player: Player) -> bool:
	return super(player) and _wanted(player)

## Whether Mr Lamb has something for this player, and time.
func _wanted(player: Player) -> bool:
	var lamb := People.find(get_tree(), &"lamb")
	var of := _section(player)
	# A visit's words go to Marlow until there is a mark for Marlow, so that Moss cannot use up the turn of the two
	if Coop.number(player) and of != &"moss" and not Game.flag(&"measured_marlow"):
		return false
	return not _on and not Game.flag("measured_" + of) and not _lines(of).is_empty() and lamb != null and not lamb.startled and not lamb.strolling

func _use(player: Player) -> void:
	if not playing():
		Coop.ask(self, &"stand")

func coop_asked(player: Player, what: StringName, _value: Variant) -> void:
	if what == &"stand":
		if _wanted(player) and not Chat.busy():
			_begin(player)
	elif _on and player == _whom:
		if what == &"next" and is_instance_valid(_chat):
			_chat.next()
			_hurry()
		elif what == &"leave":
			_stop()

func _begin(player: Player) -> void:
	var of := _section(player)
	_chat = Chat.start(People.find(get_tree(), &"lamb"), player, _lines(of))
	if not _chat:
		return
	_chat.reach = 20.0
	_chat.finished.connect(_done_measuring)
	_chat.ended.connect(func() -> void:
		if _on:
			Coop.tell(self, &"said")
			if _last <= 0.0:
				_stop())
	_chat.not_yet = _wait_for_tully
	Coop.tell(self, &"begin", [Coop.number(player), of])

## Host: whoever stood there has gone, or all is said.
func _stop() -> void:
	if not _on:
		return
	Coop.tell(self, &"end")
	if is_instance_valid(_chat) and Chat.current == _chat:
		_chat.stop()
	_chat = null

func _opened() -> void:
	_aim = to_global(Vector3(0, 1.45, -4.0))
	_lamp = guest.view.lamp_on
	guest.view.lamp_on = false
	guest.view.lamp_low = LAMP_LOW
	# Turned round and stood up straight, so that this is also where the player is afterwards.
	guest.place(Transform3D(global_basis.orthonormalized(), to_global(Vector3(0, 0, -OUT))))
	hint.set_text("{fire} Go on      {interact} Step away", 22)

func _closed() -> void:
	if is_instance_valid(guest):
		guest.view.lamp_on = _lamp
		guest.view.lamp_low = 0.0
	if _on:
		Coop.ask(self, &"leave")

## Of two, both see them come and go.
func coop_told(what: StringName, value: Variant) -> void:
	match what:
		&"begin":
			_heard_here = value[1]
			_said_here = _lines(value[1])
			_number = value[0]
			_whom = null
			for p in Coop.players():
				if Coop.number(p) == _number:
					_whom = p
			_last = 0.0
			_talking = true
			_speaker = null
			_line = &""
			_come()
			if Coop.mine(_whom):
				super._use(_whom)
		&"hurry":
			# Not the one step up to be measured
			if _on and is_instance_valid(_tully) and _tully.position.distance_to(tullys_mark) > 1.0:
				_tully.hurry(HURRY)
		&"said":
			_talking = false
		&"written":
			_write_down()
		&"end":
			if _on:
				_go()
				leave()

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
	if not _said_here.any(func(l: Dictionary) -> bool: return l.who == "tully"):
		_tully = null
	if _tully:
		_tully.body.learn(TULLY_CLIPS)
		# He may still be on his way home from the last time: from where he is, and not from the jukebox
		var way := tullys_way.duplicate()
		while way.size() > 1 and way[0].distance_to(tullys_mark) > _tully.position.distance_to(tullys_mark):
			way.remove_at(0)
		_tully.stroll(way, false, HURRY if _said_here[0].who == "tully" else TRUNDLE)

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
	if line == _said_here[0] and _tully.position.distance_to(tullys_mark) < CALLING:
		return false
	_hurry()
	return true

func _hurry() -> void:
	if not _hurried:
		_hurried = true
		Coop.tell(self, &"hurry")

func _on_line(id: StringName) -> void:
	_line = id
	_speaker = People.find(get_tree(), StringName(Story.find_line(id).get("who", "")))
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
	while is_inside_tree() and is_instance_valid(_lamb) and _lamb.strolling:
		await get_tree().physics_frame
	if _on or not is_inside_tree():
		return
	for part in _tape:
		if is_instance_valid(part):
			part.queue_free()
	_tape = []

func _done_measuring() -> void:
	Game.set_flag("measured_" + _heard_here)
	if _number == 0:
		Game.set_flag(&"measured_marlow")
	Coop.tell(self, &"written")

## The register is on each machine.
func _write_down() -> void:
	HouseSound.play(&"pencil", self)
	var known := Game.measured_so_far()
	for who: StringName in [&"moss" if _number else &"marlow"] + ON_THE_DOOR:
		if String(who) not in known and (who not in People.RESCUED or People.saved(who)):
			Game.measure(who)

func leave(at_once := false) -> void:
	if current == self and is_instance_valid(guest):
		_from = guest.view.camera.global_transform
	super(at_once)

func _tick(delta: float) -> void:
	if _talking:
		if yes():
			Coop.ask(self, &"next")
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
		if _talking and is_instance_valid(_speaker) and _speaker.is_inside_tree():
			face = _speaker
		want = face.global_position + Vector3.UP * face.body.tall * 0.88
		if is_instance_valid(_tully) and (_talking and _line in [&"msr_10", &"msr_11"] or _last > 0.0):
			# Between his face and his feet, with Mr Lamb still in the corner
			want = _tully.global_position.lerp(_lamb.global_position, 0.25) + Vector3.UP * 0.5
	_aim = _aim.lerp(want, 1.0 - exp(-2.2 * get_process_delta_time()))
	return Transform3D(Basis.looking_at(_aim - eyes), eyes)

func _lens() -> float:
	return 62.0
