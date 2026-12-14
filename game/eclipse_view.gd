extends Node3D

const E = preload("res://eclipse.gd")
const MOMENTS := [
	"HUMAN   /   The same chipped tooth. We’re underneath the clock.",
	"ROBOT   /   I can hear the water through these holes.",
	"IRI   /   I used to count the stars with her. She always counted one more.",
	"ROBOT   /   Look at me.    HUMAN   /   Oh! We’re the same height."
]
const NOTICE := [
	"Watch the flowers beneath the brass canopy. Where does the white thread end?",
	"One flower is still catching light from the side.",
	"At the bend, two threads come from one hole in the wall.",
	"Look through the gaps between the petals. Some stars have curtains."
]
const LINK := [
	"The handle moves with Human. The flowers open in shade and hold still under a foot.",
	"Robot can shade a different flower from inside the low gallery. It needs shade from above as well.",
	"The reflector stops short. Meet its shade with the second cap’s shadow, then leave the handle there.",
	"Both walks now lead to the same roof."
]
var art := preload("res://eclipse_art.gd").new()
var data: E
var role: int
var rendered_players := PackedVector2Array()
var positions := PackedVector2Array()
var hint := 0
var hint_time := 0.
var story := ""
var story_time := 0.
var last := -1
var finished := false
var context := []
var notes: Array[AudioStreamPlayer3D] = []

func build(state: E, player: int) -> void:
	data = state
	role = player
	add_child(art)
	art.build()
	for i in E.BUDS:
		var note := AudioStreamPlayer3D.new()
		note.stream = glass(220.*pow(2.,[0,2,4,7,9,12,14][notes.size()]/12.))
		note.position = art.at(i+.5,E.ROBOT)
		note.max_distance = 18.
		note.unit_size = 5.
		note.volume_db = -13
		add_child(note)
		notes.append(note)
	update(0,data.checkpoint())

func glass(hz: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 16000
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(wav.mix_rate*3)
	for n in wav.mix_rate*3/2:
		var t := float(n)/wav.mix_rate
		var a := t*TAU*hz
		var voice := sin(a)+.38*sin(a*2.008)+.21*sin(a*3.49)*exp(-6.*t)
		pcm.encode_s16(2*n,int(voice*16000.*smoothstep(0,.04,t)*exp(-3.8*t)))
	wav.data = pcm
	return wav

func update(delta: float, players: PackedVector2Array) -> void:
	positions = players.duplicate()
	var before := context
	context = [data.stage,data.towing,data.caps,data.victory,data.well(players[1]),
		data.near_yoke(players[0]),data.overhead(7)]
	for i in E.BUDS:
		var out := data.open(i)
		if last >= 0 and out and not art.petals[i].visible:
			notes[E.BUDS.find(i)].play()
		context.append(out)
	art.update(data,delta,players if rendered_players.is_empty() else rendered_players)
	story_time -= delta
	hint_time -= delta
	if before != context:
		hint_time = 0
	if last != data.stage:
		var resumed := last < 0 and data.stage == 3
		last = data.stage
		hint = 0
		story = "IRI   /   A light in every window." if resumed else MOMENTS[last]
		story_time = 6.
	if data.victory and not finished:
		finished = true
		story = "HUMAN   /   They’re windows.    ROBOT   /   Someone’s left a light on for us."
		story_time = 10.

func request_hint() -> void:
	if data.victory:
		return
	hint = mini(3,hint+1)
	hint_time = 13.

func exact() -> String:
	var h := E.unit(positions[0])
	var r := E.unit(positions[1])
	if data.stage == 3:
		if h < E.ROOF and r < E.ROOF:
			return "Follow the curling petals down to the roof with two hanging lamps."
		return ("Human" if h < E.ROOF else "Robot")+", join your partner on the roof with two lamps."
	if positions[0].length() > E.HUMAN+E.WIDTH:
		return "Human, cross the arrival shelf to the brass rail beside the chipped wheel."
	if positions[1].length() < E.ROBOT-E.WIDTH:
		return "Robot, go back past the chipped wheel. Take the low arch on the outer walk."
	if r >= 6 and not data.caps & 2:
		return "Robot, go back to the second brass shelter and swing the second cap."
	if data.use_now(1,positions):
		return "Robot, swing the little cap across to cut the light ahead."
	if data.use_now(0,positions):
		return "Human, park the reflector here." if data.towing else "Human, take the brass handle."
	if not data.towing and (r < 5 or data.overhead(7)):
		return "Human, find the amber hoop on the inner rail and take the handle."
	if data.well(positions[1]) >= 0:
		return "Robot, come back out from under the low lintel."
	if data.towing:
		var distance := data.goal(0,positions).x-data.mirror*.01
		if distance < -.35:
			return "Human, walk back along the rail until the next white beam ahead of Robot disappears."
		if distance > .35:
			return "Human, walk forward along the rail. Keep the canopy just ahead of Robot."
	if r < 2 or (r < 5 and data.caps & 1):
		return "Robot, follow the open flowers to the next brass shelter."
	if data.goal(1,positions).y > E.ROBOT+E.WIDTH:
		return "Robot, walk under the low shelter towards the two pinholes in the outer wall."
	if r < 8.2:
		return "Robot, climb the outside petals right to the top of the raised one."
	return "Human, step onto the inner petals opposite Robot."

func caption() -> String:
	if hint_time > 0 and not data.victory:
		var text: String = exact() if hint == 3 else (NOTICE[data.stage] if hint == 1 else LINK[data.stage])
		return "HINT   /   "+text
	return story if story_time > 0 else ""

func prompt(players: PackedVector2Array, key: String) -> String:
	if data.stage == 3:
		return ""
	var use := "[ %s ]   " % key
	if role == 0:
		if data.towing:
			return use+"Park reflector"
		if data.near_yoke(players[0]):
			return use+"Take reflector"
	elif data.well(players[1]) >= 0:
		return use+"Swing cap"
	return ""
