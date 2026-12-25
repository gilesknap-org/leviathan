class_name LandingWreck extends Node3D
# All times here are relative to the instant the cable parts. The helm lays out a
# fresh sailing pose before each call, so even the throw can be sampled out of order.
const STRIKE := 2.7
const BLACK := 3.24
const POST := Vector3(-14.0, 3.42, 108.6)
const BOW := Vector3(0, 2.75, -6.7)
const LINKS := 24

var _helm: Node3D
var _glass := preload("res://cutscenes/landing/wreck_glass.gd").new()
var _sound := preload("res://cutscenes/landing/wreck_sound.gd").new()
var _wire := MultiMeshInstance3D.new()

func build(_scene: Staging, helm: Node3D, _beats: Dictionary) -> void:
	_helm = helm
	add_child(_sound)
	helm.boat.add_child(_glass)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("443d34")
	steel.metallic = 0.48
	steel.roughness = 0.36
	var link := CylinderMesh.new()
	link.height = 1.0
	link.top_radius = 0.037
	link.bottom_radius = 0.037
	link.radial_segments = 8
	link.rings = 0
	link.material = steel
	var cable := MultiMesh.new()
	cable.transform_format = MultiMesh.TRANSFORM_3D
	cable.mesh = link
	cable.instance_count = LINKS
	_wire.multimesh = cable
	add_child(_wire)
	_wire.hide()

func _cable(t: float) -> void:
	_wire.visible = t < 1.35
	if not _wire.visible:
		return
	var bow := to_local(_helm.boat.to_global(BOW))
	var end := POST
	var lash := smoothstep(0.0, 0.47, t)
	var sag := 0.83 * (1.0 - smoothstep(-4.2, -0.45, t))
	if t >= 0.0:
		end = POST.lerp(bow + Vector3(-3.35, -0.55, 2.25), lash)
		end.y += sin(lash * PI) * 1.9 - 8.0 * pow(maxf(t - 0.35, 0.0), 2.0)
		sag = 0.62 * lash
	var a := bow
	for i in LINKS:
		var u := float(i + 1) / LINKS
		var b := bow.lerp(end, u)
		b.y -= 4.0 * sag * u * (1.0 - u)
		b.y += sin(PI * u) * sin(12.0 * u + 17.0 * t) * 0.45 * sin(PI * lash)
		var axis := b - a
		var basis := Basis(Quaternion(Vector3.UP, axis.normalized()))
		basis.y *= axis.length() + 0.012
		_wire.multimesh.set_instance_transform(i, Transform3D(basis, (a + b) * 0.5))
		a = b

func at(t: float) -> void:
	_cable(t)
	_sound.cue(t, -4.1, &"metal_groan", -3.0, 1.18)
	_sound.cue(t, 0.0, &"pipe_burst", -2.0, 1.28)
	_sound.cue(t, 0.07, &"spanner_swing", -4.0, 0.78)
	_sound.cue(t, 0.55, &"step_water_run", -4.0, 0.72)
	_sound.cue(t, 1.21, &"bandstand_creak", -5.0, 1.3)
	_sound.cue(t, STRIKE, &"rockfall", 0.0, 0.86)
	_sound.cue(t, STRIKE + 0.025, &"spanner_hit_metal", -1.0, 0.7)
	_sound.cue(t, STRIKE + 0.09, &"rivet_impact_metal", -3.0, 1.6)
	_sound.cue(t, STRIKE + 0.35, &"step_water_run", 0.0, 0.56)
	var hit := t - STRIKE
	_glass.at(hit - 0.055)
	if t < 0.0:
		return
	# The right hand slips, then the left. Spin the rim clear under open fingers.
	var whip := smoothstep(0.12, 0.52, t)
	var spin := smoothstep(0.47, 1.4, t)
	_helm.wheel_angle += 0.47 * whip + 3.55 * spin - 0.34 * smoothstep(1.4, 1.87, t)
	for side in 2:
		_release(side, t, hit)
	if hit < 0.0:
		return
	_helm.blackout()
	var gain := Settings.num(&"shake")
	var calm := Settings.on(&"reduce_motion")
	if calm:
		gain *= 0.25
	var slam := sin(PI * smoothstep(0.0, 0.26, hit))
	var fall := smoothstep(0.14, 0.55, hit)
	var jolt := sin(69.0 * hit) * exp(-10.0 * hit)
	var eye: Transform3D = _helm.eye
	eye.origin += Vector3(-0.11 * fall, 0.056 * slam - 0.29 * fall + 0.04 * jolt, -0.17 * slam - 0.19 * fall) * gain
	var roll := 0.0 if calm else 0.08 * fall
	eye.basis *= Basis.from_euler(Vector3(-0.09 * slam - 0.24 * fall + 0.05 * jolt, 0.06 * fall, roll) * gain)
	_helm.eye = eye

func _release(side: int, t: float, hit: float) -> void:
	var free := smoothstep(0.12, 0.42, t) if side else smoothstep(0.32, 0.62, t)
	if free <= 0.0:
		return
	var grip: Transform3D = _helm.wrist(side)
	var x := 1.0 if side else -1.0
	var brace := smoothstep(-0.025, 0.26, hit)
	var pull := smoothstep(0.58, 1.5, t)
	var wrist := Vector3(0.55 + x * 0.39, 2.79 - 0.17 * pull, -2.22 - 0.09 * pull)
	var reach := Vector3(0.92, 2.97, -2.43) if side else Vector3(0.055, 2.39, -2.61)
	var tip := Vector3(-0.18 * x, 0.62, -0.76).normalized()
	var out := Vector3.BACK
	if side:
		tip = tip.slerp(Vector3(-0.32, 0.93, -0.18).normalized(), brace)
	else:
		tip = tip.slerp(Vector3(-0.24, 0.0, -0.97).normalized(), brace)
		out = out.slerp(Vector3.UP, brace)
	var across := tip.cross(out).normalized()
	var target := Transform3D(Basis(across, tip, across.cross(tip)), wrist.lerp(reach, brace))
	_helm.hand_at[side] = grip.interpolate_with(target, free)
	_helm.grip[side] = 1.0 - free
	_helm.curl[side] = lerpf(1.0, 0.10 + 0.23 * pull * (1.0 - brace), free)

func darkness(t: float) -> float:
	return smoothstep(BLACK - 0.095, BLACK, t)

func finish() -> void:
	_sound.finish()
	_wire.hide()
	_glass.hide()
