extends Node

signal landed

const SetPiece = preload("shore_set.gd")
const Body = preload("res://body.gd")
const Controls = preload("res://controls.gd")
const Companion = preload("res://companion.gd")
const SCALE := .30
const PORT := SetPiece.MOUTH
const DROP := 3.65
var scene := SetPiece.new()
var controls := Controls.new()
var shore: Node3D
var camera: Camera3D
var veil: ColorRect
var prompt: Label
var legend: Label
var wind := AudioStreamPlayer.new()
var effects := AudioStreamPlayer.new()
var steps := AudioStreamPlayer.new()
var elapsed := 0.
var hatch := -1.
var fall := -1.
var foot := 0.
var launch := Vector3.ZERO
var launch_look := Vector2.ZERO
var partner_start := Vector3.ZERO
var role := 0
var pad := false
var mouse := 1.
var stick := 1.
var dead := .15
var vertical := 1.
var left_ship := false
var done := false

func start(film: Node3D, prefs: ConfigFile) -> void:
	shore = film.shore
	camera = film.camera
	camera.fov = 76.
	camera.near = .016
	veil = film.iris
	veil.color = Color.BLACK
	prompt = film.caption
	legend = film.help
	for child in film.layer.get_children():
		child.visible = child == veil or child == prompt or child == legend
	prompt.position.y = 650
	prompt.add_theme_font_size_override("font_size",21)
	legend.position.y = 24
	legend.add_theme_font_size_override("font_size",17)
	add_child(scene)
	scene.build(film.craft,shore)
	shore.players = PackedVector2Array([Vector2(SetPiece.X,6.92),Vector2(-1.53,6.49)])
	shore.eyes = Vector2(0,-.11)
	shore.event = -1.
	shore.buddy.show()
	shore.buddy.scale *= SCALE
	shore.shoal.position.y = 0.
	add_child(controls)
	controls.build(prefs,StyleBoxFlat.new(),"user://solo-player.cfg")
	mouse = prefs.get_value("player","Mouse sensitivity",1.)
	stick = prefs.get_value("player","Controller sensitivity",1.)
	dead = prefs.get_value("player","Stick dead zone",.15)
	vertical = -1. if prefs.get_value("player","invert",false) else 1.
	add_child(effects)
	add_child(steps)
	add_child(wind)
	wind.stream = preload("tidal_air.ogg")
	wind.play()
	steps.stream = preload("tread.ogg")
	steps.volume_db = -6.
	if controls.window_focused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	advance(Vector2.ZERO,0.)

func _sound(clip: AudioStreamOggVorbis) -> void:
	effects.stream = clip
	effects.play()

func _input(event: InputEvent) -> void:
	if done or not controls.window_focused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and fall < 0.:
		shore.turn(event.relative*Vector2(1,vertical)*.004*mouse)
	if event is InputEventKey and (event.alt_pressed or event.is_command_or_control_pressed()):
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var k: int = event.physical_keycode if event is InputEventKey else -1
	var b: int = event.button_index if event is InputEventJoypadButton else -1
	pad = b >= 0
	if event.is_action_pressed("ui_cancel") or k == KEY_ESCAPE or b == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		_finish()
	elif fall < 0.:
		if controls.pressed(event,4):
			use()
		elif left_ship and (k == controls.switch_key() or b == controls.switch_pad()):
			swap()

func swap() -> void:
	role = 1-role
	shore.role = role
	shore.buddy.queue_free()
	shore.buddy = Companion.new()
	shore.add_child(shore.buddy)
	shore.buddy.setup(1-role)
	shore.buddy.scale *= SCALE
	shore.eyes = Vector2(0,-.1)
	foot = 0.

func use() -> void:
	if hatch < 0.:
		hatch = 0.
		_sound(preload("seal.ogg"))
	elif shore.players[role].distance_to(PORT) <= 1.92:
		fall = 0.
		var spray := ShaderMaterial.new()
		spray.shader = preload("spray.gdshader")
		spray.set_shader_parameter("grain",scene.craft.grain)
		veil.material = spray
		launch = camera.position
		launch_look = shore.eyes
		partner_start = shore.buddy.position
		prompt.hide()
		legend.hide()
		_sound(preload("slipstream.ogg"))

func _stick(device: int, x: JoyAxis, y: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(device,x),Input.get_joy_axis(device,y))
	if v.length() > dead:
		pad = true
	return v.normalized()*maxf(0.,(v.length()-dead)/(1.-dead))

func _process(delta: float) -> void:
	if done or not controls.window_focused:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var motion := controls.movement()
	if motion:
		pad = false
	for device in Input.get_connected_joypads():
		motion += _stick(device,JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)
		var look := _stick(device,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		shore.turn(look*look.length()*3.3*delta*stick*Vector2(1,vertical))
	advance(motion.limit_length().rotated(-shore.eyes.x),minf(delta,.1))

func _bound(p: Vector2) -> Vector2:
	if p.y > SetPiece.TOE and not left_ship:
		return Vector2(clampf(p.x,SetPiece.X-.29,SetPiece.X+.29),minf(p.y,6.96))
	p = shore.bounded(Vector2(p.x,minf(p.y,SetPiece.TOE)))
	if p.distance_to(PORT) < 1.19:
		p = PORT + PORT.direction_to(p)*1.19
	return p

func _feet(p: Vector2) -> Vector3:
	return Vector3(p.x,scene.height(p),p.y)

func advance(motion: Vector2, delta: float) -> void:
	elapsed += delta
	shore.clock += delta
	if hatch >= 0.:
		hatch += delta
	var opening := smoothstep(.18,1.38,hatch)
	scene.animate(elapsed,opening)
	if fall >= 0.:
		_descend(delta)
		return
	veil.color.a = 1.-smoothstep(.1,1.1,elapsed)
	wind.volume_db = lerpf(-20.,-3.,opening)
	var old: Vector2 = shore.players[role]
	var other: Vector2 = shore.players[1-role]
	var p := old
	if opening >= .95:
		p = _bound(old+motion*delta*1.27)
		if p.y <= SetPiece.TOE:
			left_ship = true
	foot += old.distance_to(p)
	if foot > (.32 if role == 0 else .21):
		foot = 0.
		steps.pitch_scale = (1.12 if role else .86)+.04*sin(elapsed*11.)
		steps.play()
	var buddy := other
	if opening > .55:
		var target := _bound(Vector2(-1.,maxf(-7.32,p.y-1.36)))
		if other.y > SetPiece.TOE:
			target = Vector2(SetPiece.X+.21,SetPiece.TOE-.2)
		buddy = _bound(other.move_toward(target,delta*1.42))
		if buddy.distance_to(p) < .4:
			buddy = _bound(p+p.direction_to(buddy)*.4)
	shore.players[role] = p
	shore.players[1-role] = buddy
	if not shore.entered and p.y < -2.:
		shore.entered = true
		shore.roots = shore.players.duplicate()
		shore.event = 0.
		_sound(preload("reply.ogg"))
	if shore.event >= 0.:
		shore.event += delta
	var gaze := Vector2(.2+.04*p.x,-.135-.015*p.y)
	shore.gaze = shore.gaze.lerp(gaze,1.-exp(-2.*delta))
	shore.pose()
	camera.position = _feet(p)+Vector3.UP*Body.EYES[role]*SCALE
	camera.rotation = Vector3(shore.eyes.y,shore.eyes.x,0.)
	var step := buddy-other
	var face := step if step.length() > .001 else p-buddy
	if shore.event >= 0. and shore.event < 3.:
		face = Vector2(-7,-23)-buddy
	var yaw := atan2(-face.x,-face.y)
	shore.buddy.position = _feet(buddy)
	shore.buddy.rotation.y = lerp_angle(shore.buddy.rotation.y,yaw,1.-exp(-delta*6.))
	shore.buddy.pose(delta,(_feet(buddy)-_feet(other))/SCALE,Vector2(yaw,.12),camera.position,null,Vector3.INF)
	_prompt(p)

func _prompt(p: Vector2) -> void:
	var button := controls.binding(6 if pad else 4)
	var swap_button: String = Controls.PAD_NAMES[controls.switch_pad()] if pad else OS.get_keycode_string(controls.switch_key())
	legend.text = "Skip walk   " + ("B" if pad else "Esc")
	if left_ship:
		legend.text = ("HUMAN" if role == 0 else "ROBOT")+"     /     Switch   "+swap_button+"          "+legend.text
	if hatch < 0.:
		prompt.text = "[ %s ]   Open the hatch" % button
	elif not left_ship:
		prompt.text = "Walk down the ramp   ·   "+("Left stick" if pad else controls.binding(0))
	elif p.distance_to(PORT) <= 1.92:
		prompt.text = "[ %s ]   Slide down together" % button
	elif p.y > 1.:
		prompt.text = "Follow the lights towards the eye"
	elif p.y < -5.:
		prompt.text = "The signal is coming from below"
	else:
		prompt.text = ""

func _descend(delta: float) -> void:
	fall += delta
	var rim := _feet(PORT)
	var buddy_time := smoothstep(.24,1.25,fall)
	var arc := .34*sin(PI*buddy_time)-2.4*pow(maxf(0.,fall-.77),2.)
	var old: Vector3 = shore.buddy.position
	shore.buddy.position = partner_start.lerp(rim,buddy_time)+Vector3.UP*arc
	var run := rim-partner_start
	var yaw := atan2(-run.x,-run.z)
	shore.buddy.rotation.y = lerp_angle(shore.buddy.rotation.y,yaw,1.-exp(-8.*delta))
	shore.buddy.pose(delta,(shore.buddy.position-old)/SCALE,Vector2(yaw,-.4),camera.position,null,Vector3.INF)
	var slide := smoothstep(.69,1.73,fall)
	var depth := 1.47*pow(maxf(0.,fall-1.),2.)
	var xy := launch.lerp(rim+Vector3.UP*.43,slide)
	camera.position = xy+Vector3(.17*sin(depth),-depth,.18*sin(depth*.61))*slide
	var aim := PORT-Vector2(launch.x,launch.z)
	camera.rotation.y = lerp_angle(launch_look.x,atan2(-aim.x,-aim.y),smoothstep(0.,.71,fall))
	camera.rotation.x = lerpf(launch_look.y,-1.48,smoothstep(0.,1.62,fall))
	camera.fov = 76.+12.*smoothstep(1.5,3.4,fall)
	wind.volume_db = -3.-36.*slide
	veil.color.a = smoothstep(3.12,DROP,fall)
	if fall >= DROP:
		_finish()

func _finish() -> void:
	if not done:
		done = true
		prompt.hide()
		legend.hide()
		if fall < DROP:
			veil.material = null
			veil.color = Color.BLACK
		landed.emit()
