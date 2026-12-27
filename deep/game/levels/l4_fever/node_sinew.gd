class_name NodeSinew extends CoopPiece
# An infected node for two. When its feeders are gone it opens with a scream, and then folds up again by itself. A sinew runs from
# its petals to a ring of gristle, further off than anybody can reach from the node: it is open for as long as somebody hangs on to
# that ring, and so one holds and the other burns. Whoever is left alone for a while finds it open, as one player does.

## Flag of the node -> where the ring is, on the ground.
const RINGS := {&"l4_garden": Vector3(-54.03, 26.0, 11.3), &"l4_canal": Vector3(17.58, -5.05, -56.8)}
## It stands open for so long at first, so that they see what is inside.
const WELCOME := 5.0
const HIGH := 1.15
## How far open it must be to be burnt.
const ENOUGH := 0.7

var node: FeverNode
## How far the petals are apart, 0 to 1, and the host's word that one is enough.
var spread := 0.0
var one := false

var _alone := 0.0
var _greeting := WELCOME
## Seconds for which somebody really holds it, or one is enough: only then does it burn. What it shows at first is to look at.
var _firm := 0.0
var _held_here := false
var _shown := 0.0
var _was := 0.0
var _wide := false
var _limp := 0.0
var _ring := Handle.new()
var _knob := Node3D.new()
var _line := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _top := Vector3.ZERO
var _rest := Vector3.ZERO

# ---- the truth ---------------------------------------------------------

func state() -> Variant:
	return [snappedf(spread, 0.02), one, _firm > 0.0]

func take(value: Variant, now: bool) -> void:
	spread = value[0]
	one = value[1]
	_held_here = value[2]
	if now:
		_shown = spread

## Whether it is burnt is the level's flag; the rest is the hand of the moment.
func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	pass

func _burnt() -> bool:
	return Game.flag(node.flag) == true

func run(delta: float) -> void:
	_alone = 0.0 if Coop.together() or Game.is_busy() else _alone + delta
	one = not Coop.together() and (one or _alone >= CoopTale.ALONE)
	if _burnt() or not node.is_open:
		return
	_greeting -= delta
	var real := one or hands("Ring") > 0
	_firm = 0.4 if real else maxf(_firm - delta, 0.0)
	_held_here = _firm > 0.0
	var held := real or _greeting > 0.0
	spread = move_toward(spread, 1.0 if held else 0.0, delta * (0.9 if held else 0.7))

# ---- what is seen and heard --------------------------------------------

func follow(delta: float) -> void:
	var on := node.is_open and not _burnt()
	_ring.enabled = on and not one
	_shown = lerpf(_shown, spread, 1.0 - exp(-14.0 * delta))
	node.held_open(spread >= ENOUGH and _held_here)
	node.spread = _shown
	if on and (spread >= ENOUGH) != _wide:
		_wide = not _wide
		FeverSound.once("valve", node, 0.0 if _wide else 3.0, 12.0)
	if is_instance_valid(_ring.holder) and on:
		Settings.rumble(0.12, 0.1 + 0.25 * _shown, 0.1)
	_limp = move_toward(_limp, float(_burnt()), delta * 0.8)
	_light.light_energy = (0.5 + 1.1 * WorldFx.pulse + 1.2 * _shown) * float(on)
	var pull := _shown if on and not one else 0.0
	_knob.position = _rest + (_rest - _top).normalized() * 0.16 * pull
	if absf(pull - _was) > 0.004 or _limp > 0.0 and _limp < 1.0:
		_was = pull
		_draw()

# ---- building ----------------------------------------------------------

func _ready() -> void:
	super()
	var foot: Vector3 = RINGS[node.flag] - node.global_position
	foot = foot.rotated(Vector3.UP, -node.global_rotation.y)
	_rest = foot + Vector3.UP * HIGH
	_top = Vector3(0, 2.0, 0) + (foot * Vector3(1, 0, 1)).normalized() * 0.7
	var m := Mold.new()
	m.grime = 0.0
	# A bent rib out of the ground, and the ring that hangs in its crook
	var away := (foot * Vector3(1, 0, 1)).normalized()
	m.tube("mat_cartilage", Mold.curve([foot + away * 0.34 - Vector3.UP * 0.2, foot + away * 0.42 + Vector3.UP * 0.5, foot + away * 0.3 + Vector3.UP * 1.1, foot + away * 0.06 + Vector3.UP * 1.42], 6), [0.13, 0.12, 0.11, 0.1, 0.095, 0.09, 0.085, 0.08, 0.075, 0.07, 0.065, 0.06, 0.055, 0.05, 0.045, 0.04, 0.035, 0.03, 0.02], 9)
	m.build(self, "Rib")
	_knob.name = "Knob"
	_knob.position = _rest
	add_child(_knob)
	var k := Mold.new()
	k.grime = 0.0
	k.hoop("mat_cartilage", 0.12, 0.028, Mold.along(Vector3.ZERO, away.cross(Vector3.UP)), 24, 8)
	k.build(_knob, "Mesh")
	_ring.name = "Ring"
	_ring.verb = "to keep the node open"
	_ring.extra_reach = 0.4
	_ring.enabled = false
	_ring.position = _rest
	add_child(_ring)
	_light.light_color = Color("ff942e")
	_light.omni_range = 3.2
	_light.light_energy = 0.0
	_light.position = _rest + Vector3.UP * 0.25
	add_child(_light)
	_line.name = "Line"
	_line.material_override = WorldMaterials.find("mat_membrane")
	_line.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_line)
	_draw()

## From the petals to the ring: it hangs when nobody pulls, and lies on the ground when the node is burnt.
func _draw() -> void:
	const PARTS := 18
	const ROUND := 7
	var a := _top.lerp(Vector3(_top.x, 0.1, _top.z), _limp)
	var b := _knob.position - (_rest - _top).normalized() * 0.12
	var sag := lerpf(0.55, 0.03, _was) * (1.0 - _limp) + 0.9 * _limp
	var points := PackedVector3Array()
	for i in PARTS + 1:
		var t := float(i) / PARTS
		var p := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		p.y = maxf(p.y, 0.05)
		points.append(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PARTS + 1:
		var along := (points[mini(i + 1, PARTS)] - points[maxi(i - 1, 0)]).normalized()
		var side := along.cross(Vector3.UP).normalized()
		var up := side.cross(along)
		var thick := lerpf(0.075, 0.03, float(i) / PARTS) * lerpf(1.0, 0.75, _was)
		for j in ROUND + 1:
			var turn := TAU * j / ROUND
			st.set_uv(Vector2(float(j) / ROUND, i * 0.4))
			st.add_vertex(points[i] + (side * cos(turn) + up * sin(turn)) * thick)
	for i in PARTS:
		for j in ROUND:
			var q := i * (ROUND + 1) + j
			for v: int in [q, q + 1, q + ROUND + 1, q + 1, q + ROUND + 2, q + ROUND + 1]:
				st.add_index(v)
	st.generate_normals()
	_line.mesh = st.commit()
