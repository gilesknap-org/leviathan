class_name OreStream extends MultiMeshInstance3D
# Ore pouring from a mouth in an arc to wherever it lands, with its noise there. Tell it each frame, with pour(). Only a picture:
# nobody can stand on it or be hit by it.

const GRAINS := 280
## A grain sets out again after so long: the same number a second for a short drop and a long one.
const ROUND := 1.15
const GRAVITY := 9.8

@export var width := 0.2
## How big the pieces are, against what trickles out of a hole.
@export var lumps := 1.0

var _age := PackedFloat32Array()
var _fate := PackedVector3Array()
var _flows := PackedByteArray()
var _live := 0
var _sound: AudioStreamPlayer3D

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = Build.ball(Vector3(0.046, 0.034, 0.04), 5)
	multimesh.instance_count = GRAINS
	material_override = Build.paint("8a6c4e", 0.0, 0.95)
	for i in GRAINS:
		_age.append(ROUND * i / GRAINS)
		_fate.append(Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), randf()))
		_flows.append(0)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	hide()
	_sound = Sfx.loop(&"ore_run", self, -80.0)

## `push`: how it leaves the mouth. `ground`: how high it lands. `flow`: 1 is a full stream, 0 none.
func pour(mouth: Vector3, push: Vector3, ground: float, flow: float, delta: float) -> void:
	if flow <= 0.0 and _live == 0:
		if visible:
			hide()
		if _sound:
			_sound.volume_db = -80.0
		return
	show()
	var falls := fall(mouth.y - ground, push.y)
	var across := push.cross(Vector3.UP).normalized() * width
	_live = 0
	for i in GRAINS:
		_age[i] += delta
		if _age[i] >= ROUND:
			_age[i] = fmod(_age[i], ROUND)
			_flows[i] = int(_fate[i].z < flow)
		var t := _age[i]
		var how := Basis.from_scale(Vector3.ZERO)
		var at := mouth
		if _flows[i] and t < falls:
			_live += 1
			var stray := _fate[i]
			at += push * t * (1.0 + stray.y * 0.3) + across * stray.x * (1.0 + 0.5 * t) + Vector3(0, stray.y * 0.05 - GRAVITY * 0.5 * t * t, 0)
			how = Basis(Vector3(stray.y, stray.x, 0.4).normalized(), t * 9.0 * stray.x).scaled(Vector3(1, 1.0 + 1.5 * t, 1) * (0.5 + stray.z) * lumps)
		multimesh.set_instance_transform(i, Transform3D(how, at))
	var foot := mouth + Vector3(push.x * falls, ground - mouth.y, push.z * falls)
	custom_aabb = AABB(mouth, Vector3.ZERO).expand(foot).grow(0.6)
	if _sound:
		_sound.global_position = foot
		_sound.volume_db = Sfx.level(&"ore_run") + linear_to_db(maxf(float(_live) / GRAINS * ROUND / maxf(falls, 0.2), 0.001))

static func fall(height: float, up := 0.0) -> float:
	return minf((up + sqrt(up * up + 2.0 * GRAVITY * maxf(height, 0.0))) / GRAVITY, ROUND)
