class_name YardBore
# Where the Switchyard's rails go: a bore in the rock behind each end wall. Nobody gets in: the wall stays solid from corner to corner,
# and what stands in the mouth shows it. West the line runs on, round a bend, with a train on it. East the roof has come down.
# Their rock and their lamps have a layer of their own, so that no light of the yard shines through the wall into them, nor back.

const LAYER := 1 << 11
const ROCK := "res://levels/l2_workings/materials/red_rock.tres"
const STONE := "res://levels/l2_workings/kit/rock_c.res"
## The mouth in the end wall.
const WIDE := 2.6
const HIGH := 2.7
## Half the width of a bore, the height of its walls and of its roof.
const HALF := 1.75
const SPRING := 1.7
const CROWN := 3.2
const STEP := 0.45
## Its rock begins at the back of the yard's wall.
const FROM := Shell.THICK - 0.01
const GAUGE := 0.42

var room: SwitchyardPuzzle
var title: String
var parent: Node3D
## West is -1.
var dir: float
var long: float
## How far it runs before it bends, towards the yard's far wall, and how sharply.
var straight: float
var radius: float
var _noise := FastNoiseLite.new()

static func to_west(on: SwitchyardPuzzle) -> YardBore:
	return YardBore.new(on, "west", -1.0, 23.0, 5.0, 11.0)

static func to_east(on: SwitchyardPuzzle) -> YardBore:
	return YardBore.new(on, "east", 1.0, 11.0, 3.0, 16.0)

func _init(on: SwitchyardPuzzle, name: String, way: float, length: float, first: float, bend: float) -> void:
	room = on
	title = name
	dir = way
	long = length
	straight = first
	radius = bend
	_noise.seed = 7 if way < 0.0 else 12
	_noise.frequency = 0.45
	_noise.fractal_octaves = 4

static func build(on: SwitchyardPuzzle) -> void:
	to_west(on)._west()
	to_east(on)._east()

## Crushed stone along the rails of the yard itself, a hand high between the sleepers and trodden out to nothing beside them.
static func ballast(on: SwitchyardPuzzle) -> void:
	var b := to_west(on)
	b._noise.seed = 3
	b._noise.frequency = 0.9
	var grid := []
	for i in 97:
		var x := -12.1 + 24.2 * i / 96.0
		var bow := on._bow(x / on._long + 0.5)
		var row := []
		for k in 33:
			var z := lerpf(-3.1, 3.1, k / 32.0)
			var p := Vector3(x, 0, SwitchyardPuzzle.MIDDLE + z)
			var near := minf(absf(z - bow), absf(z + bow))
			var high := lerpf(-0.045, 0.062, smoothstep(1.55, 0.85, near + 0.5 * b._noise.get_noise_3dv(p))) + 0.03 * b._noise.get_noise_3dv(p * 3.0)
			# Under the plate of the weighbridge it lies lower
			row.append(p + Vector3.UP * (minf(high, 0.02) if absf(x - on.on_rails(-1.0, "M").x) < 1.45 and absf(z) < 1.3 else high))
		grid.append(row)
	var m := Mold.new()
	b._skin(m, grid, func(_s: float, _k: float) -> Vector3: return Vector3(0, 40, SwitchyardPuzzle.MIDDLE), 1.0)
	m.build(on, "Ballast", {bore = load(ROCK)})

## In the Workings the rock of the level closes in just behind the yard's walls. What of it hangs in the mouth is left out.
func _open_rock() -> void:
	var level := room.get_parent()
	while level and not level is Level:
		level = level.get_parent()
	if not level:
		return
	var from := 12.0 + Shell.THICK
	var hole := AABB(Vector3(from if dir > 0.0 else -from - 2.5, -0.6, SwitchyardPuzzle.MIDDLE - HALF - 0.5), Vector3(2.5, CROWN + 1.2, HALF * 2.0 + 1.0))
	for rock: MeshInstance3D in level.find_children("Chunk_*", "MeshInstance3D", true, false):
		var here := room.global_transform.affine_inverse() * rock.global_transform
		if not rock.mesh or not (here * rock.mesh.get_aabb()).intersects(hole):
			continue
		var cut := ArrayMesh.new()
		for i in rock.mesh.get_surface_count():
			var part := rock.mesh.surface_get_arrays(i)
			var at_: PackedVector3Array = part[Mesh.ARRAY_VERTEX]
			var corners: PackedInt32Array = part[Mesh.ARRAY_INDEX]
			part[Mesh.ARRAY_INDEX] = _clear_of(hole, here, at_, corners)
			cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part, [], {}, rock.mesh.surface_get_format(i))
			cut.surface_set_material(i, rock.mesh.surface_get_material(i))
		rock.mesh = cut
	# and the plain faces by which the engine leaves out what is behind rock
	for rock: OccluderInstance3D in level.find_children("*", "OccluderInstance3D", true, false):
		var plain := rock.occluder as ArrayOccluder3D
		if plain:
			var here := room.global_transform.affine_inverse() * rock.global_transform
			var kept := _clear_of(hole, here, plain.vertices, plain.indices)
			if kept.size() < plain.indices.size():
				var cut := ArrayOccluder3D.new()
				cut.set_arrays(plain.vertices, kept)
				rock.occluder = cut

func _clear_of(hole: AABB, here: Transform3D, points: PackedVector3Array, corners: PackedInt32Array) -> PackedInt32Array:
	var kept := PackedInt32Array()
	for t in range(0, corners.size(), 3):
		var box := AABB(here * points[corners[t]], Vector3.ZERO).expand(here * points[corners[t + 1]]).expand(here * points[corners[t + 2]])
		if not hole.intersects(box.grow(0.001)):
			kept.append_array(corners.slice(t, t + 3))
	return kept

## The bore and the wall round its mouth hide what lies behind them, as the rock did that was cut: the engine leaves it undrawn.
func _hide_behind() -> void:
	const OUT := HALF + 0.42
	const TOP := CROWN + 0.4
	const UNDER := -0.25
	var points := PackedVector3Array()
	var corners := PackedInt32Array()
	var sheet := func(four: Array) -> void:
		for k: int in [0, 1, 2, 0, 2, 3]:
			corners.append(points.size() + k)
		points.append_array(PackedVector3Array(four))
	var ring := func(s: float) -> Array:
		return [at(s, -OUT, UNDER), at(s, -OUT, TOP), at(s, OUT, TOP), at(s, OUT, UNDER)]
	var parts := ceili((long - FROM) / 1.5)
	for i in parts:
		var near: Array = ring.call(lerpf(FROM, long, float(i) / parts))
		var far: Array = ring.call(lerpf(FROM, long, float(i + 1) / parts))
		for k in 4:
			sheet.call([near[k], near[(k + 1) % 4], far[(k + 1) % 4], far[k]])
	sheet.call(ring.call(long))
	var wall := func(z: float, z_to: float, y: float) -> void:
		var x := dir * (12.0 + FROM)
		sheet.call([Vector3(x, y, z), Vector3(x, 7.0, z), Vector3(x, 7.0, z_to), Vector3(x, y, z_to)])
	wall.call(-16.0, SwitchyardPuzzle.MIDDLE - OUT, 0.0)
	wall.call(SwitchyardPuzzle.MIDDLE + OUT, 0.0, 0.0)
	wall.call(SwitchyardPuzzle.MIDDLE - OUT, SwitchyardPuzzle.MIDDLE + OUT, TOP)
	var hides := OccluderInstance3D.new()
	hides.name = "Hides"
	hides.occluder = ArrayOccluder3D.new()
	(hides.occluder as ArrayOccluder3D).set_arrays(points, corners)
	parent.add_child(hides)

func _begin() -> void:
	parent = Node3D.new()
	parent.name = "Bore" + title.capitalize()
	room.add_child(parent)
	_open_rock()
	_hide_behind()

# ---- where it goes -----------------------------------------------------

func _turn(s: float) -> float:
	return maxf(s - straight, 0.0) / radius

func at(s: float, off := 0.0, y := 0.0) -> Vector3:
	var t := _turn(s)
	var x := 12.0 + minf(s, straight) + radius * sin(t)
	return Vector3(dir * (x + off * sin(t)), y, SwitchyardPuzzle.MIDDLE - radius * (1.0 - cos(t)) + off * cos(t))

## A thing that runs along its own Z, stood on the line.
func on_line(s: float, off := 0.0, y := 0.0) -> Transform3D:
	var t := _turn(s)
	return Transform3D(Basis.looking_at(Vector3(-dir * cos(t), 0, sin(t))), at(s, off, y))

func _line(from: float, to: float, off: float, y: float, step := 0.4) -> Array:
	var out := []
	var n := ceili((to - from) / step)
	for i in n + 1:
		out.append(at(lerpf(from, to, float(i) / n), off, y))
	return out

# ---- its rock ----------------------------------------------------------

func _rock(m: Mold) -> void:
	var rings := ceili((long - FROM) / STEP)
	const ROUND := 26
	var walls := []
	# The ground goes on under the wall, to the yard's own
	var floors := [_ground(0.01)]
	for i in rings + 1:
		var s := FROM + STEP * i
		var row := []
		for j in ROUND + 1:
			var a := PI * j / ROUND
			var o := cos(a)
			# Upright to the spring of the arch, then round
			var y := sin(a) * CROWN * 1.25
			if y > SPRING:
				y = SPRING + (CROWN - SPRING) * sin((y - SPRING) / (CROWN * 1.25 - SPRING) * PI * 0.5)
			var close := sqrt(maxf(1.0 - pow(maxf(y - SPRING, 0.0) / (CROWN - SPRING), 2.0), 0.0))
			var off := signf(o) * HALF * (close if y > SPRING else 1.0) if j != ROUND / 2 else 0.0
			var p := at(s, off, y)
			var n := _noise.get_noise_3dv(p) * 0.5 + 0.5
			if i == 0:
				n = 0.0
			var out := (at(s, signf(off), 0.0) - at(s)) * (1.0 if y < SPRING else 0.6) + Vector3.UP * (0.0 if y < SPRING else 0.8)
			row.append(p + out * 0.42 * n if j != 0 and j != ROUND else p + out * 0.42 * n + Vector3.DOWN * 0.15)
		walls.append(row)
		floors.append(_ground(s))
	_skin(m, walls, func(s: float, _k: float) -> Vector3: return at(s, 0.0, 1.4), 0.0)
	_skin(m, floors, func(s: float, k: float) -> Vector3: return at(s, 0.0, 9.0), 1.0)

func _ground(s: float) -> Array:
	var row := []
	for k in 13:
		var off := lerpf(-HALF - 0.45, HALF + 0.45, k / 12.0)
		var p := at(s, off, 0.0)
		# Never lower than the foot of the wall
		row.append(p + Vector3.UP * maxf(0.05 * _noise.get_noise_3dv(p * 3.0) + 0.05 * smoothstep(1.3, 0.8, absf(off)) + 0.2 * smoothstep(1.2, 1.9, absf(off)), 0.01))
	return row

## A sheet of rock through a grid of points, seen from where `eye` says. `foot` 1 for floors. It grows darker inwards.
func _skin(m: Mold, grid: Array, eye: Callable, foot: float) -> void:
	var b := m._bag("bore")
	var last := grid.size() - 1
	var side := (grid[0] as Array).size() - 1
	var normals := []
	for i in last + 1:
		var row := []
		for j in side + 1:
			var along: Vector3 = grid[mini(i + 1, last)][j] - grid[maxi(i - 1, 0)][j]
			var across: Vector3 = grid[i][mini(j + 1, side)] - grid[i][maxi(j - 1, 0)]
			var n := along.cross(across).normalized()
			row.append(n if n.dot(eye.call(i * STEP, 0.0) - grid[i][j]) > 0.0 else -n)
		normals.append(row)
	for i in last:
		for j in side:
			var from := b.v.size()
			var q := [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
			m._quad(b, q, [normals[i][j], normals[i][j + 1], normals[i + 1][j + 1], normals[i + 1][j]], [0, 0, 0, 0])
			for v in range(from, b.v.size()):
				var ahead := absf(b.v[v].x) - 12.0
				b.c[v] = Color(0.25, 0, 0, lerpf(0.7, 0.3, clampf(ahead / 14.0, 0.0, 1.0)))
				b.u[v] = Vector2(0.2, foot * 0.5)

# ---- what men put into it ----------------------------------------------

## Sleepers and rails, on from where the yard's own leave off.
func _track(m: Mold, from: float, to: float) -> void:
	m.grime = 0.45
	var s := from
	while s < to:
		m.block("wood_dark", Vector3(1.35, 0.08, 0.2), on_line(s + 0.28, 0.0, 0.055), 0.012)
		s += 0.564
	for off: float in [-GAUGE, GAUGE]:
		m.tube("steel", _line(from, to, off, 0.135, 0.3), 0.032, 6)

func _stand(kit: String, s: float, off := 0.0, turn := 0.0) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = kit.get_file().get_basename().to_pascal_case()
	piece.mesh = load(kit if kit.begins_with("res://") else "res://world/kit/%s.res" % kit)
	piece.transform = on_line(s, off) * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
	parent.add_child(piece, true)
	return piece

## A lamp in its cage under the roof timber at `s`.
func _lamp(s: float, energy: float, reach := 5.5) -> LightFixture:
	var lamp := LightFixture.new()
	lamp.kind = "caged"
	lamp.color = Color("ffbe7c")
	lamp.energy = energy
	lamp.reach = reach
	lamp.shadow = "off"
	lamp.position = at(s, -0.25, 2.83)
	parent.add_child(lamp)
	return lamp

## Two pipes and a slack cable along the walls, hung from the timbers.
func _services(m: Mold, to: float, hung: Array) -> void:
	m.grime = 0.4
	m.tube("rust", _line(FROM + 0.02, to, -1.33, 2.05), 0.075, 10)
	m.tube("steel_dark", _line(FROM + 0.02, to, -1.36, 1.8), 0.045, 8)
	for s: float in hung:
		m.block("steel_dark", Vector3(0.22, 0.05, 0.06), on_line(s, -1.4, 1.957), 0.008)
		m.lathe("rust", [Vector2(0.075, -0.05), Vector2(0.12, -0.05), Vector2(0.12, 0.05), Vector2(0.075, 0.05)], Mold.along(at(s + 0.7, -1.33, 2.05), at(s + 0.8) - at(s + 0.7)), 12)
	for i in hung.size() - 1:
		var wire := []
		for k in 9:
			var t := k / 8.0
			wire.append(at(lerpf(hung[i], hung[i + 1], t), 1.1, 2.62 - 0.22 * sin(PI * t)))
		m.tube("rubber", wire, 0.016, 6)

func _finish(m: Mold) -> void:
	m.build(parent, "Bore", {bore = load(ROCK), tail = PuzzleLook.glow(Color("ff3a20"), 3.0)})
	for g: GeometryInstance3D in parent.find_children("*", "GeometryInstance3D", true, false):
		g.layers = LAYER
		# None of its lamps throws shadows, and the yard's do not reach it
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lamp: LightFixture in parent.find_children("*", "LightFixture", true, false):
		lamp.light.light_cull_mask = LAYER

## West: the main haulage, lamp after lamp into the bend, where a train stands with its tail lamp lit.
func _west() -> void:
	_begin()
	var m := Mold.new()
	_rock(m)
	_track(m, -0.02, long - 0.3)
	var sets := [1.3, 3.9, 6.5, 9.1, 11.7, 14.3, 16.9, 19.5]
	for i in sets.size():
		_stand("mine_set_timber", sets[i])
	for i in 5:
		_lamp(sets[i], [4.6, 3.8, 3.0, 2.0, 1.0][i])
	_services(m, long - 0.1, sets)
	const TRAIN := 11.0
	for i in 4:
		_stand("minecart_ore", TRAIN + 2.12 * i, 0.0, PI * (i % 2))
	# The lamp that says where a train ends
	m.block("steel_dark", Vector3(0.1, 0.16, 0.34), on_line(TRAIN - 0.95, 0.36, 1.12), 0.01)
	m.drum("tail", 0.045, 0.012, Mold.along(at(TRAIN - 1.12, 0.36, 1.13), at(TRAIN - 1.6) - at(TRAIN - 1.1)), 14)
	# Past the last lamp nothing is to be made out any more
	m.block("window_dark", Vector3(5.0, 4.4, 0.1), on_line(long - 0.1, 0.0, 1.8), 0.0)
	_finish(m)

## East: three sets in, the roof lies on the rails.
func _east() -> void:
	_begin()
	var m := Mold.new()
	_rock(m)
	_track(m, -0.02, 8.6)
	for s: float in [1.2, 3.6]:
		_stand("mine_set_timber", s)
	_stand("mine_set_broken", 6.0)
	_services(m, 7.6, [1.2, 3.6, 5.8])
	_fall(m)
	_lamp(1.2, 2.6, 6.0)
	_lamp(3.6, 2.6, 6.0)
	_finish(m)

func _fall(m: Mold) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var grid := []
	var from := 5.2
	for i in 15:
		var row := []
		for k in 13:
			var off := lerpf(-2.3, 2.3, k / 12.0)
			var s := from + STEP * i
			var p := at(s, off)
			var high := 3.9 * smoothstep(5.6, 9.8, s + 1.1 * _noise.get_noise_3dv(p * 1.3) + 0.35 * absf(off))
			row.append(p + Vector3.UP * (high + 0.3 * _noise.get_noise_3dv(p * 3.0) * smoothstep(0.0, 0.5, high) - 0.12))
		grid.append(row)
	_skin(m, grid, func(_s: float, _k: float) -> Vector3: return at(4.0, 0.0, 9.0), 1.0)
	for i in 16:
		var s := r.randf_range(6.2, 8.8)
		var off := r.randf_range(-1.4, 1.4)
		var p := at(s, off)
		var high := 3.9 * smoothstep(5.6, 9.8, s + 1.1 * _noise.get_noise_3dv(p * 1.3) + 0.35 * absf(off))
		var stone := _stand(STONE, s, off, r.randf() * TAU)
		stone.position.y = high - 0.05
		stone.rotation.x = r.randf_range(-0.7, 0.7)
		stone.scale = Vector3.ONE * r.randf_range(0.45, 1.05)
	# What it brought down with it
	m.grime = 0.5
	m.tube("wood_dark", [at(6.4, -1.2, 0.25), at(8.3, 0.7, 2.3)], 0.13, 9)
	m.tube("wood_dark", [at(5.9, 1.1, 0.12), at(7.6, 0.1, 1.1)], 0.11, 9)
	m.block("wood", Vector3(0.24, 0.05, 1.7), on_line(6.7, 0.5, 0.75) * Transform3D(Basis.from_euler(Vector3(0.5, 0.6, 0.2)), Vector3.ZERO), 0.008)
