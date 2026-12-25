class_name PuzzleLamp extends Interactable
# The yellow lamp. Where it burns nothing will hurt you. Asking Tully is done here, in every room alike.
# Origin at the foot; `hangs` turns it into a hanging lantern with the origin at the hook.

@export var energy := 2.6
@export var reach := 7.5
@export var hangs := false
@export var shadow := true

var fixture: LightFixture
var _flame: StandardMaterial3D
var _base := 1.0

func _ready() -> void:
	super()
	var point := Node3D.new()
	point.name = "UsePoint"
	var y := -0.42 if hangs else 0.2
	point.position.y = y
	add_child(point)
	_point = point
	_model(y - 0.2)
	fixture = LightFixture.new()
	fixture.kind = "fill"
	fixture.color = PuzzleLook.YELLOW
	fixture.energy = energy
	fixture.reach = reach
	fixture.fog = 0.8
	fixture.shadow = "on" if shadow else "off"
	fixture.position.y = y + 0.02
	add_child(fixture)
	# The lamp's own cage must not blot out the room.
	fixture.light.light_specular = 0.6

func _model(y: float) -> void:
	var m := Mold.new()
	m.lathe("brass", [Vector2(0, 0), Vector2(0.085, 0), Vector2(0.09, 0.012), Vector2(0.082, 0.03), Vector2(0.06, 0.045), Vector2(0.055, 0.075), Vector2(0.06, 0.085)], Vector3(0, y, 0), 20)
	m.lathe("brass", [Vector2(0.06, 0.29), Vector2(0.07, 0.3), Vector2(0.045, 0.335), Vector2(0.03, 0.35), Vector2(0.03, 0.375), Vector2(0, 0.38)], Vector3(0, y, 0), 20)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		m.tube("brass", [Vector3(0, y + 0.08, 0) + out * 0.058, Vector3(0, y + 0.13, 0) + out * 0.078, Vector3(0, y + 0.24, 0) + out * 0.078, Vector3(0, y + 0.295, 0) + out * 0.062], 0.0035, 6)
	m.tube("brass", _bow(y + 0.36, 0.05, 0.075), 0.004, 6)
	if hangs:
		m.tube("steel_dark", [Vector3.ZERO, Vector3(0, y + 0.43, 0)], 0.006, 6)
	var cage := m.build(self, "Case")
	cage.find_children("*", "MeshInstance3D", true, false).map(func(n: MeshInstance3D) -> void: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_flame = PuzzleLook.glow(PuzzleLook.YELLOW, 1.6, true)
	_flame.albedo_color = Color("ffcf70")
	var g := Mold.new()
	g.lathe("", [Vector2(0.045, 0.085), Vector2(0.066, 0.13), Vector2(0.068, 0.2), Vector2(0.05, 0.27), Vector2(0.04, 0.292)], Vector3(0, y, 0), 18)
	var glass := g.build(self, "Glass", {"": _flame})
	for n: MeshInstance3D in glass.find_children("*", "MeshInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _bow(y: float, radius: float, height: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 9:
		var a := PI * i / 8.0
		out.append(Vector3(cos(a) * radius, y + sin(a) * height, 0))
	return out

func _process(_delta: float) -> void:
	# A small live flame.
	var t := Time.get_ticks_msec() * 0.001
	var f := 0.94 + 0.05 * sin(t * 2.3 + position.x) + 0.03 * sin(t * 7.1)
	_flame.emission_energy_multiplier = 1.6 * f * _base
	fixture.base_energy = energy * f * _base

## The answer was found: it burns up warmly and stays a little brighter.
func swell(now := false) -> void:
	if now:
		_base = 1.25
		return
	PuzzleSound.play(&"lamp_swell", use_point(), 0.0, 1.0, 8.0)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "_base", 1.9, 0.9)
	tween.tween_property(self, "_base", 1.25, 2.6)

# ---- asking ------------------------------------------------------------

func _puzzle() -> QuietPuzzle:
	var node: Node = self
	while node and not node is QuietPuzzle:
		node = node.get_parent()
	return node as QuietPuzzle

func can_use(player: Player) -> bool:
	var p := _puzzle()
	if not p or p.is_solved or p.helping or p.aimed and Coop.mine(player):
		return false
	hold_time = 0.8 if p.hints >= 4 else 0.0
	return super(player)

func prompt(_player: Player) -> String:
	var p := _puzzle()
	return ("Hold {interact} " if p.hints >= 4 else "{interact} ") + p.ask_prompt()

func _use(_player: Player) -> void:
	PuzzleSound.play(&"radio", use_point(), -6.0)
	_puzzle().ask()
