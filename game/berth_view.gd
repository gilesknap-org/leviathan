extends Node3D

const Berth = preload("res://berth.gd")
const NAMES := Berth.NAMES
var art := preload("res://berth_art.gd").new()
var data: Berth
var role: int
var hint := 0
var line := ""
var remaining := 0.
var last := []
var heartbeat: AudioStreamPlayer3D
var latch: AudioStreamPlayer3D
var elapsed := 0

# A latch falling into its brass cup, then a slower double beat down the hatch.
func sound(beat: bool) -> AudioStreamPlayer3D:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 16000
	wave.loop_end = 24000 if beat else 9200
	if beat:
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var bytes := PackedByteArray()
	bytes.resize(wave.loop_end*2)
	for i in wave.loop_end:
		var t := float(i)/wave.mix_rate
		var tone := sin(86*t*TAU)+.35*sin(172*t*TAU) if beat else sin(389*t*TAU)+.64*sin(937*t*TAU)
		var env := exp(-13*t)+.59*exp(-absf(t-.32)*19.) if beat else exp(-23*t)+.48*exp(-absf(t-.14)*61.)
		bytes.encode_s16(i*2,int(tone*env*10040))
	wave.data = bytes
	var player := AudioStreamPlayer3D.new()
	player.position = Vector3(7.5,1,-3) if beat else Vector3(0,1.5,-1)
	player.unit_size = 4.
	player.volume_db = -8
	player.stream = wave
	add_child(player)
	return player

func build(state: Berth, player: int) -> void:
	data = state
	role = player
	add_child(art)
	art.build()
	heartbeat = sound(true)
	latch = sound(false)
	update(0,data.checkpoint())

func update(delta: float, players: PackedVector2Array) -> void:
	art.update(data,delta)
	if data.stage == 3 and data.elapsed >= 600 and not heartbeat.playing:
		heartbeat.play()
	if elapsed < 420 and data.elapsed >= 420 and data.elapsed < 520:
		latch.play()
	elapsed = data.elapsed
	remaining -= delta
	var context := [data.evidence,data.stage,data.slots[0],data.slots[1],data.held,data.reflected,data.victory]
	if context != last:
		if not last.is_empty() and (data.evidence != last[0] or data.reflected and not last[5]):
			latch.play()
		remaining = 0
		if last.is_empty() or data.stage != last[1]:
			hint = 0
		last = context

func caption() -> String:
	if remaining > 0:
		return line
	if data.stage == 3:
		if data.elapsed < 250:
			return "IRI   /   That little one… she still sleeps under your fin."
		if data.elapsed < 520:
			return "IRI   /   I found your family.   [ The lock falls shut behind her. ]"
		if data.elapsed < 760:
			return "HUMAN   /   Iri?      ROBOT   /   I’ll leave the landing light on."
		return "A pulse comes up through the maintenance grille."
	if data.reflected:
		return "The studs miss the scratches. The glass has kept a reflection."
	if data.evidence == Berth.WAKE and data.slots[role] == Berth.LIBRARY and not data.raking():
		return ["I can set the hull against the library. It’s dark down there.",
			"I can light the wall here. What could have cut it?"][role]
	if data.raking() and data.held:
		return "The wax is catching the light. The image trembles."
	if data.aligned() and data.held:
		return "The two wakes overlap. The image trembles."
	if data.stage == 1 and data.evidence == Berth.SCAR:
		return ["Two prints. But where would the wake have fallen?",
			"The scrape’s in the wax. There’s another trace under Glass."][role]
	if data.evidence & Berth.SCAR:
		return ["Two hull prints above the quay. Which one made the scrape?",
			"Library wall   /   A short gouge high on the left. A longer one low on the right."][role]
	if data.evidence & Berth.WAKE:
		return ["The glass shows two departures. A fleck of library wax is stuck to the hull.",
			"The glass shows two departures. There’s a scrape under the library."][role]
	return ["CUSTOMS   /   One empty berth. Which way did Iri go?",
		"CUSTOMS   /   There’s a second image under the pier."][role]

func request_hint() -> void:
	if data.victory or data.stage == 3 and data.elapsed < Berth.REPLAY:
		return
	hint = mini(3,hint+1)
	line = "HINT   /   "+instruction()
	remaining = 12.

func instruction() -> String:
	if data.stage == 3:
		return ["Where does that pulse come from?", "The grille beside the Lock end has lifted.",
			"Both walk around the Lock end and down through the maintenance grille."][hint-1]
	if hint == 1:
		return ["Who can see over the wax? What shines under it?",
			"Where does the library lean over the pier?",
			"Which way does the broken V open?",
			"What’s different about the brass studs on the two hulls?"][data.evidence]
	if hint == 2:
		return ["Walk sideways with the skiff and lamp. Lay the moving wake over the broken V and park both.",
			"Bring the skiff and lamp together at the library to cast a grazing light across the scrape.",
			"The lamp shifts the wake opposite the skiff. Find a departure that fits the V. Park both.",
			"Compare the order and height of the studs above with the cuts below. Test that departure at Glass."][data.evidence]
	if data.stage == 2 and not data.held and data.aligned() and data.slots[0] == Berth.KITE:
		return "Meet at Glass in the middle, above and below. Either of you can replay the departure there."
	for who in [role,1-role]:
		var name: String = ["Human","Robot"][who]
		var item: String = ["skiff","lamp beneath the pier"][who]
		var dest := data.goal(who)
		if data.held & (1<<who):
			if data.slots[who] == dest:
				return name+", park the "+item+" here."
			return name+", slide the "+item+" to "+NAMES[dest+2]+" and park it."
		if data.slots[who] != dest:
			return name+", take the "+item+" at "+NAMES[data.slots[who]+2]+". Walk it to "+NAMES[dest+2]+"."
	return "Leave both pieces parked."

func prompt(players: PackedVector2Array, key: String) -> String:
	if data.stage == 3:
		return ""
	var use := "[ %s ]   " % key
	var p := players[role]
	var item: String = ["skiff","lamp"][role]
	if data.held & (1<<role):
		return use+"Park "+item+" at "+NAMES[data.slots[role]+2]+"    ·    Walk sideways to slide"
	if data.plate(p,role) and not data.reflected:
		if not data.plate(players[1-role],1-role):
			return "Meet at Glass above and below to replay"
		return use+"Replay the "+NAMES[data.slots[0]+2]+" departure"
	if data.near(p,role):
		var extra := "    ·    Meet at Glass" if data.stage == 2 and data.aligned() and not data.held and not data.reflected else ""
		return use+"Take the "+item+extra
	if data.aligned() and not data.held and data.stage == 2 and not data.reflected:
		return "Meet at Glass above and below to replay"
	return ""
