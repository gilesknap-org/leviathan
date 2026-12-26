extends Staging
# The Nellie comes in, half an hour before the game begins: seen by Marlow from the helm seat and by cameras outside her,
# and from the strike to the jetty planks only by Marlow. This is the timetable and what joins the parts in cutscenes/landing/: the helm, the sea with its storm and island,
# the cameras outside, the wreck, and the coming to. The set lies far out at sea with the level to starboard and a little astern, where neither the seat nor any camera looks: the bow is -Z,
# the island in the middle with its landing towards +Z, calm water at 0. The coming to is in the level itself.

const FAR_OUT := Vector3(-2850, 0, -930)
## The storyboard counts from the first picture. The parts' clock, and every time in here and in them, counts from the first
## one in the wheelhouse, so much later: _now() is that.
const HEAD := LandingOutside.HEAD
## Whether the first shot flies into Marlow's hood, or is cut.
const FLOWN: bool = LandingOutside.SHOTS[&"a"].y < HEAD
## When each line is said.
const CUES := {
	&"land_02": 2.0, &"land_03": 3.2, &"land_01": 5.5, &"land_04": 12.5, &"land_05": 15.0, &"land_06": 18.5, &"land_07": 21.0, &"land_08": 28.5,
	&"land_09": 31.7, &"land_10": 36.8, &"land_11": 40.7, &"land_12": 42.7, &"land_13": 45.2, &"land_14": 48.4, &"land_15": 55.95,
}
const WAVE := 56.5
const ASHORE_AFTER := 3.26
## How far the player may look round from the seat, in radians, and how soon the view comes back.
const LOOK := Vector2(0.35, 0.2)
const RETURN := 1.1
## From when to when the long take turns from the outside's light to the cabin's, once the lens is past the door; and when Marlow's shadow goes, far off.
const IN := Vector2(-1.75, -0.7)
const SHADE := -4.0
## Moments (board seconds) that are drawn once in the black before the first picture: what comes into view there for the first time
## would hold the picture up. A frame each.
const WARM: Array[float] = [8.0, 11.0, 13.8, 15.1, 19.2, 21.8, 22.7, 23.4, 37.0, 46.6, 60.5, 79.3, 80.4, 81.0]

var _beats := {}
var _helm := LandingHelm.new()
var _sea := LandingSea.new()
var _storm := LandingStorm.new()
var _island := LandingIsland.new()
var _outside := LandingOutside.new()
var _wreck := LandingWreck.new()
var _ashore := LandingAshore.new()
var _moss := LandingMoss.new()
var _sound := HelmSound.new()
var _hood := LandingHood.new()
var _out := false
var _was_out := false
var _ear := Vector3.ZERO
var _came := Transform3D.IDENTITY
var _came_at := LandingHood.EYES
var _her_lamps := {}
var _her_glows := {}
var _look := Vector2.ZERO
var _mouse := Vector2.ZERO
var _far := 600.0
var _near := 0.05
var _landed := false
var _warm := 0
var _warming := false
var _lit_from := 0.1

func _direct() -> void:
	bars = 0.0
	position = FAR_OUT
	_keep_time()
	var ashore := WAVE + LandingWreck.BLACK + ASHORE_AFTER
	_beats = {outside = -HEAD, cabin = 0.0, file = 18.5, island = 37.4, approach = 49.5, wave = WAVE, strike = WAVE + LandingWreck.STRIKE,
		black = WAVE + LandingWreck.BLACK, ashore = ashore, control = ashore + LandingAshore.LENGTH}
	# It ends by its own clock, see _process(): the voices may have put that right on the way.
	length = HEAD + _beats.control + 3.0
	for part: Node3D in [_sea, _storm, _island, _helm, _outside, _wreck, _ashore]:
		add_child(part)
	add_child(_sound)
	add_child(_hood)
	_sea.build(self, _beats)
	_island.build(self, _beats)
	_helm.build(self, _beats, _sea, _storm)
	_storm.build(self, _helm.boat, _beats)
	_storm.indoors(true)
	_storm.environment.ambient_light_energy = 0.5
	for voice: AudioStreamPlayer3D in _loops:
		_sound.add(voice, 0.0, 15.5, false, -9.0, 2.0)
	_outside.build(_helm, _sea)
	for lamp: Light3D in _outside._lamps:
		_her_lamps[lamp] = lamp.light_energy
	for quad: MeshInstance3D in _outside._halos:
		var glow := quad.material_override as ShaderMaterial
		_her_glows[glow] = glow.get_shader_parameter(&"power")
	_helm.hands.cover((_outside._coat.find_child("coat", true, false) as MeshInstance3D).material_override)
	_helm.hands.seen_from_outside(false)
	_wreck.build(self, _helm, _beats)
	add_child(_moss)
	_moss.build(_helm, _beats)
	_ashore.build(self, marlow())
	_far = _camera.far
	_near = _camera.near
	_camera.far = 4000.0
	_camera.near = 0.04
	_camera.environment = _storm.environment
	_sound.add(loop(&"radio_hiss", _helm.boat.find_child("radio", true, false), -6.0), 0.0, HelmSound.NEVER, true)
	_sound.add(loop(&"sea", _helm.course, -4.0), 0.0, 12.5, false, -16.0, 3.0)
	_sound.add(loop(&"grass_wind", _helm.course), -16.0, 2.0, false, 5.0, 7.0)
	_sound.add(loop(&"waterfall_loop", _helm.course), -20.0, -4.0, false, -14.0, 6.0)
	var engine := loop(&"boat_engine", _helm.boat)
	_sound.add(engine, 0.0, -3.0, true)
	act(HEAD + _beats.strike, func() -> void: if engine: engine.stop())
	_noises()
	# Everything is placed by _frame(); this makes the camera ours.
	shot(0.0, Vector3.ZERO, Vector3.FORWARD)

## Turns the times the lines are wanted at into silences between them.
func _keep_time() -> void:
	var clock := -HEAD
	var waits := {}
	for entry: Dictionary in Story.script_data.cutscenes[String(id)]:
		var line := StringName(entry.id)
		waits[line] = maxf(CUES[line] - clock, 0.05)
		clock += waits[line] + Story.voice_length(line, entry.text) + 0.15
	pauses = waits

func _now() -> float:
	return _time - HEAD

func marlow() -> Player:
	return (Game.level as Level).player

func _noises() -> void:
	# Read now, not when they are first heard
	for name_: StringName in [&"thunder", &"door_close", &"spanner_hit_metal", &"deckchair", &"log_open", &"switch", &"pipe_scratch", &"cup", &"bandstand_creak"]:
		Sfx.variants(name_)
	for noise: Array in [[0.9, &"deckchair", -12.0], [5.38, &"log_open", -6.0], [5.38, &"switch", -8.0], [13.6, &"pipe_scratch", -22.0], [14.45, &"cup", -4.0],
			[19.72, &"switch", -4.0], [20.85, &"cup", -12.0], [25.0, &"bandstand_creak", -10.0], [46.9, &"switch", -8.0],
			# What the thunder after the great flash shakes on the shelf
			[40.3, &"cup", -9.0], [40.44, &"pipe_scratch", -17.0], [40.8, &"cup", -14.0], [41.3, &"bandstand_creak", -14.0]]:
		sound(HEAD + noise[0], noise[1], _helm.boat, noise[2])
	if FLOWN:
		# The roll throws the cabin door shut behind us, and the storm out
		sound(HEAD + LandingHood.EYES - 0.02, &"door_close", _helm.boat, 0.0)
		sound(HEAD + LandingHood.EYES + 0.05, &"spanner_hit_metal", _helm.boat, -16.0)

# ---- every frame -------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _playing:
		_mouse += (event as InputEventMouseMotion).screen_relative

func _process(delta: float) -> void:
	_look_round(delta)
	super(delta)
	if _now() >= _beats.control:
		set_process(false)
		Story.end_cutscene()

func _look_round(delta: float) -> void:
	var flip := -1.0 if Settings.on(&"invert_y") else 1.0
	var by := _mouse * PlayerView.MOUSE * Settings.num(&"mouse_sensitivity")
	_mouse = Vector2.ZERO
	var stick := Vector2(Input.get_action_raw_strength(&"look_right") - Input.get_action_raw_strength(&"look_left"),
		Input.get_action_raw_strength(&"look_down") - Input.get_action_raw_strength(&"look_up"))
	stick = PlayerView.shape_stick(stick, Settings.num(&"dead_zone"), Settings.num(&"outer_zone"), Settings.num(&"pad_curve"))
	by += stick * delta * 1.1
	# The further round, the heavier; let go, and it comes back.
	var room := Vector2(1.0 - pow(absf(_look.x) / LOOK.x, 2.0), 1.0 - pow(absf(_look.y) / LOOK.y, 2.0))
	_look += Vector2(-by.x * (room.x if -by.x * _look.x > 0.0 else 1.0), -by.y * flip * (room.y if -by.y * flip * _look.y > 0.0 else 1.0))
	_look = _look.clamp(-LOOK, LOOK)
	_look *= exp(-RETURN * delta)
	if _now() > _beats.wave - 1.45 or _out:
		_look *= exp(-7.0 * delta)

## Nothing of the level is heard behind the scene: no knock and no words for one before the player has the controls,
## and none of its weather before the jetty.
func _hold_level(quiet: bool) -> void:
	var world := WorldFx.current
	if world:
		world.beating = false
	var zone := (Game.level as Level).zone
	Music.set_ambience(&"" if quiet else (zone.ambience if zone else &"amb_storm"))

func _frame() -> void:
	_hold_level(_now() < _beats.black)
	if _warm < WARM.size() and _time < 2.0:
		var time := _time
		_time = WARM[_warm]
		_warm += 1
		_warming = true
		_show()
		_warming = false
		_time = time
		_lit_from = maxf(time + 0.05, 0.1)
		return
	_show()

func _show() -> void:
	var t := _now()
	if t >= _beats.black and not _landed:
		_landed = true
		_leave_sea()
	if _landed:
		_ashore.at(t - _beats.ashore)
		_camera.global_transform = _ashore.eye()
		_camera.fov = _ashore.fov()
		return
	var boat := global_transform.affine_inverse() * _helm.boat.global_transform
	_helm.at(t)
	if t >= _beats.approach:
		_wreck._sound.silent = _warming
		_wreck.at(t - _beats.wave)
	_helm.dress()
	_moss.at(t)
	boat = global_transform.affine_inverse() * _helm.boat.global_transform
	_sea.at(t, boat)
	_storm.at(t, boat)
	var eye := _helm.boat.global_transform * _helm.eye
	eye.basis = eye.basis.orthonormalized() * Basis.from_euler(Vector3(_look.y, _look.x, 0))
	var fov := _helm.fov
	# Every frame: it also puts its own lamps out when it is done.
	_outside.at(_time, t, _helm.course.transform)
	if _out != (LandingOutside.shot_at(_time) != &""):
		_cut(not _out)
	var seat := eye
	if _out:
		eye = global_transform * _outside.eye
		fov = _outside.fov
		_camera.near = _outside.near
		_came = seat.affine_inverse() * eye
		_came_at = t
	elif FLOWN and t < LandingHood.CLEAR and _came != Transform3D.IDENTITY:
		# The last hand's breadth into the head: no jump in the strip beside the hood
		eye = seat * Transform3D.IDENTITY.interpolate_with(_came, LandingHood.to_go(t, _came_at))
	if FLOWN:
		_hood.at(t)
		_come_in(t)
	if not _warming:
		_hear(eye.origin, t)
	_island.at(t, to_local(eye.origin))
	_camera.global_transform = eye
	_camera.fov = fov

## What only the outside sees is gone by the time the strip beside the hood is Marlow's: her lamps with their glow, the cloud's light
## on her, the panes as they look from out there, and the shadow of somebody who is about to be us.
func _come_in(t: float) -> void:
	var first := LandingOutside.shot_at(_time) == &"a"
	var inside := smoothstep(IN.x, IN.y, t) if first else 0.0
	for lamp: Light3D in _her_lamps:
		lamp.light_energy = _her_lamps[lamp] * (1.0 - inside)
	for glow: ShaderMaterial in _her_glows:
		glow.set_shader_parameter(&"power", _her_glows[glow] * (1.0 - inside))
	if _out:
		_storm.coming_in(inside)
	if first:
		_outside._moon.light_energy = LandingOutside.MOON[&"a"][1] * (1.0 - inside)
	for part: GeometryInstance3D in _outside._coat.find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if first and t > SHADE else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## The ear is where the lens is: high or low over the water, in the open, in the doorway or at the wheel.
func _hear(at: Vector3, t: float) -> void:
	var delta := get_process_delta_time()
	var speed := at.distance_to(_ear) / delta if _out and _was_out and delta > 0.0 else 0.0
	_ear = at
	_was_out = _out
	var open := float(_out)
	var aboard := _helm.boat.global_transform.affine_inverse() * at
	if _out and absf(aboard.x) < 1.5 and aboard.y < 3.8 and aboard.z > -3.2:
		open = smoothstep(-1.4, 0.9, aboard.z) * 0.85 + 0.15
	var wave: float = _beats.wave
	_sound.hush = 9.0 * (smoothstep(-1.95, -1.45, t - wave) - smoothstep(-0.9, 0.1, t - wave))
	_sound.at(open, t >= _beats.strike, to_local(at).y, speed, delta)

## Out of the wheelhouse or back into it. Clock, boat and sea know nothing of it.
func _cut(out: bool) -> void:
	_out = out
	_helm.hands.seen_from_outside(out)
	if not out:
		_camera.near = 0.04
	for part: Node in [_sea, _storm, _island, _helm]:
		if part.has_method(&"outside"):
			part.call(&"outside", out)

## In the black: the set is put away, and the camera is the level's again.
func _leave_sea() -> void:
	_storm.indoors(false)
	for part: Node3D in [_sea, _storm, _island, _helm, _outside]:
		part.hide()
		part.process_mode = Node.PROCESS_MODE_DISABLED
	_give_back()

func _give_back() -> void:
	_camera.far = _far
	_camera.near = _near
	_camera.environment = null

func darkness() -> float:
	var out := super()
	if _time < 2.0:
		out = maxf(out, 1.0 - smoothstep(_lit_from, maxf(0.7, _lit_from + 0.3), _time) if _warm >= WARM.size() else 1.0)
	if _beats and _now() >= _beats.black:
		out = maxf(out, _ashore.darkness(_now() - _beats.ashore))
	elif _beats and _now() >= _beats.wave:
		out = maxf(out, _wreck.darkness(_now() - _beats.wave))
	return out

func shot_name() -> String:
	var out := ""
	for beat: StringName in _beats:
		if _now() >= _beats[beat]:
			out = beat
	var outside := LandingOutside.shot_at(_time)
	return "outside " + outside if outside else out

func _settle() -> void:
	_hold_level(false)
	if WorldFx.current:
		WorldFx.current.beating = true
		WorldFx.current.since = 0.0
	_wreck.finish()
	_ashore.finish()
	_give_back()
