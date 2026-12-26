class_name RopePath extends RefCounted
# Where a taut line runs between two moving points: straight, or bent round the corners of the world.
# A bend is made at the edge that got in the way and let go when the line could run straight past it.

const LIFT := 0.05
const MOST := 8

class Bend:
	var at: Vector3
	## A running ring the line was put through; never let go by itself.
	var ring: Node3D
	func where() -> Vector3:
		return ring.global_position if is_instance_valid(ring) else at

var bends: Array[Bend] = []
var _a := Vector3.INF
var _b := Vector3.INF

func clear() -> void:
	bends.clear()
	_a = Vector3.INF

func thread(ring: Node3D) -> void:
	bends.clear()
	_a = Vector3.INF
	if ring:
		var bend := Bend.new()
		bend.ring = ring
		bends.append(bend)

func points(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array([a])
	for bend in bends:
		out.append(bend.where())
	out.append(b)
	return out

## The bends as they can be sent: INF stands for the ring.
func lay() -> PackedVector3Array:
	var out := PackedVector3Array()
	for bend in bends:
		out.append(Vector3.INF if bend.ring else bend.at.snapped(Vector3.ONE * 0.01))
	return out

func measure_with(lay_: PackedVector3Array, a: Vector3, b: Vector3) -> float:
	return measure(points(a, b) if lay_ == lay() else _bent(lay_, a, b))

func _bent(lay_: PackedVector3Array, a: Vector3, b: Vector3) -> PackedVector3Array:
	var ring := _ring()
	var out := PackedVector3Array([a])
	for at in lay_:
		if at.is_finite():
			out.append(at)
		elif ring:
			out.append(ring.where())
	out.append(b)
	return out

func _ring() -> Bend:
	for bend in bends:
		if bend.ring:
			return bend
	return null

## Take over how it lies on the other machine.
func follow(lay_: PackedVector3Array) -> void:
	var ring := _ring()
	bends.clear()
	for at in lay_.slice(0, MOST):
		if at.is_finite():
			var bend := Bend.new()
			bend.at = at
			bends.append(bend)
		elif ring:
			bends.append(ring)
			ring = null
	if ring:
		bends.append(ring)

static func measure(line: PackedVector3Array) -> float:
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	return total

## Call after both ends have finished moving for the tick, so the next one knows where the line last lay.
func remember(a: Vector3, b: Vector3) -> void:
	_a = a
	_b = b

func update(a: Vector3, b: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	if _a == Vector3.INF:
		remember(a, b)
	_wrap(a, b, space, true)
	if not bends.is_empty():
		_wrap(a, b, space, false)
	_straighten(a, b, space)
	remember(a, b)

func _wrap(a: Vector3, b: Vector3, space: PhysicsDirectSpaceState3D, first: bool) -> void:
	for i in 3:
		if bends.size() >= MOST:
			return
		var fixed := (bends[0] if first else bends[-1]).where() if bends else (b if first else a)
		var fixed_was := fixed if bends else (_b if first else _a)
		var end := a if first else b
		var end_was := _a if first else _b
		if _open(space, end, fixed):
			return
		var at := _edge(space, end_was, end, fixed_was, fixed)
		if at == Vector3.INF or at.distance_to(end) < 0.12 or at.distance_to(fixed) < 0.12:
			return
		var bend := Bend.new()
		bend.at = at
		if first:
			bends.push_front(bend)
		else:
			bends.push_back(bend)

## The corner that came between, found by sweeping the line from where it was to where it is.
func _edge(space: PhysicsDirectSpaceState3D, a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> Vector3:
	var low := 0.0
	var high := 1.0
	for i in 9:
		var mid := (low + high) * 0.5
		if _open(space, a0.lerp(a1, mid), b0.lerp(b1, mid)):
			low = mid
		else:
			high = mid
	var a := a0.lerp(a1, high)
	var b := b0.lerp(b1, high)
	var near := _ray(space, a, b)
	var far := _ray(space, b, a)
	if not near or not far:
		return Vector3.INF
	# Something thick between the ends from the start is not a corner.
	if (near.position as Vector3).distance_to(far.position) > 1.6:
		return Vector3.INF
	var out: Vector3 = near.normal + far.normal
	if out.length() < 0.1:
		out = Vector3.UP
	return ((near.position as Vector3) + far.position) * 0.5 + out.normalized() * LIFT * 1.4

func _straighten(a: Vector3, b: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	var i := 0
	while i < bends.size():
		var bend := bends[i]
		if bend.ring:
			i += 1
			continue
		var before := bends[i - 1].where() if i > 0 else a
		var after := bends[i + 1].where() if i + 1 < bends.size() else b
		var middle := bend.at.lerp((before + after) * 0.5, 0.5)
		if _open(space, before, after) and _open(space, before, middle) and _open(space, middle, after):
			bends.remove_at(i)
		else:
			i += 1

static func _open(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	return _ray(space, from, to).is_empty()

static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	if from.distance_squared_to(to) < 0.0004:
		return {}
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD))

## The line as it hangs with `slack` metres to spare, for drawing and for what it dips into.
static func hang(line: PackedVector3Array, slack: float, steps := 10) -> PackedVector3Array:
	var total := measure(line)
	var out := PackedVector3Array()
	for i in line.size() - 1:
		var span := line[i].distance_to(line[i + 1])
		var flat := Vector2(line[i + 1].x - line[i].x, line[i + 1].z - line[i].z).length()
		var drop := 0.6 * sqrt(maxf(0.375 * flat * slack * span / maxf(total, 0.01), 0.0))
		for k in steps:
			var t := float(k) / steps
			out.append(line[i].lerp(line[i + 1], t) + Vector3.DOWN * drop * 4.0 * t * (1.0 - t))
	out.append(line[-1])
	return out
