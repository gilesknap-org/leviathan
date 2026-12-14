extends Node3D

const Silk = preload("res://silk.gd")
const WHO := ["Human","Robot"]
const GRIP := [["the amber ring at the tall mast","the twin bands inside the low drum"],
	["the outer ring below the whistle","the inner ring under the cradle"],
	["the amber handle on the left rail","the jade handle on the right rail"]]
const MEMORY := [
	"IRI   /   My sister wore that strap right through, carrying my whistle to school.",
	"IRI   /   I’d sew it up on the school steps. She’d sit so still, holding the ends together.",
	"IRI   /   I asked why she took the long way. She said, ‘You only sing when we’re walking.’"
]
var data: Silk
var rendered_players := PackedVector2Array()
var role: int
var art := preload("res://silk_art.gd").new()
var previous := PackedInt32Array()
var hint := 0
var line := ""
var remaining := 0.
var voices: Array[String] = []
var tones: Array[AudioStreamPlayer3D] = []
var memory := 0
var pattern := Control.new()
const DYE := [Color("ffbb66"),Color("69ffea")]
const THREAD := Color("fff0c1")

# Short, breathy plucks tighten in pitch with the line. Sound is local to
# each winding, so the other player's footsteps remain easy to pick out.
func pluck(index: int) -> AudioStreamPlayer3D:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 16000
	var bytes := PackedByteArray()
	bytes.resize(12800)
	var pitch := 220. if index == 0 else 329.63
	for i in 6400:
		var t := i/16000.
		var phase := TAU*pitch*t
		var value := sin(phase)+.27*sin(phase*2.01)+.17*sin(phase*3.04)
		bytes.encode_s16(i*2,int(value*exp(-13.*t)*minf(1.,t*320.)*14000))
	wav.data = bytes
	var player := AudioStreamPlayer3D.new()
	player.stream = wav
	player.volume_db = -13
	player.unit_size = 4
	player.max_distance = 18
	add_child(player)
	return player

func build(state: Silk, player: int) -> void:
	data = state
	role = player
	add_child(art)
	art.build()
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(pattern)
	pattern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pattern.size = Vector2(212,248)
	pattern.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	pattern.position = get_viewport().get_visible_rect().size*Vector2(1,.5)-Vector2(232,124)
	pattern.draw.connect(_pattern)
	for i in 2:
		tones.append(pluck(i))
	update(0,data.checkpoint())

func hud_obstacle() -> Rect2:
	return pattern.get_global_rect() if pattern.visible else Rect2()

func _pattern() -> void:
	if data.stage >= 2:
		return
	var down := data.stage
	var steer := 1-down
	var origin := Vector2(26,45)
	var size := Vector2(20,20 if down == 0 else 40)
	pattern.draw_rect(Rect2(Vector2.ZERO,pattern.size),Color("0c2029e8"))
	pattern.draw_rect(Rect2(0,0,212,2),DYE[role])
	for i in 2:
		var job := "Lower" if down == i else "Steer"
		var y := 232 if down == i else 23
		pattern.draw_string(ThemeDB.fallback_font,Vector2(0,y),WHO[i]+"   /   "+job,HORIZONTAL_ALIGNMENT_CENTER,212,15,DYE[i])
	for i in 9:
		var p := origin+Vector2(i*size.x,0)
		pattern.draw_line(p,p+Vector2.DOWN*160,Color("547277"),1)
		pattern.draw_circle(p-Vector2.DOWN*7,2,DYE[steer])
	for j in (9 if down == 0 else 5):
		pattern.draw_circle(origin+Vector2(-11,j*size.y),2,DYE[down])
	for bar: Vector3i in Silk.BARS[down]:
		var start := origin+Vector2.DOWN*(bar.x-.5)*size.y
		for x in 9:
			var p := start+Vector2(x*size.x,0)
			if x < bar.y or x > bar.z:
				pattern.draw_rect(Rect2(p-Vector2(9,2),Vector2(18,4)),Color("dc9b69"))
			elif x == bar.y or x == bar.z:
				pattern.draw_circle(p,2,THREAD)
	pattern.draw_arc(origin+Vector2.ONE*160,8,0,TAU,24,THREAD,2,true)
	var point := origin+art.cursor*size
	pattern.draw_circle(point,8,Color("071720"))
	for i in 2:
		var side := Vector2(Silk.SIDE[i]*9,-5)
		pattern.draw_colored_polygon([point,point+side,point+side*Vector2(.69,-1)],DYE[i])
	pattern.draw_circle(point,3,THREAD)

func story() -> void:
	match data.stage:
		0:
			voices.append("HUMAN   /   Iri’s whistle. All that weight on a few strands of kite silk.")
		1:
			voices.append(["HUMAN   /   The broken strap has a buckle at the front. A loop might take her weight.",
				"ROBOT   /   There’s an eye under the cradle. Someone’s sewn two tiny stitches behind it."][role])
		2:
			voices.append(MEMORY[0])
			voices.append(MEMORY[1])
		3:
			if previous.is_empty():
				voices.append(MEMORY[0])
				voices.append(MEMORY[1])
			voices.append(MEMORY[2])

func update(delta: float, players: PackedVector2Array) -> void:
	art.update(data,players if rendered_players.is_empty() else rendered_players,delta)
	pattern.visible = data.stage < 2
	if pattern.visible:
		pattern.queue_redraw()
	remaining -= delta
	var state := data.snapshot()
	if previous != state:
		if line.begins_with("HINT") and hint == 3:
			remaining = 0
		if previous.is_empty() or previous[0] != data.stage:
			hint = 0
			if line.begins_with("HINT"):
				remaining = 0
			story()
		elif not data.victory:
			for i in 2:
				if state[2+i] != previous[2+i] or state[6+i] != previous[6+i] or data.snag[i] and not previous[8+i]:
					tones[i].position = art.ends[i].position
					tones[i].pitch_scale = .58 if data.snag[i] else pow(2.,(absi(data.turns[i])+data.spread[i])/12.)
					tones[i].play()
		previous = state
	if remaining <= 0 and not voices.is_empty():
		line = voices.pop_front()
		remaining = 6.5

func caption() -> String:
	return line if remaining > 0 else ""

func attempted(p: Vector2) -> void:
	if data.stage == 3 and not data.victory and p.distance_to(Silk.HARP) < 5.3:
		line = MEMORY[memory]
		remaining = 7.
		memory = (memory+1)%MEMORY.size()
		voices.clear()

func instruction() -> String:
	if data.stage == 3:
		return "Meet on the brass circle beyond the whistle, between the two open fans."
	for i: int in [role,1-role]:
		var who: String = WHO[i]
		if data.stage == 2:
			if data.spread[i] == 8 or data.spread[i]-data.spread[1-i] >= Silk.TILT:
				continue
			if data.hands[i] == Silk.HELD:
				return who+", back away from the whistle along your rail to the end ring."
			return who+", take "+GRIP[2][i]+"."
		var step := data.direction(i)
		if step and not data.fits(i,data.turns[i]+step):
			continue
		if not step and (data.hands[i] == Silk.CLIPPED or not data.at_clip(i)):
			continue
		if data.hands[i] != Silk.HELD:
			if data.hands[i] == Silk.CLIPPED:
				if data.stage == 1 and data.turns[0]*data.turns[1] > 0:
					return who+", unclip your end and wind back past the start."
				return who+", unclip your end and steer back."
			return who+", take "+GRIP[data.stage][i]+"."
		if not step:
			return who+", centre on the glowing floor ring and clip your end."
		return who+", face the spindle and walk "+("left" if step > 0 else "right")+" around it, keeping it in view."
	return "Both rails are out. Meet behind the whistle."

func request_hint() -> void:
	if data.victory:
		return
	if remaining > 0 and not line.begins_with("HINT"):
		voices.push_front(line)
	hint = mini(3,hint+1)
	var text := ""
	if hint == 1:
		text = ["Follow the moth between the posts. Which strand moves it sideways?",
			"The reels have traded jobs. Look at the two stitches under the cradle.",
			"Watch the whistle as you draw one side out. Does it stay level?",
			"What opened behind the cradle?"][data.stage]
	elif hint == 2:
		text = ["Walk the rings. Robot steers through gaps as Human lowers the moth to the far hoop. Clip both ends.",
			"Wind opposite ways. Human steers, Robot lowers. You can walk back. Clip at the bottom right.",
			"Take the handles. Walk apart, keeping the two pulls within three marks of each other.",
			"Follow the spread feathers to the far rim. Cross together."][data.stage]
	else:
		text = instruction()
	line = "HINT   /   "+text
	remaining = 12.

func prompt(players: PackedVector2Array, key: String) -> String:
	if data.victory:
		return ""
	var p := players[role]
	var use := "[ %s ]   " % key
	if data.stage == 3:
		return use+"Listen to Iri" if p.distance_to(Silk.HARP) < 5.3 else ""
	if data.hands[role] != Silk.HELD:
		if data.hands[role] == Silk.CLIPPED and data.hands[1-role] == Silk.CLIPPED:
			return "Parallel strands slip   ·   "+(use+"Unclip" if data.can_take(role,p) else "Both ends clipped")
		if not data.can_take(role,p):
			return ""
		if data.hands[role] == Silk.CLIPPED:
			return use+"Unclip"
		return use+("Take the hauling strap" if data.stage == 2 else ["Take the big loop","Take the free end"][role])
	if data.stage == 2:
		var balance := "Tilting   ·   Match the shorter side" if data.snag[role] else "Draw together"
		return "%s   ·   %d / %d   ·   %sPark" % [balance,data.spread[0],data.spread[1],use]
	if data.can_clip(role,p):
		return use+("Clip loose end" if data.stage == 0 else ["Buckle loop","Thread the eye"][role])
	if data.snag[role]:
		var reason := "End stop   ·   Retrace a step"
		if data.stage == role and absi(data.turns[role]+data.snag[role]) <= (4 if role else 8):
			reason = "Snag   ·   Steer into a gap or step back"
		return reason+"   ·   "+use+"Park"
	var winding := "Clockwise" if data.turns[role] > 0 else "Anticlockwise"
	if data.turns[role] == 0:
		winding = "Loose"
	var job := "Lower" if data.stage == role else "Steer"
	if data.stage == 1 and data.turns[0]*data.turns[1] > 0:
		job = "Parallel strands slip"
	return "%s   ·   %s %d/8   ·   %sPark" % [job,winding,absi(data.turns[role]),use]
