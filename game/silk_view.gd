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
	for i in 2:
		tones.append(pluck(i))
	update(0,data.checkpoint())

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
	remaining -= delta
	var state := data.snapshot()
	if previous != state:
		if line.begins_with("HINT"):
			remaining = 0
		if previous.is_empty() or previous[0] != data.stage:
			hint = 0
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
			if data.spread[i] == 8:
				continue
			if data.hands[i] == Silk.HELD:
				return who+", back away from the whistle along your rail to the end ring."
			return who+", take "+GRIP[2][i]+"."
		var step := data.direction(i)
		if step and not data.fits(i,data.turns[i]+step):
			continue
		if data.hands[i] == Silk.CLIPPED and not step:
			continue
		if data.hands[i] != Silk.HELD:
			if data.hands[i] == Silk.CLIPPED:
				return who+", unclip the line at the back of the inner ring."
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
		text = ["Which way does each strand climb its post?",
			"Where are the two buckles? Which side did your partner start on?",
			"Watch the whistle as you draw one side out. Does it stay level?",
			"What opened behind the cradle?"][data.stage]
	elif hint == 2:
		text = ["Take the rings. Walk around the mast and inside the drum until both ends are loose, then clip them.",
			"Set off in opposite directions. Human makes a full loop outside. Robot threads half a turn underneath. Clip both.",
			"Take both side handles. The shorter pull sets the height. Walk apart to let her down.",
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
		return "Drawn %d/8   ·   %sPark the strap" % [data.spread[role],use]
	if data.snag[role]:
		var undo := "right" if data.snag[role] > 0 else "left"
		return "Snag   ·   Facing in, step "+undo+" to undo   ·   "+use+"Reset this end"
	if data.can_clip(role,p):
		return use+("Clip loose end" if data.stage == 0 else ["Buckle loop","Thread the eye"][role])
	var winding := "Clockwise" if data.turns[role] > 0 else "Anticlockwise"
	if data.turns[role] == 0:
		winding = "Loose"
	return "%s %d/8 wrap   ·   Slack %d   ·   %sReset this end" % [winding,absi(data.turns[role]),data.slack(),use]
