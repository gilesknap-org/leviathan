class_name LandingWreck extends Node3D
# All times here are relative to the instant the cable parts. The helm lays out a
# fresh sailing pose before each call, so even the throw can be sampled out of order.
const STRIKE := 2.7
const BLACK := 3.24
const POST := Vector3(-14.0, 3.42, 108.6)
const BOW := Vector3(0, 2.75, -6.7)
const LINKS := 24
const MADE_FAST := -3.5
## The lamp over the post, in the scene.
const LAMP := Vector3(-13.4, 7.5, 109.4)

var _dark := false
var _spill := OmniLight3D.new()
var _helm: Node3D
var _cable_at := 0.0
var _glass := preload("res://cutscenes/landing/wreck_glass.gd").new()
var _sound := preload("res://cutscenes/landing/wreck_sound.gd").new()
var _wire := MultiMeshInstance3D.new()
var _steel := ShaderMaterial.new()

func build(_scene: Staging, helm: Node3D, beats: Dictionary) -> void:
	_helm = helm
	_cable_at = beats.cable
	_plan_throw()
	_plan_hands()
	add_child(_sound)
	helm.boat.add_child(_glass)
	# Cold light from the shattered pane catches the gloves after the lamp goes.
	_spill.position = Vector3(0.65, 3.34, -2.79)
	_spill.omni_range = 1.65
	_spill.light_color = Color("a4cbe9")
	_spill.light_volumetric_fog_energy = 0.0
	_spill.hide()
	helm.boat.add_child(_spill)
	var link := CylinderMesh.new()
	link.height = 1.0
	link.top_radius = 0.037
	link.bottom_radius = 0.037
	link.radial_segments = 12
	link.rings = 0
	_steel.shader = preload("res://cutscenes/landing/wreck_wire.gdshader")
	_steel.set_shader_parameter(&"links", float(LINKS))
	link.material = _steel
	var cable := MultiMesh.new()
	cable.transform_format = MultiMesh.TRANSFORM_3D
	cable.mesh = link
	cable.instance_count = LINKS
	_wire.multimesh = cable
	add_child(_wire)
	_wire.hide()

func _cable(t: float) -> void:
	# It is made fast behind the cut from the jetty back to the wheel.
	_wire.visible = t >= MADE_FAST and t < 1.35
	if not _wire.visible:
		return
	var bow := to_local(_helm.boat.to_global(BOW))
	var end := POST
	var lash := smoothstep(0.0, 0.39, t)
	var sag := 0.83 * (1.0 - smoothstep(-4.2, -0.45, t))
	if t >= 0.0:
		end = POST.lerp(bow + Vector3(-3.35, -0.55, 2.25), lash)
		end.y += sin(lash * PI) * 2.05 - 8.0 * pow(maxf(t - 0.27, 0.0), 2.0)
		sag = 0.62 * lash
	_steel.set_shader_parameter(&"lamp", to_global(LAMP))
	_steel.set_shader_parameter(&"taut", smoothstep(-3.2, -0.3, t))
	_steel.set_shader_parameter(&"loose", smoothstep(-0.02, 0.05, t))
	var a := bow
	for i in LINKS:
		var u := float(i + 1) / LINKS
		var b := bow.lerp(end, u)
		b.y -= 4.0 * sag * u * (1.0 - u)
		b.y += sin(PI * u) * 0.64 * sin(PI * lash)
		var axis := b - a
		var basis := Basis(Quaternion(Vector3.UP, axis.normalized()))
		basis.y *= axis.length() + 0.012
		_wire.multimesh.set_instance_transform(i, Transform3D(basis, (a + b) * 0.5))
		a = b

func _broach(t: float) -> void:
	# Driven sideways, the stern gathers speed until it fetches up against the landing.
	var hit := maxf(0.0, t - STRIKE)
	var run := pow(clampf(t / STRIKE, 0.0, 1.0), 1.8)
	var kick := sin(PI * smoothstep(0.0, 0.38, hit))
	var calm := Settings.on(&"reduce_motion")
	var shake := Settings.num(&"shake") * (0.25 if calm else 1.0)
	var course: Node3D = _helm.course
	course.position += Vector3(-1.7, 0.0, -0.9) * run + Vector3(0.14, 0.08, 0.0) * kick * shake
	course.rotation.y -= 0.35 * run
	var boat: Node3D = _helm.boat
	var heel := sin(PI * run) * 0.085 - kick * 0.065 * shake
	boat.rotation.z += heel
	boat.rotation.x -= kick * 0.045 * shake
	# The head counters the heel. Keep the ramp to the side glass even with reduced motion.
	var eye: Transform3D = _helm.eye
	eye.basis = Basis(Vector3.BACK, -heel * (1.0 if calm else 0.55)) * eye.basis
	# The left arm takes the shoulders down with it. Then up again through the pane, to the wheel, and she hits.
	var dragged := smoothstep(0.14, 0.58, t) - smoothstep(0.95, 1.6, t)
	var down := smoothstep(0.16, 0.6, t) - 0.35 * smoothstep(1.1, 1.6, t) - 0.45 * smoothstep(2.15, 2.65, t)
	eye.origin += Vector3(-0.055, -0.05, -0.02) * dragged * (0.4 if calm else 1.0)
	eye.basis *= Basis.from_euler(Vector3(-0.27 * down, 0.15 * dragged - 0.06 * smoothstep(1.4, 2.0, t), 0.0 if calm else 0.06 * dragged))
	_helm.eye = eye
	var brace := smoothstep(0.1, 0.89, t) + smoothstep(0.0, 0.23, hit)
	_helm.tully.rotation.x -= 0.17 * brace
	if hit > 0.0:
		var mug: MeshInstance3D = _helm.mug
		mug.position += Vector3(0.47, 2.92, 0.85) * hit + Vector3.DOWN * 4.905 * hit * hit
		mug.rotation = Vector3(8.0 * hit, 1.7 + 4.0 * hit, -10.0 * hit)

func at(t: float) -> void:
	if t >= 0.0:
		_broach(t)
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
	# The right hand is torn off it and finds the grab rail; the left goes down with the rim, comes back for it, and has it when she strikes.
	_helm.wheel_angle = _wheel(t)
	for side in 2:
		_fight(side, t)
	if hit < 0.0:
		return
	if not _dark:
		_helm.blackout()
		_dark = true
	_spill.show()
	_spill.light_energy = 0.52 + 1.1 * exp(-hit * 11.0)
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

# ---- the hands against the wheel -------------------------------------------

## How fast the rudder throws the wheel, radians a second, clockwise as Marlow sees it: against one hand, then free, then
## caught and hauled back.
const THROW: Array[Vector2] = [Vector2(0.05, 0.0), Vector2(0.12, -2.6), Vector2(0.24, -3.1), Vector2(0.58, -3.7), Vector2(0.74, -9.5),
	Vector2(1.1, -6.6), Vector2(1.6, -2.4), Vector2(1.88, -1.5), Vector2(1.97, -0.6), Vector2(2.08, 0.0), Vector2(2.24, 1.1),
	Vector2(2.6, 1.8), Vector2(STRIKE, 1.8), Vector2(2.76, -3.4), Vector2(3.24, -0.6)]
const PER := 120.0
## When the left hand has the rim again.
const CAUGHT := 1.94

var _thrown := PackedFloat32Array()
## For each hand: [when, what it is at, curl, spread, how it gets there]; a pose, or the place on the rim it goes round with.
var _way: Array[Array] = [[], []]

func _plan_throw() -> void:
	var angle := 0.0
	for i in int(3.3 * PER) + 1:
		_thrown.append(angle)
		var t := i / PER
		for k in THROW.size() - 1:
			if t >= THROW[k].x and t < THROW[k + 1].x:
				angle += lerpf(THROW[k].y, THROW[k + 1].y, inverse_lerp(THROW[k].x, THROW[k + 1].x, t)) / PER

## The wheel at a time after the cable has gone.
func _wheel(t: float) -> float:
	var f := clampf(t * PER, 0.0, _thrown.size() - 1.001)
	return _helm.wheel_at(_cable_at + t) + lerpf(_thrown[int(f)], _thrown[int(f) + 1], f - int(f))

static func _hand(at_: Vector3, tip: Vector3, back: Vector3) -> Transform3D:
	var y := tip.normalized()
	var z := (back - y * back.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), at_)

enum { SMOOTH, FLUNG, FALLS }

func _plan_hands() -> void:
	var left: float = _helm._hold(0, _cable_at)[0]
	var right: float = _helm._hold(1, _cable_at)[0]
	# The gap that will be nearest to the left hand when it comes back for it.
	var late := left + 60.0 * roundf((138.0 + rad_to_deg(_wheel(CAUGHT)) - left) / 60.0)
	# In front of the wheel all the way, for its handles reach 42 cm from the hub and go round behind these.
	var pane := _hand(Vector3(0.74, 3.05, -2.52), Vector3(-0.10, 0.66, -0.75), Vector3(0.22, 0.66, 0.62))
	var chart := _hand(Vector3(0.075, 2.445, -2.40), Vector3(-0.16, -0.10, -0.98), Vector3(0.15, 1.0, -0.1))
	# The grab rail on the starboard side: caught once and held through the hit, which folds the wrist over it.
	var rail := HelmHands.round_bar(1, HelmStation.GRAB, Vector3.LEFT, Vector3(0.0, 0.35, -1.0))
	var folded := HelmHands.round_bar(1, HelmStation.GRAB + Vector3(0.045, 0.0, 0.0), Vector3(-1.0, -0.12, 0.1), Vector3(0.25, -0.75, -0.65))
	_way[1] = [[0.0, right, 1.0, 0.0, SMOOTH], [0.23, right, 0.8, 0.0, SMOOTH], [0.50, pane, 0.0, 1.0, FLUNG], [0.62, pane.translated(Vector3(0.01, -0.02, 0.03)), 0.1, 0.8, SMOOTH],
		[1.12, rail, 0.35, 0.3, SMOOTH], [1.24, rail, 1.0, 0.0, SMOOTH], [STRIKE, rail, 1.0, 0.0, SMOOTH], [STRIKE + 0.10, folded, 1.0, 0.0, FLUNG],
		[STRIKE + 0.5, folded.translated(Vector3(0.02, -0.01, 0.01)), 0.8, 0.0, SMOOTH]]
	_way[0] = [[0.0, left, 1.0, 0.0, SMOOTH], [0.60, left, 1.0, 0.0, SMOOTH], [0.92, chart, 0.1, 0.9, FLUNG], [1.02, chart.translated(Vector3(0.0, -0.012, -0.012)), 0.0, 1.0, SMOOTH],
		[1.45, chart.translated(Vector3(0.0, -0.004, 0.02)), 0.3, 0.4, SMOOTH], [CAUGHT, late, 0.75, 0.1, SMOOTH], [STRIKE, late, 1.0, 0.0, SMOOTH], [STRIKE + 0.24, chart, 0.0, 1.0, FLUNG]]

func _fight(side: int, t: float) -> void:
	var way := _way[side]
	var k := 0
	while k < way.size() - 2 and t >= way[k + 1][0]:
		k += 1
	var a: Array = way[k]
	var b: Array = way[k + 1]
	var p := clampf(inverse_lerp(a[0], b[0], t), 0.0, 1.0)
	match b[4]:
		SMOOTH: p = smoothstep(0.0, 1.0, p)
		FLUNG: p = 1.0 - pow(1.0 - p, 2.6)
		FALLS: p = pow(p, 1.8)
	var from := _at_rim(side, a, t)
	var to := _at_rim(side, b, t)
	var here := to
	if not (a[1] is float and b[1] is float):
		here = from.interpolate_with(to, p)
		# Out over the rim, not through it.
		if a[1] is float or b[1] is float:
			here.origin += Vector3(0.03 * (side * 2 - 1), 0.0, 0.05) * sin(PI * p)
	_helm.hand_at[side] = here
	_helm.curl[side] = lerpf(a[2], b[2], p)
	_helm.hands.spread[side] = lerpf(a[3], b[3], p)
	_helm.grip[side] = 1.0 if a[1] is float and b[1] is float else 0.0

## A hold on the rim goes round with it until it is given up, and is waited for from the moment it will be taken.
func _at_rim(side: int, key: Array, t: float) -> Transform3D:
	if key[1] is Transform3D:
		return key[1]
	var when := t
	var last := 0.0
	var first := 9.0
	for k: Array in _way[side]:
		if k[1] is float and k[1] == key[1]:
			first = minf(first, k[0])
			last = maxf(last, k[0])
	return _helm._on_rim(side, key[1], _wheel(clampf(when, first, last)))

func darkness(t: float) -> float:
	return smoothstep(BLACK - 0.095, BLACK, t)

func finish() -> void:
	_sound.finish()
	_wire.hide()
	_glass.hide()
	_spill.hide()
