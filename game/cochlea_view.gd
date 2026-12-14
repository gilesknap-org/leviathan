extends Node3D

const Ear = preload("res://cochlea.gd")
const VOICES := [
	"HUMAN   /   The whistle stopped at the ridge. Something down here is still singing.",
	"ROBOT   /   Nothing in that fold. Even the scratch on my casing came back at me.",
	"HUMAN   /   There’s a length of red kite silk caught in those reels.",
	"IRI   /   I slowed the tape right down. Listen in the gaps."
]
const READINGS := ["Still","One clear chirp","Two soft clicks","Three heavy knocks"]
const RIPPLES := ["Still","One pulse","Two pulses","Three heavy knocks"]
const WALLS := ["ivory","rose","green"]
const PERIOD := 2.4
var data: Ear
var role: int
var rendered_players := PackedVector2Array()
var positions := PackedVector2Array()
var art := preload("res://cochlea_art.gd").new()
var last := PackedInt32Array()
var hint := 0
var remaining := 0.
var line := ""
var emitters: Array[AudioStreamPlayer3D] = []
var felt_sample := AudioStreamPlayer.new()
var elapsed := 0.
var hint_context := ""

# Three bearings share a clock. The fourth voice is the return from the
# gallery, delayed by a round trip across the pool. No pitch test is needed.
func sound(count: int, delay := 0.) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 16000
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = int(wav.mix_rate*PERIOD)
	var bytes := PackedByteArray()
	bytes.resize(wav.loop_end*2)
	for i in wav.loop_end:
		var t := float(i)/wav.mix_rate-delay
		var sample := 0.
		if t < 0:
			continue
		if count==0:
			# An adult glide, then the much smaller answering inflection.
			var child := t>1.25
			var u := t-1.25 if child else t
			var a := TAU*(u*(356. if child else 98.)+4.*sin(3.2*u)+.13*sin(32*u))
			var env := smoothstep(0,.15,u)*(1.-smoothstep(.43,1.,u))
			sample = env*(sin(a)+.32*sin(2*a)+.14*sin(3*a))
		else:
			for beat in count:
				var u := t-beat*.27
				if u<0 or u>1.:
					continue
				var attack := smoothstep(0,.009,u)*(1.-smoothstep(.72,1.,u))
				var a := TAU*u
				if count==3:
					var phase := a*(104.+25.*exp(-24*u))
					sample += attack*(sin(phase)+.43*sin(2*phase)+.23*sin(3*phase))*exp(-6.*u)
				elif count==2 or role==1:
					sample += attack*(sin(659*a)*exp(-13*u)+.49*sin(1841*a)*exp(-47*u))
				else:
					sample += attack*sin(718*a+7.*sin(20*u))*exp(-7*u)
		bytes.encode_s16(i*2,int(14500*sample))
	wav.data = bytes
	return wav

func source(wav: AudioStreamWAV, p: Vector3, radius: float) -> void:
	var player := AudioStreamPlayer3D.new()
	player.position = p
	player.stream = wav
	player.unit_size = radius
	player.max_db = -7
	player.volume_db = -65
	player.panning_strength = 1.35
	add_child(player)
	emitters.append(player)
	player.play()

func build(state: Ear, player: int) -> void:
	data = state
	role = player
	add_child(art)
	art.build()
	for cell: Vector2i in [Ear.ECHO,Ear.BIRD,Ear.TAPE]:
		var p := Ear.stop(role,cell[role])
		source(sound(Ear.PULSES[cell.x]),art.at(p,.75)-(Vector3.RIGHT if role else Vector3.BACK)*2.4,4.)
	source(sound(3,.14),art.at(Ear.stop(Ear.FELT,Ear.ECHO.x),2.),12.)
	source(sound(0),art.at(Ear.FOLD,.85),11.)
	add_child(felt_sample)
	felt_sample.volume_db = -9
	update(0,data.checkpoint())

func mix_sound(delta: float) -> void:
	var clear := data.felt==Ear.ECHO.x
	var gains := [-10.,-65.,-65.,-15.,-65.]
	if data.stage==1:
		if data.count_at(role,Ear.BIRD[role]):
			gains[1] = -13. if clear else -23.
		if data.count_at(role,Ear.TAPE[role]):
			gains[2] = -9. if clear else -21.
		if clear:
			gains[0] = -65.
			gains[3] = -65.
	if data.stage>=2:
		gains = [-65.,-65.,-15. if data.stage==2 else -65.,-65.,-65. if data.stage==2 else -10.]
		emitters[2].position = art.at(Ear.FOLD,.76)
	for i in emitters.size():
		var player := emitters[i]
		player.volume_db = move_toward(player.volume_db,gains[i],delta*136.) if delta else gains[i]

func update(delta: float, players: PackedVector2Array) -> void:
	positions = players.duplicate()
	var human := players[0] if rendered_players.is_empty() else rendered_players[0]
	art.update(data,players,role,delta,human.x)
	mix_sound(delta)
	remaining -= delta
	elapsed += delta
	var state := data.snapshot()
	if line.begins_with("HINT") and hint==3 and instruction()!=hint_context:
		remaining = 0.
	if last != state:
		remaining = 0.
		if role==1 and (last.is_empty() or last[4]!=data.felt or last[0]!=data.stage):
			felt_sample.stop()
			if data.caught():
				# A single close-up of what the cloth caught, even on rejoin.
				var clip := emitters[data.felt].stream.duplicate() as AudioStreamWAV
				clip.loop_mode = AudioStreamWAV.LOOP_DISABLED
				felt_sample.stream = clip
				felt_sample.play()
		if data.victory:
			line = "ROBOT   /   A second voice, so small. I can still feel it singing in my feet."
			remaining = 10.
		elif last.is_empty() or data.stage != last[0]:
			line = VOICES[data.stage]
			remaining = 6.
			elapsed = 0.
			hint = 0
		elif data.felt != last[4]:
			line = "Felt rolled up. All three bells are free." if data.felt < 0 else "The "+WALLS[data.felt]+" bell falls silent."
			if data.caught():
				if role==1:
					line = "Caught in the felt   /   "+RIPPLES[data.caught()]
				elif data.pins[0]!=Ear.NONE:
					line += "   /   Parked horn   ·   "+READINGS[data.count_at(0,data.pins[0])]
			remaining = 4.
		elif not data.pins.has(Ear.NONE):
			if data.stage==1 and data.crossing()==Ear.TAPE and data.felt!=Ear.TAPE.x:
				line = "Two clicks. A heavy knock slams the fold shut."
			elif data.crossing()==Ear.BIRD and data.stage==1 and data.felt!=Ear.BIRD.x:
				line = "A fledgling answers from the fold. Just one note."
			elif data.crossing()==Ear.ECHO and data.felt!=Ear.ECHO.x:
				line = "Only the hollow return again."
			else:
				line = "The fold stirs, then settles. The two sounds drift apart."
			remaining = 4.
		last = state
	if data.stage==3 and not data.victory and elapsed>=6 and elapsed-delta<6:
		line = "ROBOT   /   There’s a little voice tucked under hers. It’s trying to sing along."
		remaining = 9.

func prompt(players: PackedVector2Array, key: String) -> String:
	if data.stage>=2:
		return ""
	var p := players[role]
	var use := "   [ %s ]   " % key
	if role==1 and data.stage==1:
		var panel := Ear.socket(p,Ear.FELT)
		if panel>=0:
			var nameplate: String = WALLS[panel].capitalize()+" bell"
			if data.felt==panel:
				return nameplate+"   ·   "+RIPPLES[data.caught()]+" in the felt"+use+"Lift felt"
			return nameplate+use+"Test with felt"
	var index := Ear.socket(p,role)
	if index<0:
		return ""
	var action := "Park horn" if role==0 else "Leave a ripple"
	if data.pins[role]==index:
		action = "Free horn" if role==0 else "Lift ripple"
	var reading := data.count_at(role,index)
	if role==1 and data.stage==1 and reading==0 and data.felt!=Ear.ECHO.x:
		return "Drowned out by knocks"+use+action
	return (RIPPLES if role else READINGS)[reading]+use+action

func caption() -> String:
	if remaining>0:
		return line
	if data.stage==1:
		if role==0 and Ear.socket(positions[0],Ear.HORN)!=Ear.NONE:
			return "HUMAN   /   The guide on my horn has two nicks per turn of the spool."
		if role==1 and Ear.on_rail(positions[1],Ear.FELT):
			return "ROBOT   /   I can feel the beat through the cloth. What’s on your horn?"
	return ""

func instruction() -> String:
	if data.stage==3:
		return "Take the violet path together, through the turning brass wheel."
	if data.stage==2:
		var near := positions[role].distance_to(Ear.FOLD)<2
		return ("Wait by the reels for your companion." if near else "Follow the ivory walkway to the two reels and meet there.")
	if data.stage==1 and role==0 and data.pins[0]!=Ear.TAPE.x:
		return "Human, park the horn at the green bell end of the rail, by the low tunnel."
	if data.stage==1 and data.felt!=Ear.ECHO.x:
		if Ear.on_rail(positions[1],Ear.FELT):
			return "Robot, draw the felt over the ivory bell with one tall pipe."
		return "Robot, follow the low passage round the far bend to the three bells."
	var target := Ear.ECHO if data.stage==0 else Ear.TAPE
	var who := role if data.pins[role]!=target[role] else 1-role
	if who==0:
		return "Human, park the horn opposite the "+WALLS[target.x]+" bell."
	if Ear.on_rail(positions[1],Ear.HORN):
		return "Robot, enter the low white tunnel by the green bell end of the rail."
	if Ear.on_rail(positions[1],Ear.FELT):
		return "Robot, return through the low tunnel to its first window. Leave a ripple there."
	return "Robot, leave a ripple at the "+("middle window." if target.y==1 else "window nearest the bells.")

func request_hint() -> void:
	if data.victory:
		return
	hint = mini(3,hint+1)
	var text := ""
	if hint==3:
		text = instruction()
		hint_context = text
	elif hint==1:
		text = ["How many pearls stir beside each window?",
			"Look at the turning guide on your horn." if role==0 else "What presses into the felt as it falls?",
			"Where do the new paths meet?",
			"Where have the stars gathered?"][data.stage]
		if role==1 and data.stage==1 and data.felt==Ear.ECHO.x:
			text = "How do the quiet ripples at the canal windows differ?"
	else:
		text = ["Cross the strongest vibration on the high rail with the strongest ripple under the low roof.",
			"Count the cuts on your guide. Tell Robot and park where the horn hears that many clicks." if role==0 else
			"Catch the heavy return in the felt. Match a canal ripple to the count from Human’s horn.",
			"The reels need both listeners close to them.",
			"The star path leads both of you out."][data.stage]
	line = "HINT   /   "+text
	remaining = 12.
