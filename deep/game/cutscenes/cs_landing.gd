extends Staging
# The Nellie comes in, half an hour before the game begins, seen by Marlow from the helm seat to the jetty planks in one
# take. This is the timetable and what joins the parts in cutscenes/landing/: the helm, the sea with its storm and island,
# the wreck, and the coming to. The set lies far out at sea, clear of the level: the bow is -Z, the island in the middle
# with its landing towards +Z, calm water at 0. The coming to is in the level itself.

const FAR_OUT := Vector3(0, 0, 3000)
const PARTS := "res://cutscenes/landing/%s.gd"
## When each line is said.
const CUES := {
	&"land_02": 2.0, &"land_03": 3.2, &"land_01": 5.5, &"land_04": 12.5, &"land_05": 15.0, &"land_06": 18.5, &"land_07": 21.0, &"land_08": 28.5,
	&"land_09": 31.7, &"land_10": 36.8, &"land_11": 40.7, &"land_12": 42.7, &"land_13": 45.2, &"land_14": 48.4, &"land_15": 57.0,
}
const CABLE := 56.5
const ASHORE_AFTER := 3.26
## How far the player may look round from the seat, in radians, and how soon the view comes back.
const LOOK := Vector2(0.35, 0.2)
const RETURN := 1.1

var _beats := {}
var _helm := LandingHelm.new()
var _sea := LandingSea.new()
var _storm := LandingStorm.new()
var _island := LandingIsland.new()
var _wreck: Node3D
var _ashore: Node3D
var _look := Vector2.ZERO
var _mouse := Vector2.ZERO
var _far := 600.0
var _near := 0.05
var _landed := false

func _direct() -> void:
	bars = 0.0
	position = FAR_OUT
	_keep_time()
	_wreck = _part("wreck")
	_ashore = _part("ashore")
	var strike: float = _wreck.STRIKE if _wreck else 2.7
	var black: float = _wreck.BLACK if _wreck else 3.24
	var ashore := CABLE + black + ASHORE_AFTER
	_beats = {outside = 0.0, cabin = 0.0, file = 18.5, island = 36.0, approach = 51.0, cable = CABLE, strike = CABLE + strike, black = CABLE + black,
		ashore = ashore, control = ashore + (_ashore.LENGTH if _ashore else 0.5)}
	# It ends by its own clock, see _process(): the voices may have put that right on the way.
	length = _beats.control + 3.0
	for part: Node3D in [_sea, _storm, _island, _helm]:
		add_child(part)
	_sea.build(self, _beats)
	_island.build(self, _beats)
	_helm.build(self, _beats, _sea, _storm)
	_storm.build(self, _helm.boat, _beats)
	_storm.indoors(true)
	_storm.environment.ambient_light_energy = 0.5
	if _wreck:
		_wreck.build(self, _helm, _beats)
	if _ashore:
		_ashore.build(self, marlow())
	_far = _camera.far
	_near = _camera.near
	_camera.far = 1500.0
	_camera.near = 0.04
	_camera.environment = _storm.environment
	loop(&"radio_hiss", _helm.boat.find_child("radio", true, false), -6.0)
	loop(&"sea", _helm.course, -4.0)
	var engine := loop(&"boat_engine", _helm.boat)
	act(_beats.strike, func() -> void: if engine: engine.stop())
	_noises()
	# Everything is placed by _frame(); this makes the camera ours.
	shot(0.0, Vector3.ZERO, Vector3.FORWARD)

## Turns the times the lines are wanted at into silences between them.
func _keep_time() -> void:
	var clock := 0.0
	var waits := {}
	for entry: Dictionary in Story.script_data.cutscenes[String(id)]:
		var line := StringName(entry.id)
		waits[line] = maxf(CUES[line] - clock, 0.05)
		clock += waits[line] + Story.voice_length(line, entry.text) + 0.15
	pauses = waits

func _part(name_: String) -> Node3D:
	var path := PARTS % name_
	if not ResourceLoader.exists(path):
		return null
	var out: Node3D = (load(path) as GDScript).new()
	add_child(out)
	return out

func marlow() -> Player:
	return (Game.level as Level).player

func _noises() -> void:
	var cabin := _helm.boat
	sound(0.9, &"deckchair", cabin, -12.0)
	sound(5.38, &"log_open", cabin, -6.0)
	sound(5.38, &"switch", cabin, -8.0)
	sound(13.6, &"pipe_scratch", cabin, -22.0)
	sound(14.45, &"cup", cabin, -4.0)
	sound(19.72, &"switch", cabin, -4.0)
	sound(20.85, &"cup", cabin, -12.0)
	sound(25.0, &"bandstand_creak", cabin, -10.0)
	sound(46.9, &"switch", cabin, -8.0)

# ---- every frame -------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _playing:
		_mouse += (event as InputEventMouseMotion).screen_relative

func _process(delta: float) -> void:
	_look_round(delta)
	super(delta)
	if _time >= _beats.control:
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
	if _time > _beats.cable - 0.6:
		_look *= exp(-7.0 * delta)

func _frame() -> void:
	var t := _time
	if t >= _beats.black and not _landed:
		_landed = true
		_leave_sea()
	if _landed:
		if _ashore:
			_ashore.at(t - _beats.ashore)
			_camera.global_transform = _ashore.eye()
			_camera.fov = _ashore.fov()
		return
	var boat := global_transform.affine_inverse() * _helm.boat.global_transform
	_helm.at(t)
	if _wreck and t >= _beats.approach:
		_wreck.at(t - _beats.cable)
	_helm.dress()
	boat = global_transform.affine_inverse() * _helm.boat.global_transform
	_sea.at(t, boat)
	_storm.at(t, boat)
	var eye := _helm.boat.global_transform * _helm.eye
	eye.basis = eye.basis.orthonormalized() * Basis.from_euler(Vector3(_look.y, _look.x, 0))
	_island.at(t, to_local(eye.origin))
	_camera.global_transform = eye
	_camera.fov = _helm.fov

## In the black: the set is put away, and the camera is the level's again.
func _leave_sea() -> void:
	_storm.indoors(false)
	for part: Node3D in [_sea, _storm, _island, _helm]:
		part.hide()
		part.process_mode = Node.PROCESS_MODE_DISABLED
	_give_back()

func _give_back() -> void:
	_camera.far = _far
	_camera.near = _near
	_camera.environment = null

func darkness() -> float:
	var out := super()
	if _time < 0.0:
		return 1.0
	out = maxf(out, 1.0 - smoothstep(0.1, 1.1, _time))
	if _beats and _time >= _beats.black:
		out = maxf(out, _ashore.darkness(_time - _beats.ashore) if _ashore else 1.0)
	elif _wreck and _beats and _time >= _beats.cable:
		out = maxf(out, _wreck.darkness(_time - _beats.cable))
	return out

func shot_name() -> String:
	var out := ""
	for beat: StringName in _beats:
		if _time >= _beats[beat]:
			out = beat
	return out

func _settle() -> void:
	for part in [_wreck, _ashore]:
		if part:
			part.finish()
	_give_back()
