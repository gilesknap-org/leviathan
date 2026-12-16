extends Node3D

signal finished

const LINES = preload("dialogue.gd").LINES
const GOLD := Color("ffcf8b")
const JADE := Color("87f4e0")
const REVEAL := 139.
var craft := preload("cutter.gd").new()
var shore := preload("res://labs/vista/vista.gd").new()
var camera := Camera3D.new()
var orbit := Environment.new()
var sky := ShaderMaterial.new()
var key := DirectionalLight3D.new()
var score := AudioStreamPlayer.new()
var crew := AudioStreamPlayer.new()
var layer := CanvasLayer.new()
var iris := ColorRect.new()
var nameplate := Label.new()
var caption := Label.new()
var credit := Label.new()
var help := Label.new()
var title := Label.new()
var time := 0.
var latency := AudioServer.get_output_latency()
var paused := false
var fast := false
var ending := false
var walk: Node
var prefs := ConfigFile.new()
var ribs: Array[Node3D] = []

func _ready() -> void:
	# Borrow the Sunward Eye set, including its ocean, light and animated eyelid.
	shore.flyover = true
	add_child(shore)
	# Keep the school below the tracking camera during the turn.
	shore.shoal.position.y = -2.4
	shore.hide()
	craft.grain = shore.finish.get_shader_parameter("grain")
	add_child(craft)
	add_child(camera)
	camera.current = true
	camera.far = 500.
	add_child(key)
	key.rotation_degrees = Vector3(-32,142,0)
	key.light_color = Color("ffd39b")
	key.light_energy = .94
	sky.shader = preload("orbit.gdshader")
	sky.set_shader_parameter("cloud",shore.finish.get_shader_parameter("grain"))
	orbit.sky = Sky.new()
	orbit.sky.radiance_size = Sky.RADIANCE_SIZE_32
	orbit.sky.sky_material = sky
	orbit.background_mode = Environment.BG_SKY
	orbit.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	orbit.ambient_light_color = Color("91b7da")
	orbit.ambient_light_energy = .27
	orbit.ssao_enabled = true
	orbit.ssao_intensity = 1.65
	orbit.ssao_radius = .48
	orbit.tonemap_exposure = .79
	orbit.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	orbit.tonemap_mode = Environment.TONE_MAPPER_ACES
	orbit.glow_enabled = true
	orbit.glow_bloom = .021
	orbit.glow_intensity = .8
	_build_ribs()
	_overlay()
	prefs.load("user://solo-player.cfg")
	if prefs.get_value("settings","fullscreen",false):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	var master: float = prefs.get_value("settings","volume",80)/100.
	AudioServer.set_bus_mute(0,master <= 0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(master,.001)))
	var voice: float = prefs.get_value("settings","voice_volume",.8)
	crew.volume_db = linear_to_db(maxf(voice,.00001))
	score.volume_db = -4.5
	score.stream = preload("first_light.ogg")
	crew.stream = preload("crew.ogg")
	add_child(score)
	add_child(crew)
	score.finished.connect(_finish)
	frame(0.,.016)
	score.play()
	if voice > 0.:
		crew.play()

func _build_ribs() -> void:
	# Sweep two opposing rows of ribs over the sea. Each pair pivots at its root.
	for n in 8:
		for side in [-1.,1.]:
			var rib := Node3D.new()
			shore.add_child(rib)
			ribs.append(rib)
			rib.position = Vector3(side*24.,-6.,31.+n*9.)
			var bone := preload("res://labs/vista/loom.gd").new()
			var path := PackedVector3Array([Vector3.ZERO])
			var widths := PackedFloat32Array([1.75])
			for i in 14:
				var a := (i+1)*.092
				var point := Vector3(-side*19.*(1.-cos(a)),(23.-n*.84)*sin(a),-5.*a)
				var width := 2.5-.148*i
				path.append(point)
				widths.append(width*.59)
				craft.part(rib,craft.orb,point+Vector3(-side*.43*width,-.19*width,0),Vector3.ONE*.28,JADE,2.)
				bone.tendon(path,widths,Color(.08,.018,.029),Color(.95,.54,.18),18,0.,.07)
			bone.mount(rib,shore.finish)

func _label(node: Label, y: int, size: int, color: Color) -> void:
	layer.add_child(node)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.position = Vector2(0,y)
	node.size.x = 1280
	node.add_theme_font_size_override("font_size",size)
	node.add_theme_color_override("font_color",color)
	node.add_theme_color_override("font_outline_color",Color("06111b"))
	node.add_theme_constant_override("outline_size",5)

func _overlay() -> void:
	add_child(layer)
	for y in [0,622]:
		var bar := ColorRect.new()
		layer.add_child(bar)
		bar.color = Color("04090e")
		bar.position.y = y
		bar.size = Vector2(1280,98)
	_label(nameplate,628,15,GOLD)
	_label(caption,652,23,Color.WHITE)
	_label(credit,40,14,Color("a9bcc2"))
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	credit.position.x = 38
	credit.text = "AI-generated dialogue"
	credit.hide()
	_label(help,40,14,Color("c9dbde"))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help.position.x = -38
	_update_help()
	_label(title,305,60,Color("fff2cb"))
	title.text = "L E V I A T H A N"
	layer.add_child(iris)
	iris.size = Vector2(1280,720)

func _input(event: InputEvent) -> void:
	if ending or not event.is_pressed():
		return
	var k: int = event.keycode if event is InputEventKey else -1
	var b: int = event.button_index if event is InputEventJoypadButton else -1
	if k == KEY_RIGHT or b == JOY_BUTTON_DPAD_RIGHT:
		_seek(time+10.)
	elif k == KEY_LEFT or b == JOY_BUTTON_DPAD_LEFT:
		_seek(time-10.)
	elif event.is_echo():
		return
	elif k == KEY_F or b == JOY_BUTTON_RIGHT_SHOULDER:
		get_viewport().set_input_as_handled()
		fast = not fast
		paused = false
		_sync_audio()
	elif k == KEY_L or b == JOY_BUTTON_Y:
		fast = false
		_seek(158.)
	elif k == KEY_ESCAPE or b == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		_finish()
	elif k == KEY_SPACE or b == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		paused = not paused
		fast = false
		_sync_audio()

func _seek(at: float) -> void:
	get_viewport().set_input_as_handled()
	time = clampf(at,0.,score.stream.get_length()-.2)
	_sync_audio()
	frame(time,0.)

func _sync_audio() -> void:
	# Scrub silently. Resume both tracks at the same frame.
	score.stream_paused = paused or fast
	crew.stream_paused = paused or fast
	if not paused and not fast:
		score.seek(time)
		if crew.volume_db > -80.:
			crew.seek(time)
	_update_help()

func _update_help() -> void:
	var speed := "Normal" if fast else "6×"
	help.text = "%s  Space / Start      %s  F / RB      ±10s  Left, Right / D-pad      Landing  L / Y      Skip  Esc / B" % ["Resume" if paused else "Pause",speed]

func _finish() -> void:
	if ending:
		return
	ending = true
	score.stop()
	crew.stop()
	frame(196.,.016)
	walk = preload("disembark.gd").new()
	add_child(walk)
	walk.start(self,prefs)
	walk.landed.connect(finished.emit)

func _process(delta: float) -> void:
	if not paused and not ending:
		if fast:
			time += 6.*delta
			if time >= score.stream.get_length():
				_finish()
			else:
				frame(time,delta)
			return
		# Drive cuts from audio time, even when rendering stalls during a shader compile.
		time = maxf(time,score.get_playback_position()+AudioServer.get_time_since_last_mix()-latency)
		frame(time,delta)

func _shot(eye: Vector3, subject: Vector3, fov: float, bank := 0.) -> void:
	camera.position = eye
	camera.look_at(subject)
	camera.fov = fov
	camera.rotate_object_local(Vector3.BACK,bank)

func frame(t: float, delta: float) -> void:
	var speaker := ""
	var words := ""
	for line in LINES:
		if t >= line[0] and t < line[1]+.68:
			speaker = line[2]
			words = line[3]
			break
	if caption.text != words:
		caption.text = words
		nameplate.visible = not speaker.is_empty()
		nameplate.text = "H U M A N" if speaker == "H" else "R O B O T"
		nameplate.add_theme_color_override("font_color",GOLD if speaker == "H" else JADE)
		credit.visible = nameplate.visible and crew.volume_db > -80.
	title.modulate.a = smoothstep(167.,169.,t)*(1.-smoothstep(172.,174.,t))
	var mist := 1.-smoothstep(0.,2.8,absf(t-REVEAL))
	iris.color = Color("ffe4b6") if mist>0. else Color.BLACK
	iris.color.a = maxf(mist,1.-smoothstep(2.,7.,t)+smoothstep(193.,195.6,t))
	var surface := t >= REVEAL
	shore.visible = surface
	key.visible = not surface
	camera.environment = null if surface else orbit
	for i in craft.turbine.size():
		craft.turbine[i].rotation.z = t*(2*i-1)*2.5
	var exterior := t < 14. or (t>=66. and t<77.) or (t>=124. and t<129.) or t>=135.
	key.light_energy = 1.18 if exterior else .56
	craft.cabin.visible = not exterior
	craft.hull.visible = exterior
	if surface:
		_landfall(t)
		return
	camera.near = .05
	craft.hull.scale = Vector3.ONE
	sky.set_shader_parameter("clock",t)
	sky.set_shader_parameter("descent",smoothstep(100.,139.,t))
	if exterior:
		_flyby(t)
	else:
		craft.animate(t,delta,speaker)
		_bridge(t)

func _flyby(t: float) -> void:
	var u := t/14.
	var range_to_ship := lerpf(31.,7.,u)
	var angle := lerpf(.22,1.13,u)
	var lead := lerpf(.28,-.135,u)
	if t>=66.:
		u = (t-66.)/11.
		range_to_ship = lerpf(8.,21.,u)
		angle = lerpf(-1.54,-.44,u)
		lead = lerpf(-.21,.22,u)
	if t>=124.:
		u = (t-124.)/15.
		range_to_ship = 12.+sin(u*PI)*9.
		angle = lerpf(-.62,.56,u)
		lead = .06*sin(u*PI)
	craft.hull.position = Vector3.ZERO
	craft.hull.rotation = Vector3(-.25*smoothstep(100.,127.,t),angle,.13*sin(t*.4))
	_shot(Vector3(0,range_to_ship*.16,range_to_ship),Vector3(range_to_ship*lead,0,0),43.,-.18+.08*u)

func _bridge(t: float) -> void:
	var drift := .095*sin(t*.3)
	var push := .065*cos(t*.39)
	if t < 21. or (t>=31. and t<39.) or (t>=108. and t<114.):
		_shot(Vector3(.07+drift,1.6,-1.16),Vector3(0,1.51,0),66.)
	elif (t>=45. and t<53.) or (t>=89. and t<97.) or (t>=114. and t<119.):
		_shot(Vector3(drift,1.46,-.14),Vector3(0,1.34,-1.26),36.)
	elif (t>=24. and t<31.) or (t>=57. and t<60.) or (t>=62. and t<66.) or (t>=82. and t<86.) or (t>=102. and t<108.) or (t>=120. and t<124.):
		_shot(Vector3(-.39+drift,1.45,-.81+push),Vector3(.68,1.38,.04),30.)
	elif t>=129. or (t>=96. and t<102.):
		_shot(Vector3(drift,1.78,1.58),Vector3(0,1.49,-1.8),54.,.05*sin(t))
	else:
		_shot(Vector3(.34+drift,1.59,-.87+push),Vector3(-.73,1.55,0),36.)

func _landfall(t: float) -> void:
	var breath := smoothstep(147.,154.,t)-smoothstep(156.,164.,t)
	for i in ribs.size():
		var side := -1 if i%2==0 else 1
		ribs[i].rotation.z = -side*(.13+.26*breath+.018*sin(.7*t+i*.33))
	shore.clock = t
	shore.event = t-160.
	shore.opening = smoothstep(160.,164.,t)
	# Focus on the cutter just before the crew notices, then follow its turn.
	var focus := smoothstep(162.,162.46,t)
	shore.gaze = Vector2(.03+.34*focus-.24*smoothstep(164.,174.,t),-.16+.14*focus)
	camera.near = lerpf(1.5,.05,smoothstep(176.,184.,t))
	shore.pose()
	if t < 158.:
		craft.hull.scale = Vector3.ONE*.78
		var u := (t-139.)/19.
		var z := 112.-u*65.
		craft.hull.position = Vector3(2.*sin(t*.52),7.5+breath,z-14.)
		craft.hull.rotation = Vector3(.04,.11*sin(t*.62),.21*cos(t*.52))
		_shot(Vector3(5.-6.*u,9.-3.*u,z),Vector3(0,9.+breath*3.,z-30.),51.,-.11+.15*u)
	elif t < 176.:
		var u := (t-158.)/18.
		# Ease from the curve's exit speed (42/18) to the descent's 12/20.
		var brake := smoothstep(171.,176.,t)
		u += brake*(1.-u)*(1.-.6/(42./18.))
		# Peel away from the eye into the landing approach. Fly nose-first
		# along the turn, with the strongest bank at the tightest point.
		var start := Vector3(5.,7.,5.)
		var inbound := Vector3(8.,4.,-15.)
		var outbound := Vector3(-1.8,6.,-18.)
		var approach := Vector3(-1.8,6.,-4.)
		craft.hull.position = start.bezier_interpolate(inbound,outbound,approach,u)
		var heading := start.bezier_derivative(inbound,outbound,approach,u)
		craft.hull.basis = Basis.looking_at(heading)
		craft.hull.rotate_object_local(Vector3.BACK,.52*exp(-55.*pow(u-.59,2.)))
		craft.hull.scale = Vector3.ONE*.36
	else:
		var u := (t-176.)/20.
		craft.hull.scale = Vector3.ONE*.36
		# Match the approach speed, then settle before cutting to the airlock.
		var coast := clampf(u/.86,0.,1.)
		var forward := .86*coast*pow(1.-coast,2.) + smoothstep(0.,1.,coast)
		craft.hull.position = Vector3(-1.8,6.-5.5*smoothstep(0.,.86,u),-4.+12.*forward)
		var trim := Vector3(.1*(1.-u),.26*sin(t*.4),.04*sin(t))
		craft.hull.rotation = Vector3.UP*PI + trim*smoothstep(0.,.1,u)*(1.-smoothstep(.68,.87,u))

	if t >= 158.:
		# Track the nose through the turn. Keep closing the distance at
		# touchdown instead of cutting back to a second, wider shot.
		var pass_time := (t-158.)/18.
		var follow := smoothstep(170.,180.,t)
		var descent := maxf(0.,(t-176.)/20.)
		var track := Vector3(4.-6.*pass_time,5.+3.*pass_time,16.-11.*pass_time)
		var offset := Vector3(4.8,3.1-1.8*descent,9.-3.*descent)
		var eye := track.lerp(craft.hull.position+offset,follow)
		var target := Vector3(-3.,5.7,-23.).lerp(craft.hull.position+Vector3.UP*.25,follow)
		_shot(eye,target,lerpf(48.-pass_time*8.,44.,follow))
