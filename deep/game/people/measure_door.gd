class_name MeasureDoor extends TableGame
# Stand against the door frame and be measured. Mr Lamb comes over with his tape; the words are
# `chatter.measure.<stage>` in script.json. Heard to the end, it leaves a pencil mark (flag
# measured_marlow) and an entry in the register. Origin on the floor at the foot of the frame, the
# room at -Z. Leaving early costs nothing: it can be asked for again.

const SECTION := &"measure"
## Metres from the wall to the middle of whoever stands against it.
const OUT := 0.42
## Whose marks are on the door, for the register: those who are here, and one who is not.
const ON_THE_DOOR: Array[StringName] = [&"marlow", &"tully", &"olwen", &"kit", &"lamb", &"iri", &"dobbs", &"anselm"]

## Where Mr Lamb stands to do it, and the corner he goes round to get there. In the level's space.
@export var corner := Vector3.ZERO
@export var stand := Vector3.ZERO

var _chat: Chat
var _lamb: Survivor
var _aim := Vector3.ZERO

func _ready() -> void:
	super()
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
	# Turned round and stood up straight, so that this is also where the player is afterwards.
	guest.place(Transform3D(global_basis.orthonormalized(), to_global(Vector3(0, 0, -OUT))))
	hint.set_text("{fire} Go on      {interact} Step away", 22)
	_chat = Chat.start(_lamb, guest, _lines())
	if not _chat:
		leave()
		return
	_chat.reach = 20.0
	_chat.finished.connect(_done_measuring)
	_chat.ended.connect(leave)
	_lamb.stroll([corner, stand])

func _closed() -> void:
	if is_instance_valid(_chat) and Chat.current == _chat:
		_chat.stop()
	_chat = null
	if is_instance_valid(_lamb):
		_lamb.stroll([corner, _lamb.home], true)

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

func _tick(_delta: float) -> void:
	if yes() and is_instance_valid(_chat):
		_chat.next()

## Eyes at the player's own height, back to the frame, following whoever has something to say.
func _seat() -> Transform3D:
	var eyes := to_global(Vector3(0, PlayerMotor.EYE, -OUT))
	var want := _aim
	if is_instance_valid(_lamb):
		var face := _lamb
		if is_instance_valid(_chat) and is_instance_valid(_chat.speaker):
			face = _chat.speaker
		want = face.global_position + Vector3.UP * face.body.tall * 0.88
	_aim = _aim.lerp(want, 1.0 - exp(-2.2 * get_process_delta_time()))
	return Transform3D(Basis.looking_at(_aim - eyes), eyes)

func _lens() -> float:
	return 62.0
