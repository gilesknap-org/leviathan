class_name Crosshair extends Control
# Reticle, hit markers, damage direction, reload and heat arcs, interaction hold ring.

var player: Player
var alpha := 1.0

var _hit := 0.0
var _hit_weak := false
var _hit_dull := false
var _hit_kill := false
var _hurts: Array[Dictionary] = []
var _gap := 10.0
var _compass := Vector3.INF
var _compass_time := 0.0
var _compass_far := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func setup(owner_player: Player) -> void:
	player = owner_player
	player.hit_landed.connect(_on_hit)
	player.hurt.connect(_on_hurt)
	player.sensed.connect(_on_sense)

func _on_hit(hit: Hit, killed: bool) -> void:
	# Pellets arrive together; keep the best of them.
	var fresh := _hit < 0.85
	_hit_dull = hit.blocked
	_hit_weak = hit.weak or (_hit_weak and not fresh)
	_hit_kill = killed or (_hit_kill and not fresh)
	_hit = 1.0
	if killed:
		Sfx.play(&"ui_kill")
	elif fresh:
		Sfx.play(&"ui_hit_weak" if hit.weak else (&"ui_hit_dull" if hit.blocked else &"ui_hit"))

func _on_hurt(amount: float, angle: float, hit: Hit) -> void:
	if hit.kind == &"acid" and hit.source == null:
		return
	_hurts.append({world = player.view.yaw - angle, time = 1.4, power = clampf(amount / 25.0, 0.4, 1.0)})
	if _hurts.size() > 5:
		_hurts.pop_front()

func _on_sense(point: Vector3, distance: float) -> void:
	_compass = point
	_compass_far = distance
	_compass_time = 2.6 if point != Vector3.INF else 0.0

func _process(delta: float) -> void:
	_hit = maxf(_hit - delta * (2.6 if _hit_kill else 4.5), 0.0)
	_compass_time = maxf(_compass_time - delta, 0.0)
	for i in range(_hurts.size() - 1, -1, -1):
		_hurts[i].time -= delta
		if _hurts[i].time <= 0.0:
			_hurts.remove_at(i)
	if player:
		var degrees := player.arsenal.spread()
		var view := get_viewport_rect().size.y * 0.5
		var want := tan(deg_to_rad(degrees)) / tan(deg_to_rad(maxf(player.view.camera.fov, 20.0) * 0.5)) * view
		_gap = lerpf(_gap, clampf(want, 3.0, 130.0), 1.0 - exp(-22.0 * delta))
	queue_redraw()

func _draw() -> void:
	if not player:
		return
	var c := size * 0.5
	if player.alive and player.controlled:
		_reticle(c)
		_arcs(c)
		_grapple_hint()
	_markers(c)
	_damage(c)
	_bearing(c)

func _reticle(c: Vector2) -> void:
	var arsenal := player.arsenal
	if not arsenal.data or arsenal.wheel_open:
		return
	var shade := Color(0, 0, 0, 0.55 * alpha)
	var ink := Color(Look.BONE, 0.9 * alpha)
	if player.view.assist.on_target:
		ink = Color(Look.SAFE_BLUE if Settings.on(&"colour_safe") else Color("ff5040"), 0.95 * alpha)
	var hide := 1.0 - arsenal.aim_amount * 0.75
	match arsenal.current:
		&"rivet_gun":
			hide = 1.0 - arsenal.aim_amount
			_ring(c, ink, shade, arsenal.aim_amount)
			var tick := 7.0
			for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
				var a := c + d * (_gap + 3.0)
				draw_line(a, a + d * tick, Color(shade, shade.a * hide), 4.0)
				draw_line(a, a + d * tick, Color(ink, ink.a * hide), 2.0)
			draw_circle(c, 2.6, shade)
			draw_circle(c, 1.6, ink)
		&"breacher":
			var r := maxf(_gap, 16.0)
			for i in 4:
				var a := i * PI * 0.5 + PI * 0.25
				draw_arc(c, r, a - 0.42, a + 0.42, 10, shade, 4.0, true)
				draw_arc(c, r, a - 0.42, a + 0.42, 10, ink, 2.0, true)
			draw_circle(c, 1.6, ink)
		&"arc_lance":
			for i in 3:
				var a := i * TAU / 3.0 - PI * 0.5
				var out := Vector2(cos(a), sin(a))
				draw_line(c + out * 9.0, c + out * 17.0, shade, 4.0)
				draw_line(c + out * 9.0, c + out * 17.0, ink if player.view.assist.on_target else Color("a8d8ff"), 2.0)
		_:
			draw_circle(c, 2.6, shade)
			draw_circle(c, 1.6, ink)

## Through the sights: a fine ring with a mark at each quarter, closing in as the picture grows.
func _ring(c: Vector2, ink: Color, shade: Color, amount: float) -> void:
	if amount < 0.05:
		return
	var r := size.y * lerpf(0.05, 0.033, ease(amount, -1.6))
	for pass_ in 2:
		var color := Color(ink, ink.a * amount * 0.85) if pass_ else Color(shade, shade.a * amount * 0.7)
		var wide := 1.5 if pass_ else 3.5
		draw_arc(c, r, 0.0, TAU, 64, color, wide, true)
		for i in 4:
			var d := Vector2.from_angle(i * PI * 0.5)
			draw_line(c + d * r, c + d * r * 1.28, color, wide, true)

func _arcs(c: Vector2) -> void:
	var arsenal := player.arsenal
	if arsenal.reloading():
		draw_arc(c, 26.0, -PI * 0.5, -PI * 0.5 + TAU * arsenal.reload_progress(), 40, Color(Look.BONE, 0.7), 2.0, true)
	if arsenal.current == &"arc_lance" and arsenal.heat > 0.01:
		var hot := Color("a8d8ff").lerp(Look.RED, arsenal.heat * arsenal.heat)
		draw_arc(c, 30.0, PI * 0.75, PI * 2.25, 40, Color(0, 0, 0, 0.35), 4.0, true)
		draw_arc(c, 30.0, PI * 0.75, PI * 0.75 + PI * 1.5 * minf(arsenal.heat, 1.0), 40, hot, 3.0, true)
	var need: float = player.interact.target.hold_time if player.interact.busy() else 0.0
	if need > 0.0 and player.interact.progress > 0.0:
		draw_arc(c, 34.0, -PI * 0.5, -PI * 0.5 + TAU * player.interact.progress / need, 48, Look.AMBER, 4.0, true)

func _markers(c: Vector2) -> void:
	if _hit <= 0.0:
		return
	var safe := Settings.on(&"colour_safe")
	var color := Color(Look.DIM, 0.6) if _hit_dull else Look.BONE
	if _hit_weak:
		color = Look.SAFE_BLUE if safe else Color("ffb02e")
	if _hit_kill:
		color = Color.WHITE if safe else Color("ff4a30")
	color.a = clampf(_hit * 1.6, 0.0, 1.0)
	var pop := ease(1.0 - _hit, 0.3)
	var near := 7.0 + pop * (9.0 if _hit_kill else 4.0)
	var far := near + (13.0 if _hit_weak or _hit_kill else (3.0 if _hit_dull else 8.0))
	for i in 4:
		var d := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
		draw_line(c + d * near, c + d * far, Color(0, 0, 0, color.a * 0.6), 5.0 if _hit_weak else 4.0, true)
		draw_line(c + d * near, c + d * far, color, 3.0 if _hit_weak else 2.0, true)
	# Weak-point hits also change shape, so colour is never the only cue.
	if _hit_weak:
		var r := near + 1.0
		draw_polyline(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)]), color, 2.0, true)

func _damage(c: Vector2) -> void:
	for h in _hurts:
		var a: float = player.view.yaw - h.world - PI * 0.5
		var fade := clampf(h.time, 0.0, 1.0)
		var r := minf(size.y * 0.2, 210.0) + (1.0 - fade) * 14.0
		var color := Look.SAFE_BLUE if Settings.on(&"colour_safe") else Look.RED
		for k in 3:
			var half: float = (0.30 - k * 0.07) * h.power
			draw_arc(c, r + k * 5.0, a - half, a + half, 18, Color(color, fade * (0.85 - k * 0.25)), 6.0 - k, true)

func _grapple_hint() -> void:
	if not Game.loadout.has_weapon(&"grapple") or player.arsenal.grapple.phase != Grapple.Phase.IDLE:
		return
	if Engine.get_process_frames() % 4 == 0 or not is_instance_valid(_anchor):
		_anchor = player.arsenal.grapple.candidate()
	if not _anchor:
		return
	var at: Vector3 = _anchor.hook_point() if _anchor.is_in_group(&"enemy") else _anchor.global_position
	var camera := player.view.camera
	if camera.is_position_behind(at):
		return
	var p := camera.unproject_position(at)
	var ready_ := player.arsenal.grapple.cooldown <= 0.0
	var color := Color(Look.AMBER if ready_ else Look.DIM, 0.9)
	for i in 4:
		var a := i * PI * 0.5 + PI * 0.25
		draw_arc(p, 17.0, a - 0.35, a + 0.35, 8, color, 2.0, true)

var _anchor: Node3D

## A brief notch on a ring: which way, and roughly how far. Then it is gone.
func _bearing(c: Vector2) -> void:
	if _compass_time <= 0.0:
		return
	var to := _compass - player.global_position
	var angle := atan2(-to.x, -to.z)
	var a := player.view.yaw - angle - PI * 0.5
	var fade := clampf(_compass_time, 0.0, 1.0) * clampf((2.6 - _compass_time) * 4.0, 0.0, 1.0)
	var r := size.y * 0.27
	draw_arc(c, r, a - 0.5, a + 0.5, 40, Color(Look.AMBER, 0.18 * fade), 2.0, true)
	draw_arc(c, r, a - 0.05, a + 0.05, 8, Color(Look.AMBER, fade), 5.0, true)
	var word := "%d m" % roundi(_compass_far)
	if absf(to.y) > 3.5:
		word += "  ↑" if to.y > 0.0 else "  ↓"
	var face := Look.font(&"SemiBold")
	var at := c + Vector2.from_angle(a) * (r + 30.0)
	draw_string(face, at - Vector2(60, -8), word, HORIZONTAL_ALIGNMENT_CENTER, 120, 20, Color(Look.BONE, fade))
