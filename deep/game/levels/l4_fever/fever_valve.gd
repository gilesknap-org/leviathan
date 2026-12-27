class_name FeverValve extends Node3D
# A ring of muscle across a passage. Faces along Z, position is its middle. Opens for good with `flag`, or by itself
# on the beat (`on_beat`), or when told. Shut again by `shut()`.

@export var radius := 3.0
@export var flag := &""
@export var on_beat := false
## Seconds it stays open after a beat.
@export var beat_open := 4.2
@export var sick := false
@export var start_open := false
@export var speed := 0.55

signal opened
signal closed

const HERE := "res://levels/l4_fever/"
var open := 0.0
var want := false
var _shape: CollisionShape3D
var _skin: ShaderMaterial
var _shown := -1.0
var _held := 0.0
## Host: seconds until the other machine hears again that it is being held.
var _say := 0.0

func _ready() -> void:
	add_to_group(&"nav_ignore")
	var body := StaticBody3D.new()
	body.name = "Muscle"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.set_meta(&"surface", &"flesh")
	_shape = CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = radius * 1.15
	disc.height = 0.5
	_shape.shape = disc
	_shape.rotation.x = PI * 0.5
	body.add_child(_shape)
	add_child(body)
	_skin = ShaderMaterial.new()
	_skin.shader = load(HERE + "valve.gdshader")
	_skin.set_shader_parameter(&"noise", load("res://world/textures/noise/noise.webp"))
	_skin.set_shader_parameter(&"veins", load(HERE + "textures/veins.webp"))
	_skin.set_shader_parameter(&"sick", 1.0 if sick else 0.0)
	var m := MeshInstance3D.new()
	m.name = "Skin"
	m.mesh = load(HERE + "props/valve.res")
	m.scale = Vector3(radius, radius, radius)
	m.material_override = _skin
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.extra_cull_margin = 1.0
	add_child(m)
	want = start_open or flag and Game.flag(flag) == true
	open = 1.0 if want else 0.0
	_apply()
	if flag:
		Game.flag_changed.connect(func(id: StringName, value: Variant) -> void:
			if id == flag and value:
				unlock())
	if on_beat:
		_find_beat.call_deferred()

func _find_beat() -> void:
	if WorldFx.current:
		WorldFx.current.beat.connect(func(_s: float) -> void:
			if on_beat:
				unlock()
				_held = beat_open)

func unlock() -> void:
	if not want:
		want = true
		FeverSound.once("valve", self, -2.0, 10.0)

func hold_open() -> void:
	unlock()
	_held = maxf(_held, 0.6)
	if _say <= 0.0:
		_say = 0.25
		Coop.tell(self, &"held")

func coop_told(what: StringName, _value: Variant) -> void:
	if what == &"held" and Coop.guest:
		unlock()
		_held = maxf(_held, 0.8)

func shut() -> void:
	if want:
		want = false
		FeverSound.once("valve", self, 0.0, 12.0)

func _physics_process(delta: float) -> void:
	_say -= delta
	if on_beat and want:
		_held -= delta
		if _held <= 0.0:
			shut()
	var goal := 1.0 if want else 0.0
	if open == goal:
		return
	open = move_toward(open, goal, delta * speed)
	_apply()
	if open == goal:
		(opened if want else closed).emit()

func _apply() -> void:
	if _shape:
		_shape.disabled = open > 0.55
	if _skin and not is_equal_approx(_shown, open):
		_shown = open
		_skin.set_shader_parameter(&"open", smoothstep(0.0, 1.0, open))

func passable() -> bool:
	return open > 0.55
