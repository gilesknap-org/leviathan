class_name FeverCanal extends Node3D
# The vein ride. Clots drift down the branches of the canal and can be stood on; one leans to the side the player stands
# on, and that side decides the branch at a fork. Paths come from body.py, a point about every metre along the surface.

## name -> [[x, y, z], ...]
@export var paths := {}
## Where riders wait and where the great valve stands, as metres along `spring` and `lock`.
@export var dock_at := 24.0
@export var valve_at := 6.0
@export var basin := Vector3(29, -6, -57)
@export var clots := 8

const NEXT := {spring = ["rapids", "slow"], rapids = ["lock"], slow = ["lock"], lock = ["pipes", "fine"], pipes = ["basin"], fine = ["basin"], basin = []}
const SPEED := {spring = 4.6, rapids = 8.6, slow = 3.6, lock = 3.8, pipes = 5.6, fine = 4.6, basin = 3.0}
const HERE := "res://levels/l4_fever/"

signal boarded(clot: FeverClot)
signal entered(branch: String)

var valve: FeverValve
var rafts: Array[FeverClot] = []
var _line := {}
var _length := {}
var _cells: MultiMeshInstance3D
var _drift: Array[Dictionary] = []

func _ready() -> void:
	for id: String in paths:
		var line := PackedVector3Array()
		for p: Array in paths[id]:
			line.append(Vector3(p[0], p[1], p[2]))
		_line[id] = line
		var l := 0.0
		for i in line.size() - 1:
			l += line[i].distance_to(line[i + 1])
		_length[id] = l
	var route: Array[String] = ["spring", "rapids", "lock", "pipes"]
	for i in clots:
		var c := FeverClot.new()
		c.name = "Clot%d" % i
		c.canal = self
		c.branch = "spring" if i < 3 else ["rapids", "slow", "slow", "pipes", "fine", "rapids"][(i - 3) % 6]
		c.along = [dock_at - 0.5, 8.0, 52.0][i] if i < 3 else fposmod(i * 17.0, _length[c.branch] - 4.0)
		add_child(c)
		rafts.append(c)
	if DisplayServer.get_name() != "headless":
		_make_cells()

func length(branch: String) -> float:
	return _length[branch]

## Position on the surface and direction of flow.
func at(branch: String, along: float) -> Array[Vector3]:
	var line: PackedVector3Array = _line[branch]
	var k := clampf(along / _length[branch], 0.0, 1.0) * (line.size() - 1)
	var i := mini(int(k), line.size() - 2)
	var dir := (line[mini(i + 2, line.size() - 1)] - line[maxi(i - 1, 0)]) * Vector3(1, 0, 1)
	return [line[i].lerp(line[i + 1], k - i), dir.normalized()]

## The branch taken by something that leans to `side` (-1 left, 1 right of the flow).
func choose(branch: String, side: float) -> String:
	var ways: Array = NEXT[branch]
	if ways.size() < 2:
		return ways[0] if ways else ""
	var here := at(branch, length(branch))
	var right := here[1].cross(Vector3.UP)
	var a: float = ((at(ways[0], 9.0)[0] as Vector3) - here[0]).dot(right)
	var b: float = ((at(ways[1], 9.0)[0] as Vector3) - here[0]).dot(right)
	return ways[0] if (a > b) == (side > 0.0) else ways[1]

## The current at a point: direction times speed, or zero away from the canal.
func current(point: Vector3) -> Vector3:
	var best := 7.0
	var flow := Vector3.ZERO
	for id: String in _line:
		var line: PackedVector3Array = _line[id]
		for i in range(0, line.size(), 3):
			var d := line[i].distance_to(point)
			if d < best:
				best = d
				flow = at(id, i * _length[id] / (line.size() - 1))[1] * SPEED[id]
	return flow

func _physics_process(_delta: float) -> void:
	var level := Game.level as Level
	if not level or not is_instance_valid(level.player):
		return
	var p := level.player
	# Off a clot the blood pulls at the legs
	if p.motor.water and p.motor.water.get_parent() == self and p.motor.on_ground and not p.motor.wading < 0.25:
		p.motor._push = p.motor._push.lerp(current(p.global_position) * 0.38, 0.2)

func _make_cells() -> void:
	_cells = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load(HERE + "props/cell.res")
	mm.instance_count = 170
	_cells.multimesh = mm
	_cells.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_cells.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cells)
	var ids := _line.keys()
	for i in mm.instance_count:
		var id: String = ids[i % ids.size()]
		_drift.append({branch = id, along = randf() * _length[id], side = randf_range(-3.6, 3.6), size = randf_range(0.16, 0.36), spin = randf() * TAU, rate = randf_range(0.85, 1.2)})

func _process(delta: float) -> void:
	if not _cells:
		return
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	for i in _drift.size():
		var c := _drift[i]
		c.along += SPEED[c.branch] * c.rate * delta
		if c.along > _length[c.branch]:
			c.along = 0.0
		var here := at(c.branch, c.along)
		if here[0].distance_squared_to(cam.global_position) > 3000.0:
			continue
		c.spin += delta * (0.4 + c.size)
		var side := here[1].cross(Vector3.UP)
		var bob := sin(c.spin * 1.7) * 0.06
		var turn := Basis(Vector3.UP, c.spin).rotated(side, 0.35 * sin(c.spin * 0.8 + i)).scaled(Vector3.ONE * c.size)
		_cells.multimesh.set_instance_transform(i, Transform3D(turn, here[0] + side * c.side + Vector3(0, bob, 0)))
