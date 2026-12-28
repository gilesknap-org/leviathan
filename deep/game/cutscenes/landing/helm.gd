class_name LandingHelm extends Node3D
# Marlow at the wheel of the Nellie: the boat's way through the sea, the wheelhouse and its lamps, the wheel and the
# hands that work it, Tully beside us, and the seated eye. All of it follows from the time given to at().

const NELLIE: PackedScene = preload("res://models/setpieces/nellie.glb")
const KIT := "res://world/kit/%s.res"
const CHART := "res://cutscenes/landing/helm_chart.webp"

## Seated and leaning to the wheel, for somebody of 1.98 m.
const EYE := Vector3(0.55, 3.05, -1.98)
const SHOULDER := Vector3(0.2, -0.27, 0.07)
const RIM := 0.3
## A layer of its own for the panes.
const GLASS := 1 << 17
## Where the hands like to be on the rim, in degrees round from starboard, and how far from it they let it carry them.
const LIKES := [128.0, 52.0]
const GIVES := 26.0
## From one gap between the spokes to the next.
const SPOKES := 60.0
const REGRIP := 0.46
const TICK := 1.0 / 30.0
## The flap that holds the chart, between the wheel and Tully.
const FLAP := Vector3(-0.09, 2.37, -2.44)
const FLAP_SIZE := Vector3(0.34, 0.022, 0.4)
## Where Tully stands, on a crate to see out: far enough from the board for the arms to hang and wave in front of it.
const TULLY_AT := Vector3(-0.64, 1.9, -2.0)
const RECORDER := Vector3(0.015, 2.355, -2.735)
const KEY := RECORDER + Vector3(0.0, 0.072, 0.045)

# ---- what the wreck may read and change, each frame, after at() ---------
var course := Node3D.new()
var boat: Node3D
## Clockwise as Marlow sees it.
var wheel_angle := 0.0
var eye := Transform3D.IDENTITY
var fov := 63.0
var grip: Array[float] = [1.0, 1.0]
var hand_at: Array = [null, null]
var curl: Array[float] = [1.0, 1.0]
var tully: Actor
var hands: HelmHands
var mug := MeshInstance3D.new()

var beats := {}
var sea: Node3D
var storm: Node3D

var _wheel: Node3D
var _wheel_rest: Transform3D
var _head: HeadPose
var _lamps: Array[Array] = []
var _chart_lamp: SpotLight3D
var _station := HelmStation.new()
## Copies of every paint in here that shines, to be put out at a stroke.
var _shining: Array[BaseMaterial3D] = []
var _dark := false
var _turns := PackedFloat32Array()
var _rides: Array[Transform3D] = []
# For each hand: [when, how long, from which place on the wheel, to which]
var _grips: Array[Array] = [[], []]
# For each hand: jobs away from the wheel, see _plan_jobs
var _jobs: Array[Array] = [[], []]
var _t := 0.0
var _aim := HelmAim.new()
var _jetty_lamp: Node3D

# ---- the set -----------------------------------------------------------

func build(scene: Staging, beats_: Dictionary, sea_: Node3D, storm_: Node3D) -> void:
	beats = beats_
	sea = sea_
	storm = storm_
	add_child(course)
	boat = NELLIE.instantiate()
	course.add_child(boat)
	(boat.find_child("searchlight_beam", true, false) as Node3D).hide()
	_wheel = boat.find_child("wheel", true, false)
	_wheel_rest = _wheel.transform
	_light(scene)
	_furnish()
	_gather_shining()
	hands = HelmHands.make(boat)
	tully = scene.actor(Staging.TULLY, TULLY_AT, 0.0, &"tully", boat)
	# Its lens lights a hall in play; in here it would burn out.
	tully._eye.light_color *= 0.3
	tully._eye.light_cull_mask &= ~GLASS
	for m: MeshInstance3D in tully.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var paint := m.get_active_material(i) as BaseMaterial3D
			if paint and paint.emission_enabled:
				paint = paint.duplicate()
				paint.emission_energy_multiplier *= 0.35
				m.set_surface_override_material(i, paint)
	_head = HeadPose.new()
	_head.jaws = false
	tully.skeleton.add_child(_head)
	tully.skeleton.add_child(_aim)
	for island: LandingIsland in scene.find_children("*", "LandingIsland", true, false):
		_jetty_lamp = island._lamps[0][0]
	_plan_jobs()
	_plan_course()
	_plan_grips()
	at(0.0)
	dress()

func _light(scene: Staging) -> void:
	# Low, so that the dark outside can be seen: one tired bulb, the two sets, the gauges.
	var bulb := scene.lamp(Vector3(0.0, 3.4, -1.85), Color("ffb066"), 0.5, 3.4, boat, true)
	bulb.shadow_bias = 0.03
	bulb.shadow_blur = 1.6
	_lamps.append([bulb, bulb.light_energy])
	for spec: Array in [[Vector3(-0.31, 2.62, -2.5), "4dffa8", 0.05, 1.0], [Vector3(-0.8, 2.66, -2.6), "ffb45a", 0.25, 1.0],
			[Vector3(0.62, 2.62, -2.88), "ffc98a", 0.3, 0.8], [Vector3(0.42, 3.36, -2.3), "ffbe80", 0.45, 1.6]]:
		var l := scene.lamp(spec[0], Color(spec[1] as String), spec[2], spec[3], boat)
		_lamps.append([l, l.light_energy])
	_chart_lamp = SpotLight3D.new()
	_chart_lamp.light_color = Color("ffc27a")
	_chart_lamp.spot_range = 1.4
	_chart_lamp.spot_angle = 52.0
	_chart_lamp.spot_angle_attenuation = 0.8
	_chart_lamp.shadow_enabled = true
	_chart_lamp.shadow_bias = 0.02
	boat.add_child(_chart_lamp)

## Made ready beforehand: a paint that is changed at the strike would hold up the frame.
func _gather_shining() -> void:
	for m: MeshInstance3D in boat.find_children("*", "MeshInstance3D", true, false):
		if _station.is_ancestor_of(m) or not m.mesh:
			continue
		for i in m.mesh.get_surface_count():
			var paint := m.get_active_material(i) as BaseMaterial3D
			if paint and paint.emission_enabled:
				paint = paint.duplicate()
				m.set_surface_override_material(i, paint)
				_shining.append(paint)

func _box(at_: Vector3, size: Vector3, paint: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = paint
	out.position = at_
	out.rotation_degrees = turn
	boat.add_child(out)
	return out

func _kit(name_: String, at_: Vector3, turn := Vector3.ZERO, size := 1.0) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = load(KIT % name_)
	out.position = at_
	out.rotation_degrees = turn
	out.scale = Vector3.ONE * size
	boat.add_child(out)
	return out

func _furnish() -> void:
	var wood := WorldMaterials.find("wood")
	# The chart flap, hinged on the console, with a lip so that nothing leaves it.
	_box(FLAP, FLAP_SIZE, wood)
	for edge: Array in [[Vector3(-1, 0, 0), Vector3(0.016, 0.05, FLAP_SIZE.z)], [Vector3(1, 0, 0), Vector3(0.016, 0.05, FLAP_SIZE.z)], [Vector3(0, 0, 1), Vector3(FLAP_SIZE.x, 0.05, 0.016)]]:
		var way: Vector3 = edge[0]
		_box(FLAP + way * FLAP_SIZE * 0.5 + Vector3(0, 0.012, 0), edge[1], wood)
	for x: float in [-0.12, 0.12]:
		# Knees from under the flap back to the cabinet's face.
		_box(FLAP + Vector3(x, -0.105, -0.115), Vector3(0.02, 0.02, 0.27), WorldMaterials.find("steel"), Vector3(-45, 0, 0))
	_kit("crate_wood_small", Vector3(TULLY_AT.x, 1.543, TULLY_AT.z), Vector3.ZERO, 0.79)
	# A taller one beside it, to point from.
	_kit("crate_wood_small", Vector3(-0.25, 1.543, -2.36)).scale = Vector3(0.79, 1.232, 0.79)
	var player := _kit("tape_recorder", RECORDER, Vector3(0, 14, 0), 0.5)
	player.name = "recorder"
	mug.mesh = load(KIT % "mug")
	boat.add_child(mug)
	boat.add_child(_station)
	_station.build(boat)
	var chart := StandardMaterial3D.new()
	chart.albedo_texture = load(CHART)
	chart.roughness = 0.85
	chart.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.3, 0.353)
	var paper := MeshInstance3D.new()
	paper.mesh = sheet
	paper.material_override = chart
	paper.position = FLAP + Vector3(0, FLAP_SIZE.y * 0.5 + 0.0015, 0.0)
	paper.rotation_degrees = Vector3(-90, 3, 0)
	boat.add_child(paper)
	var lamp := _kit("lamp_desk", FLAP + Vector3(-0.115, 0.012, -0.14), Vector3(0, -152, 0), 0.72)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chart_lamp.position = FLAP + Vector3(-0.03, 0.26, 0.02)
	_chart_lamp.rotation_degrees = Vector3(-90, 0, 0)
	# The lamps in here would shine as spots in the panes and seem to hang out there in the dark.
	(boat.find_child("glass", true, false) as VisualInstance3D).layers = GLASS
	for light: Light3D in _lamps.map(func(l: Array) -> Light3D: return l[0]) + [_chart_lamp]:
		light.light_cull_mask &= ~GLASS

# ---- the way ------------------------------------------------------------

## The clock is nought at the first picture in here, and the cameras outside have been running for a while by then.
const BEFORE := LandingOutside.HEAD + 0.5

## From the cut to the jetty: how far she has to go, how fast she still goes when she has slowed down, and how long that takes.
const BERTH := 8.8
const WAY := 0.8
const SLOWS := 3.5

func _place(t: float) -> Transform3D:
	if t < float(beats.approach):
		var z := 430.0 - 4.2 * t
		return Transform3D(Basis(Vector3.UP, deg_to_rad(4.0 * smoothstep(20.0, 34.0, t) + 5.0 * smoothstep(43.5, 49.0, t))), Vector3(40.0, 0, z))
	# Behind the cut to the jetty she has come close, and goes on in, slower and slower, until the wave has her.
	var to_go := float(beats.wave) + 0.1 - t
	var slowing := maxf(float(beats.approach) + SLOWS - t, 0.0)
	var whole := float(beats.wave) + 0.1 - float(beats.approach)
	var left := (WAY * maxf(to_go, 0.0) + (BERTH - WAY * whole) * pow(slowing / SLOWS, 2.0)) / BERTH
	return Transform3D(Basis(Vector3.UP, deg_to_rad(-6.0) * left), Vector3(-9.3 + 1.6 * left, 0, 127.0 - BERTH * (1.0 - left)))

## The whole passage worked out beforehand, so that every moment follows from its time alone.
func _plan_course() -> void:
	var steps := ceili((BEFORE + float(beats.black) + 1.0) / TICK)
	_turns.resize(steps + 1)
	_rides.resize(steps + 1)
	var turn := 0.0
	var speed := 0.0
	for i in steps + 1:
		var t := i * TICK - BEFORE
		var way := _place(t)
		var ride: Transform3D = sea.ride(way.origin.x, way.origin.z, way.basis.get_euler().y, t)
		_rides[i] = way.affine_inverse() * ride
		var tilt := _rides[i].basis.get_euler()
		# The sea pushes her head off; the hands bring it back, a little late and a little too much.
		# What the wave does to the wheel is the wreck's.
		var steered := 1.0 - smoothstep(float(beats.wave) - 1.8, float(beats.wave) - 1.3, t)
		var want := (tilt.z * 3.4 + tilt.x * 1.6) * steered + 0.2 * sin(t * 1.13) + 0.11 * sin(t * 2.31 + 1.0) + 0.05 * sin(t * 4.7)
		if sea.has_method(&"slam"):
			want -= 0.5 * float(sea.slam(t)) * steered * signf(sin(t * 0.7))
		# Turning in for the jetty.
		want -= 1.9 * (smoothstep(43.8, 45.6, t) - smoothstep(47.6, 50.4, t))
		var pull := (want - turn) * 26.0 - speed * 8.5
		speed += pull * TICK
		turn += speed * TICK
		_turns[i] = turn

func _sample(t: float) -> Array:
	var f := clampf((t + BEFORE) / TICK, 0.0, _turns.size() - 1.001)
	var i := int(f)
	return [i, f - i]

func wheel_at(t: float) -> float:
	var s := _sample(t)
	return lerpf(_turns[s[0]], _turns[s[0] + 1], s[1])

# ---- the hands ----------------------------------------------------------

## Jobs: from, until, and stops on the way as [time, wrist, curl, pointing].
func _plan_jobs() -> void:
	var press := _finger(0, KEY, Vector3(-0.35, -0.45, -0.85), Vector3(0.1, 0.85, -0.5))
	_jobs[0].append({from = 4.35, to = 6.9, stops = [[5.2, press.translated(Vector3(0, 0.03, 0.02)), 0.75, 1.0],
		[5.4, press, 0.75, 1.0], [5.65, press, 0.75, 1.0], [5.95, press.translated(Vector3(0, 0.05, 0.04)), 0.5, 0.7]]})
	var switch_ := _finger(0, FLAP + Vector3(0.02, 0.1, -0.1), Vector3(-0.6, -0.4, -0.7), Vector3(0, 0.9, -0.4))
	var mark := _finger(0, FLAP + Vector3(-0.02, 0.02, 0.0), Vector3(-0.55, -0.55, -0.6), Vector3(0, 0.8, -0.6))
	_jobs[0].append({from = 18.7, to = 22.7, stops = [[19.5, switch_.translated(Vector3(0.02, 0.03, 0.02)), 0.7, 1.0], [19.7, switch_, 0.7, 1.0],
		[19.9, switch_, 0.7, 1.0], [20.7, mark, 0.7, 1.0], [21.8, mark.translated(Vector3(0.015, 0, -0.02)), 0.7, 1.0]]})
	var ahead := _lever_grip(0.0)
	var back := _lever_grip(1.0)
	_jobs[1].append({from = 46.0, to = 48.9, stops = [[46.8, ahead, 0.9, 0.0], [47.0, ahead, 1.0, 0.0], [47.8, back, 1.0, 0.0], [48.05, back, 0.9, 0.0]]})

## The wrist for a first finger that touches a point, coming along `way`, with the back of the hand towards `back`.
func _finger(side: int, tip: Vector3, way: Vector3, back: Vector3) -> Transform3D:
	var y := way.normalized()
	var z := (back - y * back.dot(y)).normalized()
	var hand := Basis(y.cross(z), y, z)
	return Transform3D(hand, tip - y * 0.19 + hand.x * (0.036 if side else -0.036) + z * 0.02)

func _lever_grip(pulled: float) -> Transform3D:
	var knob := HelmStation.LEVER_FOOT + Basis(Vector3.RIGHT, HelmStation.lever_turn(pulled)) * Vector3(0, 0.2, -0.1)
	return HelmHands.round_bar(1, knob, Vector3(0.75, 0.6, 0.2), Vector3(-0.2, 0.3, -1.0))

## Go through the passage once and note when each hand must take a new hold.
func _plan_grips() -> void:
	var place: Array[float] = [LIKES[0], LIKES[1]]
	var busy: Array[float] = [-BEFORE, -BEFORE]
	for i in _turns.size():
		var t := i * TICK - BEFORE
		var turn := rad_to_deg(_turns[i])
		for side in 2:
			var other := 1 - side
			var job := _job(side, t)
			if job:
				# It comes back to whatever gap is then in front of it.
				var then := rad_to_deg(wheel_at(job.to))
				place[side] = _free(side, then, place[other])
				job.back = place[side]
				busy[side] = t
				continue
			if t < busy[side] or t < busy[other] or _job(other, t) or _job(other, t + REGRIP):
				continue
			var off: float = place[side] - turn - LIKES[side]
			if absf(off) > GIVES:
				# Take the gap that leaves most room for the way it is turning.
				var ahead := rad_to_deg(wheel_at(t + 1.0))
				var next := _free(side, ahead, place[other])
				if not is_equal_approx(next, place[side]):
					_grips[side].append([t, REGRIP, place[side], next])
					place[side] = next
					busy[side] = t + REGRIP + 0.12
	for side in 2:
		_grips[side].sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])

## The gap nearest to where this hand likes to be, that is not on top of the other hand nor behind its back.
func _free(side: int, turn: float, other: float) -> float:
	var best := INF
	var out: float = LIKES[side]
	for k in range(-6, 7):
		var place: float = LIKES[side] + k * SPOKES
		var apart := (place - other) * (-1.0 if side else 1.0)
		var off := absf(place - turn - LIKES[side])
		if apart > 55.0 and apart < 170.0 and off < best:
			best = off
			out = place
	return out

func _job(side: int, t: float) -> Dictionary:
	for job: Dictionary in _jobs[side]:
		if t >= job.from and t <= job.to:
			return job
	return {}

## The place on the wheel this hand holds, between holds the way from one to the next: [from, to, how far].
func _hold(side: int, t: float) -> Array:
	var place: float = LIKES[side]
	var last := -INF
	for g: Array in _grips[side]:
		if t < g[0]:
			break
		if t < g[0] + g[1]:
			return [g[2], g[3], (t - g[0]) / g[1]]
		place = g[3]
		last = g[0]
	for job: Dictionary in _jobs[side]:
		if t > job.to and job.to > last:
			place = job.back
	return [place, place, 0.0]

## The wrist of a hand closed on the rim, at a place on the wheel given in degrees.
func _on_rim(side: int, place: float, turn: float) -> Transform3D:
	var a := deg_to_rad(place) - turn
	var out := Vector3(cos(a), sin(a), 0)
	var round_ := Vector3(-sin(a), cos(a), 0)
	var up := round_ if side else -round_
	var bar := Transform3D(_wheel_rest.basis.orthonormalized(), _wheel_rest.origin)
	return HelmHands.round_bar(side, bar * (out * RIM), bar.basis * up, bar.basis * (out * 0.5 + Vector3(0, 0, -0.86)))

## The present grip on the rim, in the boat's space.
func wrist(side: int) -> Transform3D:
	return _wrist(side, _t, wheel_angle)

func _wrist(side: int, t: float, turn: float) -> Transform3D:
	var hold := _hold(side, t)
	if hold[2] <= 0.0:
		return _on_rim(side, hold[0], turn)
	var p := smoothstep(0.0, 1.0, float(hold[2]))
	var out := _on_rim(side, hold[0], turn).interpolate_with(_on_rim(side, hold[1], turn), p)
	return out.translated(_wheel_rest.basis.orthonormalized() * Vector3(0.02 * (side * 2 - 1), 0, 0.055) * sin(PI * hold[2]))

func _set_hands(t: float) -> void:
	for side in 2:
		grip[side] = 1.0
		hand_at[side] = null
		curl[side] = 1.0
		hands.pointing[side] = 0.0
		hands.spread[side] = 0.0
		var hold := _hold(side, t)
		if hold[2] > 0.0:
			curl[side] = 1.0 - 0.6 * sin(PI * hold[2])
		var job := _job(side, t)
		if not job:
			continue
		var stops: Array = [[job.from, _wrist(side, job.from, wheel_angle), 1.0, 0.0]]
		stops.append_array(job.stops)
		stops.append([job.to, _on_rim(side, job.back, wheel_angle), 1.0, 0.0])
		for i in stops.size() - 1:
			if t >= stops[i][0] and t <= stops[i + 1][0]:
				var span: float = maxf(stops[i + 1][0] - stops[i][0], 0.01)
				var p := smoothstep(0.0, 1.0, (t - stops[i][0]) / span)
				var here: Transform3D = (stops[i][1] as Transform3D).interpolate_with(stops[i + 1][1], p)
				# Off the rim towards us first, and onto it the same way.
				if i == 0 or i == stops.size() - 2:
					here.origin += Vector3(0, 0.03, 0.05) * sin(PI * p)
					curl[side] = lerpf(stops[i][2], stops[i + 1][2], p) - 0.35 * sin(PI * p)
				else:
					curl[side] = lerpf(stops[i][2], stops[i + 1][2], p)
				hands.pointing[side] = lerpf(stops[i][3], stops[i + 1][3], p)
				hand_at[side] = here
				grip[side] = 0.0
				break

# ---- the eye, and Tully --------------------------------------------------

## A value that goes from key to key: [when it starts to change, how long it takes, value].
static func track(keys: Array, t: float) -> Variant:
	var out: Variant = keys[0][2]
	for key: Array in keys:
		if t <= key[0]:
			break
		var p := smoothstep(0.0, 1.0, clampf((t - key[0]) / maxf(key[1], 0.001), 0.0, 1.0))
		out = lerp(out, key[2], p)
	return out

## Where Marlow looks: yaw to port and pitch up, in degrees, from the seat.
const GAZE := [
	[0.0, 0.0, Vector2(3, -9)], [2.5, 1.3, Vector2(56, -13)], [4.4, 0.8, Vector2(42, -27)], [6.1, 1.4, Vector2(61, -9)], [10.9, 1.4, Vector2(15, -6)],
	[13.9, 1.0, Vector2(50, -33)], [15.6, 1.3, Vector2(59, -10)], [17.2, 1.2, Vector2(6, -9)],
	[18.7, 0.9, Vector2(52, -36)], [21.9, 1.3, Vector2(13, -5)], [25.6, 1.4, Vector2(4, -9)], [29.4, 1.3, Vector2(60, -9)], [33.4, 1.6, Vector2(11, -6)],
	[35.9, 1.2, Vector2(4, -2.5)], [40.9, 1.2, Vector2(3, -6)], [45.7, 0.8, Vector2(-3, -13)], [47.4, 1.0, Vector2(-2, -4)],
	[50.2, 0.6, Vector2(7, -3)], [51.6, 1.2, Vector2(13, -5)], [53.4, 1.4, Vector2(15, 0)],
	# The water falls, something stands up to starboard, and it has us
	[55.05, 0.55, Vector2(-27, 1)], [57.0, 0.7, Vector2(12, -4)],
]
## Leaning: from the seat, in metres.
const LEAN := [
	[0.0, 0.0, Vector3.ZERO], [4.2, 0.9, Vector3(-0.13, -0.04, -0.12)], [5.8, 1.1, Vector3.ZERO], [18.6, 0.9, Vector3(-0.16, -0.03, -0.05)], [21.7, 1.0, Vector3.ZERO],
	[35.2, 1.0, Vector3(0, 0.0, -0.08)], [41.0, 1.6, Vector3.ZERO], [45.8, 0.9, Vector3(0.13, -0.04, -0.22)], [48.0, 0.9, Vector3.ZERO],
]
const TULLY_TURN := [[0.0, 0.0, 6.0], [3.0, 0.7, -14.0], [6.4, 0.9, -38.0], [10.5, 1.0, 4.0], [14.6, 0.8, -26.0], [17.0, 1.0, 0.0], [20.6, 0.9, -34.0], [26.6, 1.0, -6.0],
	[30.9, 0.8, -40.0], [33.6, 0.9, -5.0], [42.3, 0.7, -24.0], [44.4, 0.9, 6.0], [48.0, 0.6, -36.0], [50.0, 0.7, 10.0]]
## What Tully looks at: a point in the boat.
const OUT := Vector3(-1.2, 3.0, -9.0)
const US := Vector3(0.5, 3.05, -1.95)
const ON_CHART := Vector3(-0.09, 2.38, -2.4)
const TULLY_LOOK := [[0.0, 0.0, OUT], [3.0, 0.6, US], [5.5, 0.5, Vector3(-0.82, 2.7, -2.9)], [7.95, 0.6, US], [10.4, 0.8, OUT], [13.9, 0.5, ON_CHART], [14.9, 0.6, US],
	[17.0, 0.8, OUT], [19.6, 0.7, ON_CHART], [24.2, 0.7, US], [26.6, 0.8, OUT], [28.8, 0.7, ON_CHART], [31.2, 0.6, US], [33.4, 0.8, OUT],
	[42.1, 0.5, US], [44.4, 0.8, OUT], [48.2, 0.5, US], [50.0, 0.6, OUT]]
const TULLY_STEP := [[0.0, 0.0, Vector3.ZERO], [33.0, 0.7, Vector3(0.05, 0.2, -0.12)], [33.6, 1.0, Vector3(0.36, 0.2, -0.36)], [41.1, 0.8, Vector3(0.36, 0.2, -0.24)], [44.0, 0.9, Vector3(0.05, 0.2, -0.12)], [44.8, 0.5, Vector3.ZERO]]
## How far the arms are held otherwise than the clips have them, in degrees, forward and up: right shoulder, right elbow, left shoulder,
## left elbow. Clear of the chart board, the console and the taller crate; where a hand swings up past the edge of the board, or down, it is
## drawn back for that moment. At 21 it lets Marlow's arm go back over the chart, at 43 it stays over the hand on the wheel.
const TULLY_ARMS := [[0.0, 0.0, Vector4(0, 16, -12, 4)], [2.8, 0.4, Vector4(-22, 33, -12, 4)], [3.45, 0.4, Vector4(0, 16, -12, 4)],
	[4.4, 0.35, Vector4(-20, 21, -12, 4)], [5.5, 0.4, Vector4(0, 16, -12, 4)], [20.7, 0.4, Vector4(-14, 12, -12, 4)], [21.4, 0.5, Vector4(0, 16, -12, 4)],
	[27.2, 0.4, Vector4(0, 36, -12, 4)], [27.76, 0.15, Vector4(0, 16, -12, 4)], [34.6, 0.6, Vector4(0, 0, -17, 0)], [41.6, 0.8, Vector4(0, 20, -18, -8)],
	[44.1, 0.6, Vector4(-38, -4, -18, -8)], [45.2, 0.8, Vector4(-38, -4, 0, 0)]]
const POINT := Vector2(35.2, 41.0)
const POINT_OUT := 0.42
## The claw ends a little under the lamp it means; its tip lies to the right of the joint that is aimed. In radians.
const UNDER := 0.17
const ASIDE := 0.13

func _set_eye(t: float) -> void:
	var look: Vector2 = track(GAZE, t)
	var still := 0.25 if Settings.on(&"reduce_motion") else 1.0
	var tilt := boat.rotation
	var breath := sin(t * TAU / 3.7)
	# The body rides the seat a moment behind the boat, and the head keeps more or less upright.
	var place: Vector3 = EYE + (track(LEAN, t) as Vector3)
	place += Vector3(tilt.z * 0.22, breath * 0.007 - absf(tilt.z) * 0.03, -tilt.x * 0.16 + breath * 0.004) * still
	var wander := Vector2(sin(t * 0.71) * 0.5 + sin(t * 1.9 + 1.0) * 0.16, sin(t * 0.53 + 1.0) * 0.4 + breath * 0.25 + sin(t * 2.3) * 0.1) * still
	var turned := Basis.from_euler(Vector3(deg_to_rad(look.y + wander.y), deg_to_rad(look.x + wander.x), 0))
	# Whoever looks for a light keeps the eyes on it, and lets the cabin go up and down round them.
	var intent := smoothstep(35.0, 35.8, t) - smoothstep(40.8, 42.0, t) + smoothstep(46.9, 47.9, t) - smoothstep(51.0, 52.5, t)
	var upright := Basis.from_euler(Vector3(-tilt.x * lerpf(0.5 if still == 1.0 else 0.8, 0.85, intent), 0, -tilt.z * (0.5 if still == 1.0 else 0.9)))
	eye = Transform3D(upright * turned, place)
	fov = Settings.vertical_fov()

func _set_tully(t: float) -> void:
	tully.position = TULLY_AT + (track(TULLY_STEP, t) as Vector3)
	var tilt := boat.rotation
	var lean := smoothstep(34.8, 35.6, t) - smoothstep(41.0, 42.0, t)
	# The arm stays on the lamp, whatever the bow does.
	tully.rotation = Vector3(-tilt.x * lerpf(0.55, 1.0, lean) + lean * 0.17, deg_to_rad(track(TULLY_TURN, t)), -tilt.z * 0.55)
	var head := tully.transform.affine_inverse() * (track(TULLY_LOOK, t) as Vector3) - Vector3(0, 1.0, 0)
	var way := head.normalized()
	_head.look = Vector2(clampf(atan2(-way.x, -way.z), -1.2, 1.2), clampf(asin(way.y), -0.6, 0.6))
	_aim.held = track(TULLY_ARMS, t)
	_aim.weight = lean if _jetty_lamp else 0.0
	if _aim.weight > 0.0:
		var seat := boat.global_transform * eye
		var way_ := (_jetty_lamp.global_position - seat.origin).normalized()
		_aim.target = _aim.along(seat.origin, way_.rotated(seat.basis.y.normalized(), ASIDE).rotated(seat.basis.x.normalized(), -UNDER))
	# The arm goes out and stays out.
	if t > POINT.x and t < POINT.y + 1.0:
		if tully.player.current_animation != "point" and t < POINT.y:
			tully.play(&"point", 0.25)
		if tully.player.current_animation == "point":
			tully.player.speed_scale = 0.0 if tully.player.current_animation_position >= POINT_OUT and t < POINT.y else 1.0
	else:
		tully.player.speed_scale = 1.0
		# What was drawn once in the black beforehand has begun it, and it would go on by itself until the first line.
		if t < POINT.x and tully.player.current_animation == "point":
			tully.play(tully.rest, 0.0)

# ---- every frame ---------------------------------------------------------

func at(t: float) -> void:
	_t = t
	course.transform = _place(t)
	var s := _sample(t)
	boat.transform = _rides[s[0]].interpolate_with(_rides[s[0] + 1], s[1])
	wheel_angle = wheel_at(t)
	_set_hands(t)
	_set_eye(t)
	_set_tully(t)
	var lit := 1.0 if t > 19.75 else 0.0
	_chart_lamp.light_energy = 0.5 * lit
	# The mug goes to leeward and stops at the lip. While she is seen from outside it goes back, out of the way of Tully on the taller crate.
	var slid := smoothstep(13.6, 14.5, t) - 0.35 * smoothstep(16.0, 17.6, t) + 0.35 * smoothstep(20.0, 20.9, t) - 0.93 * smoothstep(24.2, 25.4, t)
	mug.position = FLAP + Vector3(lerpf(0.09, -0.115, slid), 0.012, 0.12)
	mug.rotation.y = 0.6 + slid * 1.1
	if not _dark:
		var tired := 1.0 - 0.12 * float(sin(t * 31.0) * sin(t * 7.3) > 0.86)
		for l in _lamps:
			(l[0] as Light3D).light_energy = l[1] * tired

## Puts the wheel, the arms and the lever where the numbers say. After the wreck has had its say.
func dress() -> void:
	_wheel.transform = _wheel_rest * Transform3D(Basis(Vector3.BACK, -wheel_angle), Vector3.ZERO)
	var pulled := smoothstep(0.0, 1.0, clampf((_t - 47.0) / 0.8, 0.0, 1.0))
	_station.at(_t, pulled, course.rotation.y + boat.rotation.y, boat.rotation)
	var body := Basis.from_euler(Vector3(0, eye.basis.get_euler().y * 0.15, 0))
	for side in 2:
		var held: Transform3D = hand_at[side] if hand_at[side] != null else _wrist(side, _t, wheel_angle)
		var out := side * 2.0 - 1.0
		hands.pose(side, eye.origin + body * Vector3(SHOULDER.x * out, SHOULDER.y, SHOULDER.z), held, curl[side])

## The power goes: everything in the wheelhouse that shone.
func blackout() -> void:
	_dark = true
	for l in _lamps:
		(l[0] as Light3D).light_energy = 0.0
	_chart_lamp.hide()
	_station.blackout()
	for paint in _shining:
		paint.emission_energy_multiplier = 0.0
