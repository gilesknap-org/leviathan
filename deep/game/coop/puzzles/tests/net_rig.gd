extends Node
# Sits in the level of both processes. On the host it holds the far pilot; on the guest it does what that pilot says, with
# the guest's own player, and reports what its hands are doing.

var pilot := Pilot.new()
var far: Node
var _seen := 0
var _done := 0
var _last_frame := 0
## The longest this machine has stood still since play began, in ms.
static var froze := 0

func _ready() -> void:
	pilot.setup((Game.level as Level).player)
	add_child(pilot)

func coop_told(what: StringName, value: Variant) -> void:
	if not Coop.guest:
		return
	if what == &"tap":
		for id: StringName in value:
			pilot.tap(id)
		return
	pilot.goal = value[0] if value[0] != null else Vector3.INF
	pilot.look = value[1] if value[1] != null else Vector3.INF
	pilot.lean = value[2]
	pilot.stick = value[3]
	pilot.run_to = value[4]
	# The press and the holding arrive as one, or a held button could look like a tap.
	var was := pilot._hold
	pilot._hold = {}
	for id: StringName in value[5]:
		pilot._hold[id] = true
		if not was.has(id):
			pilot.tap(id)
	if value[6] > _seen:
		_seen = value[6]
		pilot._using = CoopWorld.node_at(value[7]) as Interactable
		pilot._use_time = 0.0
	elif value[6] == 0:
		pilot._using = null
	if value[8]:
		var h := CoopWorld.node_at(value[8]) as Handle
		if h and h.holder == null:
			h.grab(pilot.player)

func coop_asked(_player: Player, _what: StringName, value: Variant) -> void:
	far.told.hanging = value[0]
	far.told.braced = value[1]
	far.told.target = _named(value[2])
	far.fork.note = value[3]
	far.fork.target = _named(value[4])
	far.done_id = value[5]

## "me" is the host's own player: the partner, seen from over there.
func _named(path: String) -> Node:
	return (Game.level as Level).player if path == "me" else CoopWorld.node_at(path)

func _name(n: Node) -> String:
	if not is_instance_valid(n):
		return ""
	return "me" if n is Player else CoopWorld.path_of(n)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _last_frame:
		froze = maxi(froze, now - _last_frame)
		if now - _last_frame > 250:
			print("      stood still %d ms, at %s" % [now - _last_frame, pilot.player.global_position])
	_last_frame = now

func _physics_process(_delta: float) -> void:
	if not Coop.guest or Engine.get_physics_frames() % 2:
		return
	if _seen > _done and not pilot.using():
		_done = _seen
	var t := LineTool.of(pilot.player)
	var f := ForkTool.of(pilot.player)
	if t and f:
		Coop.ask(self, &"here", [t.hanging, t.braced, _name(t.target), f.note, _name(f.target), _done], true)
