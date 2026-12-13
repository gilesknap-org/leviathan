extends Node3D

const Clock = preload("res://clock.gd")
const LOGS := [
	"IRI   /   Two clocks, one on either side of her spine. Neither keeps the time.",
	"IRI   /   Each tooth is worn smooth where a hand would rest. Who stood here before us?",
	"IRI   /   Seven nights. Always the same intervals. I plotted them against the migration charts.",
	"IRI   /   Every place they used to meet is under water now.",
	"IRI   /   She kept the exact pitch of her mother’s voice. Even after all these years.",
	"IRI   /   I’m going down to the floodline. Sound travels farther there."
]
const VOICES := [
	"IRI   /   When I pulled the chain, the other clock moved. I couldn’t go any further alone.",
	"ROBOT   /   Something’s rolled up under those two tracks.",
	"HUMAN   /   I can see right through the stars.    ROBOT   /   There’s another song underneath.",
	"IRI   /   Those pauses between notes… they’re distances. There’s an answer below the floodline."
]
const NAMES := ["Human","Robot"]
const LANDMARKS := ["the crown","the sunrise","the stairs","the crescent","the round bearing"]
var data: Clock
var role: int
var art := preload("res://clock_art.gd").new()
var positions := PackedVector2Array()
var last := []
var pages := 0
var stories: Array[String] = []
var hint := 0
var line := ""
var remaining := 0.
var drive_sound: Array[AudioStreamPlayer3D] = []
var previous_turn := [0,0]
var ear_tick: AudioStreamPlayer3D

# A damped escapement. Space the two clicks closer together in the hollow ear.
func tick_sound(p: Vector2, period: float, reach: float) -> AudioStreamPlayer3D:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 16000
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = int(period*sound.mix_rate)
	var bytes := PackedByteArray()
	bytes.resize(sound.loop_end*2)
	for i in sound.loop_end:
		var t := float(i)/sound.mix_rate
		var pulse := sin(TAU*173*t)+.48*sin(TAU*579*t)+.32*sin(TAU*1551*t)
		var echo := sin(TAU*331*t)*exp(-absf(t-.076)*94.)
		bytes.encode_s16(i*2,int((pulse*exp(-43*t)+echo)*10900))
	sound.data = bytes
	var player := AudioStreamPlayer3D.new()
	player.stream = sound
	player.position = art.at(p,.73)
	player.max_distance = reach
	player.unit_size = reach*.3
	player.volume_db = -14
	add_child(player)
	return player

func build(state: Clock, player: int) -> void:
	data = state
	role = player
	pages = data.records
	add_child(art)
	art.build()
	for w in 2:
		drive_sound.append(tick_sound(Clock.center(w),.14,36))
	ear_tick = tick_sound(Clock.groove(1,8),.72,18)
	ear_tick.play()
	update(0,data.checkpoint())

func update(delta: float, players: PackedVector2Array) -> void:
	positions = players.duplicate()
	art.update(data,players,delta)
	remaining -= delta
	var context := [data.stage,data.catches,data.crossed,data.arrived,data.victory]
	for i in 2:
		if data.turning[i] and not previous_turn[i]:
			drive_sound[i].play()
		elif not data.turning[i] and previous_turn[i]:
			drive_sound[i].stop()
		previous_turn[i] = data.turning[i]
		var w := data.wheel(i)
		context.append(Clock.fixed(players[i],w))
		context.append(data.pose[i])
		context.append(signi(data.turning[i]))
		context.append(absf(players[i].x)<Clock.THRESHOLD)
	if data.catches & 2:
		ear_tick.stop()
	if last != context:
		if line.begins_with("HINT"):
			remaining = 0
		if last.is_empty() or data.stage != last[0]:
			stories.append(VOICES[data.stage])
			hint = 0
		if data.victory:
			stories.clear()
			line = "The two streams meet. Somewhere below, a third voice answers."
			remaining = 9
		last = context
	for i in LOGS.size():
		if (data.records & ~pages) & (1<<i):
			stories.append(LOGS[i])
	pages = data.records
	if remaining <= 0 and not stories.is_empty():
		line = stories.pop_front()
		remaining = 8

func attempted(p: Vector2) -> void:
	var index := data.recording(p)
	if index >= 0:
		if data.records & (1<<index):
			line = LOGS[index]
			remaining = 8
		return
	if data.chain(p,role) and data.blocked(data.drive(role),positions):
		line = "The chain pulls tight. Let the teeth settle and clear both ends of the bridge."
		remaining = 3

func instruction() -> String:
	var step := data.suggest(positions)
	if step.is_empty():
		return "Wait for the teeth to settle, then check the paths again."
	var who: String = NAMES[step.role]
	if step.has("pull"):
		if data.stage == 2 and data.pose[0] == 0 and data.pose[1] == 2 and \
				Clock.fixed(positions[0],1)==Clock.HUB and Clock.fixed(positions[1],0)==Clock.HUB:
			return "Human pull back once, then Robot back once. Stay on the bearings."
		return who+(", pull forward once." if step.pull > 0 else ", pull back once.")
	if step.has("catch"):
		return who+(", walk the curved track under the lens." if step.role==0 else ", follow the groove into the little casing.")
	if step.has("cross"):
		return who+(", cross the single-marked track." if step.role==0 else ", cross the double-marked track.")
	if step.has("exit"):
		return who+", pass through the crown and follow the lights down to the water."
	return who+", walk to "+LANDMARKS[step.node]+"."

func request_hint() -> void:
	if data.victory:
		return
	hint = mini(3,hint+1)
	var text := ""
	if hint == 3:
		text = instruction()
	elif hint == 1:
		text = ["What moves when you pull a hanging chain?",
			"Which tracks have your markings?",
			"Where does the light enter?",
			"Can you hear the answer below the crowns?"][data.stage]
	else:
		text = ["Each chain turns the other bridge. Reach the high lens and the hollow ear on the outside.",
			"Turn a path to the gap from each bearing. Follow your own strand all the way across.",
			"The bearings stay still. Board them before joining the outer lights to the crowns. Human turns both, Robot trims one.",
			"The light is locked. Both of you can walk through the crowns to the shared slope."][data.stage]
	line = "HINT   /   "+text
	remaining = 12

func caption() -> String:
	return line if remaining > 0 else ""

func prompt(players: PackedVector2Array, key: String) -> String:
	if data.victory:
		return ""
	var p := players[role]
	var use := "[ %s ]   " % key
	if data.recording(p) >= 0:
		return use+"Listen to Iri"
	var direction := data.chain(p,role)
	if not direction:
		return ""
	if data.blocked(data.drive(role),players):
		return "Chain taut"
	return use+("Pull forward" if direction > 0 else "Pull back")
