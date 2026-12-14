extends Node3D

const Wake = preload("res://wake.gd")
const Lantern = preload("res://passage_lantern.gd")
const INTRO := [
	"IRI    /    If you can hear me, keep her facing the sunrise. We’re on the other side.",
	"HUMAN    /    That was its own shutter.   ROBOT    /    Listen. It’s learning our tune.",
	"ROBOT    /    Two wings left.   HUMAN    /    Its wing lines cross!"
]
const MISS := [
	"The bell sinks into the quiet pool. Its light is still there, under the spray.",
	"The foam ran uphill. The pool swallowed the last of it.",
	"A wing brushed the frame. The prints are still ringing."
]
const OBSERVE := [
	"Which way do the bubbles flow at Dawn?",
	"Where does the last bubble land at Dusk?",
	"Where does your little wing hover when your partner changes rails?",
	"Listen to the water beyond the narrow gate."
]
const LINK := [
	"The bell draws its path. The two pipes either keep the sides or swap them.",
	"It follows a whistle backwards. The high baffle catches the returning wave.",
	"Each rail moves the opposite hinge. Match the reach of your own print to your hinge.",
	"Both voices carry from the last stretch. Either can begin."
]
var visitor: Lantern
var w: Wake
var role: int
var rendered_players := PackedVector2Array()
var art := preload("res://wake_art.gd").new()
var players := PackedVector2Array()
var context := []
var hint := -1
var remaining := 0.
var chime := AudioStreamPlayer.new()
var answer := AudioStreamPlayer.new()

# A struck glass partial for each turn in the wake and a slow, breathy call
# beneath the two familiar instruments. The latter starts once on both clients.
func phrase(low: bool) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 12000
	var count := 54000 if low else 6600
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	for i in count:
		var t := float(i)/count
		var phase := TAU*(371.*t+1.2*sin(5*t)+.12*sin(18*t) if low else 242.*t)
		var sample := sin(phase)+.52*sin(2.*phase+.22)+.27*sin(3.*phase+sin(t*8.))
		var envelope := pow(sin(t*PI),2) if low else minf(t*36.,1.)*exp(-6.*t)
		bytes.encode_s16(2*i,int(sample*envelope*7600))
	sound.data = bytes
	return sound

func build(state: Wake, player: int) -> void:
	w = state
	role = player
	add_child(art)
	art.build(Wake.Horizon.new(),role)
	art.assemble()
	add_child(chime)
	add_child(answer)
	chime.stream = phrase(false)
	chime.volume_db = -9.
	answer.stream = phrase(true)
	answer.volume_db = -3.
	update(0.,w.checkpoint())

func homecoming() -> void:
	# A late arrival reads the same state as a pair who watched the approach.
	if not visitor:
		visitor = Lantern.new()
		add_child(visitor)
		visitor.build(w.keepsake)
	var arrival := smoothstep(1080.,1690.,art.home_ticks)
	var depart := smoothstep(1880.,2200.,art.home_ticks)
	visitor.visible = arrival > 0
	visitor.scale = Vector3.ONE*1.63
	visitor.position = Vector3(17.*(1.-arrival)+6.*depart,
		-6.+10.4*arrival+.49*sin(art.clock*1.38),-61.+20.*arrival-5.*depart)
	visitor.swim(art.clock)

func update(delta: float, positions: PackedVector2Array) -> void:
	players = positions.duplicate()
	art.perform(w,players if rendered_players.is_empty() else rendered_players,delta)
	if w.keepsake and w.stage == Wake.HOME and w.song == 6:
		homecoming()
	remaining -= delta
	var next := [w.stage,w.last,w.misses,w.voices,w.first,w.parked,w.bed,w.hauling,
		w.prints[0],w.prints[1],w.run > 0,w.sheltered(players[0]),w.sheltered(players[1])]
	if next == context:
		return
	remaining = 0.
	if context.is_empty() or w.stage != context[0]:
		hint = -1
		if w.stage < Wake.HOME:
			art.say(INTRO[w.stage])
	elif w.misses != context[2]:
		art.say(MISS[w.stage],5.)
	elif w.stage == Wake.HOME and w.voices == 3 and context[3] != 3:
		if w.home == 0:
			art.say("",0.)
		answer.play()
	elif w.stage == Wake.PROW and w.prints[1-role] != context[9-role]:
		chime.pitch_scale = 1.25 if w.hinge(role) else .84
		chime.play()
	elif w.last >= 0 and w.last != context[1]:
		chime.pitch_scale = [1.5,1.33,1.,1.12,1.25][w.last]
		chime.play()
	context = next

func request_hint() -> void:
	if w.song < 6 and not w.run:
		hint = mini(2,hint+1)
		remaining = 12.

func help() -> String:
	if w.stage == Wake.HOME:
		var who := "Robot" if w.voices == 1 else "Human"
		return who+", walk through the open gate and sing from the broad end."
	if w.stage == Wake.PROW:
		for i in [role,1-role]:
			var mark := w.aim(i)
			if w.prints[i] != mark:
				return "%s, mark the %s socket on the %s %s rail." % [
					["Human","Robot"][i],"near" if mark & 2 else "far",
					"outer" if mark & 1 else "inner",["left","right"][i]]
	elif w.stage == Wake.DAWN:
		if w.first < 0:
			return "Human, take the bell from the fork at Dawn."
		if not w.parked:
			return "Human, cradle the bell at the "+("pool." if w.bed == Wake.CROSSED else "shell.")
		if w.outlet() != Wake.SHELL:
			return "Robot, go under Dawn’s low arch and seat the "+("crossed pipe." if w.last == Wake.POOL else "straight pipe.")
	else:
		if w.first == Wake.POOL:
			if w.parked:
				return "Robot, lift the whistle at the shell to rewind."
			return "Robot, retrace the glow to the pool and erase the whistle there."
		if w.first < 0:
			return "Robot, slip under Dusk’s low arch and start a whistle beside the shell."
		if not w.parked:
			return "Robot, walk round the fork and leave the whistle at the pool."
		if w.hauling:
			return "Human, walk the baffle to the crossed pipes on the high balcony and seat it."
		if w.bed != Wake.CROSSED:
			return "Human, take the baffle from "+("the ramp." if w.bed == Wake.LOOSE else "the straight pipes.")
	if w.sheltered(players[0]) and w.sheltered(players[1]):
		return "Either of you can release the wake here."
	return "Both return to the silver bands on the "+["Dawn shelter.","Dusk shelter.","crossbar."][w.stage]

func caption() -> String:
	if w.song < 6 and remaining > 0:
		if hint == 0:
			return OBSERVE[w.stage]
		if hint == 1:
			return LINK[w.stage]
		return help()
	if w.keepsake and w.stage == Wake.HOME and w.song == 6:
		if w.home >= 1650 and w.home < 1980:
			if w.keepsake == Lantern.Journey.MOON:
				return "HUMAN    /    That paper moon. We cut it for her, and now she’s bringing it home."
			return "HUMAN    /    Four long points, four short. That’s our star she’s carrying!"
		if w.home >= 1980 and w.home < 2200:
			return "ROBOT    /    She looked until she found us."
	return art.caption()

func prompt(positions: PackedVector2Array, key: String) -> String:
	if w.victory:
		return art.prompt(positions,key)
	var verb := w.action(role,positions)
	var use := "[ %s ]   %s" % [key,verb] if not verb.is_empty() else ""
	if w.stage == Wake.PROW and not w.run:
		var joint := w.hinge(role)
		var reach: String = "still" if joint == Wake.EMPTY else ["far","near"][joint]
		var mark := w.prints[role]
		var echo: String = "silent" if mark == Wake.EMPTY else ["far","near"][mark >> 1]
		var fact := "%s hinge   ·   %s      /      My footprint   ·   %s" % [["Left","Right"][role],reach,echo]
		return fact if use.is_empty() else fact+"      /      "+use
	if not use.is_empty():
		return use
	if w.stage < Wake.PROW and role == w.stage and not w.parked and w.first >= 0:
		var node := w.node_at(w.side(w.stage,positions[role]))
		if node >= 0 and absi(node-w.last) > 1:
			return "The trail went quiet at the gap."
	if w.ready() and not w.run and w.sheltered(positions[role]):
		return "In shelter   ·   Room for two"
	return ""
