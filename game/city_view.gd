extends Node3D

const City = preload("res://city.gd")
const High = preload("res://highstreet.gd")
const Low = preload("res://lowstreet.gd")
var data: City
var role: int
var art := preload("res://city_art.gd").new()
var chart := preload("res://city_chart.gd").new()
var positions := PackedVector2Array()
var last := []
var hint := 0
var line := ""
var story := ""
var remaining := 0.
var story_time := 0.
var voices := []
var pages := []
var queue: Array[String] = []
var records := 0
var drive := AudioStreamPlayer3D.new()

func build(state: City, player: int) -> void:
	data = state
	role = player
	records = data.records
	add_child(art)
	art.build(state)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(chart)
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.size = Vector2(chart.WIDTH,chart.HEIGHT)
	chart.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	chart.position = Vector2(get_viewport().get_visible_rect().size.x-chart.WIDTH-18,
		(get_viewport().get_visible_rect().size.y-chart.HEIGHT)/2)
	add_child(drive)
	drive.stream = motion_sound()
	drive.unit_size = 6
	drive.max_distance = 36
	drive.volume_db = -12
	update(0,data.checkpoint())

# The same slow wheel. A wash of spray above, knocks on setts below.
func motion_sound() -> AudioStreamWAV:
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = 16000
	audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
	audio.loop_end = 8000
	var samples := PackedByteArray()
	samples.resize(audio.loop_end*2)
	var random := RandomNumberGenerator.new()
	random.seed = 1513
	var wash := 0.
	for i in audio.loop_end:
		var t := i/16000.
		wash = .87*wash+.13*random.randf_range(-1,1)
		var wave := sin(TAU*78*t)+.28*sin(TAU*352*t)
		var sound := wash*(1.-.5*cos(t*TAU*2)) if data is High else wave*exp(-34*fmod(t,.125))*.5
		samples.encode_s16(i*2,int(sound*20000))
	audio.data = samples
	return audio

func hud_obstacle() -> Rect2:
	return chart.get_global_rect() if chart.visible else Rect2()

func update(delta: float, players: PackedVector2Array) -> void:
	positions = players.duplicate()
	art.update(data,delta)
	chart.refresh(data,role,players,art.boat)
	drive.position = art.boat.position
	var moving: bool = data.clock>0 or (data is Low and data.launch>0)
	if moving!=drive.playing:
		if moving:
			drive.play()
		else:
			drive.stop()
	remaining -= delta
	var context := [data.stage,data.victory,data.pose,data.helm,signi(data.stroke)]
	if data is High:
		context.append(data.angle)
		context.append(signi(data.swinging))
		context.append(players[0].y>13.5)
	else:
		context.append(signi(data.launch))
		context.append(signi(data.brake))
		context.append(data.handle(players[1],1)==City.REST)
	if context!=last:
		if last.is_empty() or last[0]!=data.stage:
			hint = 0
			queue.append(voices[data.stage])
		if line.begins_with("HINT"):
			remaining = 0.
		if data.victory:
			queue.clear()
			remaining = 0.
			story = voices[4]
			story_time = 12.
		last = context
	for i in pages.size():
		if data.records & ~records & (1<<i):
			queue.append(pages[i])
	records = data.records
	if remaining<=0:
		story_time -= delta
		if story_time<=0 and not queue.is_empty():
			story = queue.pop_front()
			story_time = 7.5

func caption() -> String:
	return line if remaining>0 else (story if story_time>0 else "")

func help(_tier: int) -> String:
	return ""

func request_hint() -> void:
	if data.victory or (data is Low and data.launch):
		return
	hint = mini(3,hint+1)
	line = "HINT   /   "+help(hint)
	remaining = 12.

func attempted(p: Vector2) -> void:
	if data.victory or data.clock:
		return
	var page := data.recording(p)
	if page>=0 and data.records & (1<<page) and (data is High or data.handle(p,role)==City.REST):
		line = pages[page]
		remaining = 8.
