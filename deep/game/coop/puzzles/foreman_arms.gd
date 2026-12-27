class_name ForemanArms extends CoopPiece
# What two can do to the Foreman with the Line, over and above the fight as it is. With an arm plate torn off, the lug it sat
# on is bare, and holds a hook. Hold the Line with a pillar between him and you, or make it fast to a pillar's ring, and he
# pulls himself to his knees: open, for as long as it takes to get up. Then he goes for the other one. With no pillar in the
# way nobody holds him: your feet slip. A lug that has brought him down is good again only after a while.

const SIDES: Array[StringName] = [&"arm_l", &"arm_r"]
const KNEEL := 4.2
const AGAIN := 20.0
const GRUDGE := 9.0
## Metres he has to stretch it, and for how long.
const STRAIN := 0.15
const HOLD := 0.3

var him: Foreman
var rings: Array[LineRing] = []
var rest := [0.0, 0.0]

var _pull := 0.0
var _grudge := 0.0

func _ready() -> void:
	super()
	him = get_parent()
	process_physics_priority = 6	# after the Line has been measured
	for side in SIDES:
		var ring := LineRing.new()
		ring.name = String(side)
		ring.hide()
		add_child(ring)
		rings.append(ring)

func state() -> Variant:
	return [rest[0] > 0.0, rest[1] > 0.0]

func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	pass

func take(value: Variant, _now: bool) -> void:
	for i in 2:
		rest[i] = float(value[i])

## The far end of a line that is hooked to this lug, or "".
func _far_end(line: CoopLine, i: int) -> String:
	if not is_instance_valid(line) or not line.strung() or line.points.size() < 2:
		return ""
	var key := rings[i].key()
	return "" if key not in line.ends else (line.ends[1] if line.ends[0] == key else line.ends[0])

static func _strained(line: CoopLine) -> bool:
	return line.locked and line.used > line.length + STRAIN

## Something between him and the hands that hold, or the pillar itself at the far end.
static func _round_a_pillar(line: CoopLine, end: String) -> bool:
	return line.points.size() > 2 or not end.begins_with("@")

func run(delta: float) -> void:
	for i in 2:
		rest[i] = maxf(rest[i] - delta, 0.0)
	if _grudge > 0.0:
		_grudge -= delta
		if _grudge <= 0.0:
			him.senses.grudge = null
	var line := CoopLine.current
	var pulled := false
	for i in 2:
		var end := _far_end(line, i)
		if not end:
			continue
		if not him.alive or rest[i] > 0.0:
			line.act(&"stow", 0, null)
			return
		if line.firm(end) and _strained(line) and _round_a_pillar(line, end):
			pulled = true
			_pull += delta
			if _pull > HOLD and him.brought_down(KNEEL):
				rest[i] = AGAIN
				var other := Pair.by_slot(1 - int(end.substr(1))) if end.begins_with("@") else null
				if Pair.is_up(other):
					him.senses.grudge = other
					_grudge = KNEEL + GRUDGE
				line.act(&"stow", 0, null)
				changed.emit()
				return
	if not pulled:
		_pull = 0.0

func follow(_delta: float) -> void:
	if not is_instance_valid(him):
		return
	for i in 2:
		var ring := rings[i]
		ring.visible = him.alive and him.lost.has(StringName("plate_" + SIDES[i])) and rest[i] <= 0.0
		if ring.visible:
			var out := (him.global_basis.x * (1.0 if him.to_local(him.model.part_position(StringName("core_" + SIDES[i]))).x > 0.0 else -1.0))
			ring.global_position = him.model.part_position(StringName("core_" + SIDES[i])) + out * 0.3
			ring.global_basis = Basis.looking_at(out, Vector3.UP)
	_slip()

## Nobody on their own two feet holds back something this heavy.
func _slip() -> void:
	var line := CoopLine.current
	for i in 2:
		var end := _far_end(line, i)
		if not end.begins_with("@") or not _strained(line) or _round_a_pillar(line, end):
			continue
		var who := Pair.by_slot(int(end.substr(1))) as Player
		if not who or not Pair.is_local(who):
			continue
		var tool := LineTool.of(who)
		if tool and tool.braced:
			tool.brace(false)
			var way := (rings[i].global_position - who.global_position) * Vector3(1, 0, 1)
			who.velocity += way.normalized() * 5.0
			Sfx.play(&"grapple_reel", who.global_position)
			if who.controlled:
				Settings.rumble(0.6, 0.8, 0.2)
