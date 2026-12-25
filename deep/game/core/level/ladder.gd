class_name Ladder extends TriggerVolume
# Something to climb. The node's -Z points into the wall; `size.y` is the height, half a metre more than
# the climb, and the node sits at the foot. Used like anything else: the button gets on at either end or
# anywhere between, and Climbing does the rest.

## From one rung to the next, and from the foot to the first.
const GAP := 0.32
const FIRST := 0.2
## The climber's middle hangs this far from the rungs.
const OUT := 0.42
const VERB := "Climb"
## Nothing is offered to somebody further from the line of the climb than this, measured level.
const NEAR := 1.9

@export var rungs := true
## Where the hands go: the middle of the ladder, or the rope itself.
@export var holds := Vector2(0, -0.08)

var hold_time := 0.0
var _floors: Array[Vector3] = []
var _looked := false

func _init() -> void:
	super()
	size = Vector3(0.8, 4, 0.9)

func _enter_tree() -> void:
	if find_children("*", "CollisionShape3D", true, false).is_empty():
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position = Vector3(0, size.y * 0.5, size.z * 0.35)
		add_child(shape)
	super()

func _ready() -> void:
	add_to_group(&"ladder")
	add_to_group(&"interactable")
	add_to_group(&"coop_local")
	if not rungs or not find_children("*", "MeshInstance3D", true, false).is_empty():
		return
	var steel := Build.paint("6a6f72", 0.85, 0.45)
	for x: float in [-0.26, 0.26]:
		Build.part(self, Build.tube(0.022, 0.022, size.y + 0.5, 8), steel, Vector3(x, size.y * 0.5 + 0.25, -0.08))
	for i in count():
		Build.part(self, Build.tube(0.016, 0.016, 0.52, 8), steel, Vector3(0, FIRST + i * GAP, -0.08), Vector3(0, 0, 90))

func count() -> int:
	return int(size.y / GAP)

func top_y() -> float:
	return global_position.y + size.y

## Where the feet of somebody `up` metres from the foot hang.
func line(up: float) -> Vector3:
	return to_global(Vector3(holds.x, up, holds.y + OUT))

func facing() -> float:
	return global_basis.get_euler().y

## The rung a hand or foot is at, for a body `up` metres from the foot that holds on about `above` its feet.
## Hand over hand: each side moves two rungs at a time, and x of what comes back is how far it is through
## that, 0 or 1 when it has hold; y is the height above the foot of the ladder.
func grip(side: int, up: float, above: float) -> Vector2:
	var at := (up + above - FIRST) / (2.0 * GAP) + 0.5 * side
	var step := floorf(at)
	var move := smoothstep(0.0, MOVING, at - step)
	var last := (count() - 1) * GAP
	return Vector2(move, FIRST + clampf(((step + move) * 2.0 - side) * GAP, 0.0, last))

## The part of a hand's stride for which it is off the rungs.
const MOVING := 0.32

# ---- the floor at the top ----------------------------------------------

## Places to stand, nearest first: on the far side of the edge, or beside the hole. In the ladder's own space.
func floors() -> Array[Vector3]:
	if not _looked:
		_looked = true
		for way: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK]:
			for i in 10:
				for side: float in [0.0, 0.25, -0.25, 0.5, -0.5]:
					var across := Vector3(way.z, 0, way.x)
					var out := way * (0.85 + 0.1 * i) + across * side
					var at := _floor(out)
					# Not on the brink either.
					if at != Vector3.INF and absf(_floor(out - way * 0.4).y - at.y) < 0.2:
						_floors.append(at)
			if _floors:
				break
	return _floors

func _floor(out: Vector3) -> Vector3:
	var over := Vector3(holds.x, size.y + 0.4, holds.y + OUT) + out
	var ray := PhysicsRayQueryParameters3D.create(to_global(over), to_global(over + Vector3.DOWN * 1.6), Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit or (hit.normal as Vector3).y < 0.7:
		return Vector3.INF
	return to_local(hit.position) + Vector3.UP * 0.02

# ---- as something to use -----------------------------------------------

## The point of the ladder nearest to where the player looks: at the head, of the air above it too, so that
## walking up to the hole is enough and one need not look down it.
func use_point() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return line(1.4)
	var eye := to_local(camera.global_position)
	var way := global_basis.inverse() * -camera.global_basis.z
	var flat := Vector2(holds.x - eye.x, holds.y + OUT - eye.z).length()
	var up := eye.y + flat * way.y / maxf(Vector2(way.x, way.z).length(), 0.05)
	var reach := sqrt(maxf(pow(PlayerInteract.REACH - 0.1, 2.0) - flat * flat, 0.0))
	return line(clampf(up, maxf(eye.y - reach, 0.3), maxf(minf(eye.y + minf(reach, 0.6), size.y + 1.2), 0.3)))

func can_use(player: Player) -> bool:
	return player.motor.climbing.can_reach(self)

func prompt(_player: Player) -> String:
	return "{interact} " + VERB

func use(player: Player) -> void:
	player.motor.climbing.get_on(self)
