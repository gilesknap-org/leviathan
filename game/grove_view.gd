extends "res://grove_art.gd"

const JOURNAL := [
	"IRI   /   Day 6. Pitched my tent by the red tree. Woke up three kilometres offshore.",
	"IRI   /   I let the little one go today. By dusk she was back with six others. They brought me fruit.",
	"IRI   /   Someone cut into the bone long before we came. The wound has grown around the teeth."
]
const INTRO := [
	"DISTRESS BAND   /   Iri, can you hear me?   …   The call is coming from inside that egg.",
	"FIELD TAG   /   Iri   ·   Keeper, field biology   ·   If you find my sunling, lead her home by light.",
	"IRI   /   They grow a new heart every spring. This year something underneath kept the old one beating.",
	"RECEIVER   /   A second signal. Below the canopy, moving against the pulse."
]
var role := 0
var time := 0.
var stage := -1
var previous := PackedInt32Array()
var hint := -1
var until := 0.
var line := ""
var line_end := 0.
var labels: Array[Label3D] = []
var buds: Array[Node3D] = []
var stars: Array[MeshInstance3D] = []
var eggs: Array[MeshInstance3D] = []
var beam: MeshInstance3D
var guide: Node3D
var guide_light := OmniLight3D.new()
var lock: MeshInstance3D
var target := Vector3.ZERO
var origin := Vector3.ZERO
var travel := 1.
var landing := 0.
var finale := false
var whistle := AudioStreamPlayer3D.new()

func build(state: Grove, player: int) -> void:
	data = state
	role = player
	landscape()
	for i in Grove.CENTERS.size():
		var label := Label3D.new()
		label.position = center(i,2.65)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 42
		label.outline_size = 12
		label.pixel_size = .008
		label.modulate = Color("fff1b2")
		label.visibility_range_end = 33
		add_child(label)
		labels.append(label)
		var p := center(i)
		if i in [5,13,18,19]:
			continue
		if i >= 21:
			# The survey stakes still carry the keeper's amber tags.
			stem(brass,[p,p+Vector3.UP*1.68],[.09,.045])
			for k in 3:
				pearl(gold,p+Vector3.UP*(1.+k*.23),Vector3(.52,.115,.52))
			arc(brass,p+Vector3.UP*1.32,.55,.04,PI*.5)
			continue
		if i >= 14 and i < 18:
			arc(brass,p+Vector3.UP*1.22,1.05,.1,PI*.5)
			for j in 2:
				stars.append(model(self,sphere,ice,p+Vector3.UP*(.69+j*.76),Vector3.ONE*.45))
			for j in 10:
				var a := TAU*j/10
				var d := Vector3(cos(a),sin(a),0)
				var pivot := p+Vector3.UP*1.22
				stem(gold if i%2 == 0 else ice,[pivot+d*.97,pivot+d*1.28],[.06,.014])
			continue
		if i in [10,11,12]:
			for j in 3:
				arc(brass if j < 2 else ice,p+Vector3.UP*1.62,.66+j*.18,.064,PI*(.5+j*.14))
			pearl(ice,p+Vector3.UP*1.62,Vector3.ONE*.68)
			continue
		if i == 20:
			arc(ice,p+Vector3.UP*.18,2.35,.1)
			continue
		for j in 13:
			var d := radial(TAU*j/13)
			var h := 1.12 if j%2 else .73
			stem(leaves[i%4],[p,p+d*.59+Vector3.UP*.24,p+d*.91+Vector3.UP*h*.62,p+d*.85+Vector3.UP*h],[.06,.28,.2,.012],.32)
		if i == 0:
			eggs.append(model(self,sphere,leaves[2],p+Vector3.UP*1.08,Vector3(1.12,1.81,1.12)))
			for j in 5:
				eggs.append(model(self,hoop,milk,p+Vector3.UP*(.68+.18*j),Vector3.ONE*(.61-.025*absf(2-j))))
		if i in [1,2,3,4]:
			for j in Grove.BEATS[i-1]:
				pearl(milk,p+Vector3.UP*(1.03+j*.24),Vector3.ONE*.21)
		if i in [6,7,8,9]:
			var bud := Node3D.new()
			add_child(bud)
			buds.append(bud)
			model(bud,hoop,gold,Vector3.ZERO,Vector3.ONE*.76)
			model(bud,sphere,milk,Vector3.ZERO,Vector3(.44,.23,.44))
	flush()
	guide = animal(.86,milk)
	guide.add_child(guide_light)
	guide.add_child(whistle)
	whistle.stream = sunling_call()
	whistle.unit_size = 12.
	whistle.volume_db = -11
	guide_light.omni_range = 5
	guide_light.light_color = Color("ffb556")
	guide_light.light_energy = 2.
	for i in 10:
		animal(rng.randf_range(.7,2.4),pink if i%3 else ice)
	beam = model(self,sphere,gold,Vector3.ZERO)
	lock = model(self,hoop,milk,Vector3.ZERO)
	update(0.,data.checkpoint())

func animal(size: float, mat: Material) -> Node3D:
	var animal_root := Node3D.new()
	sky_fish.append(animal_root)
	add_child(animal_root)
	animal_root.scale = Vector3.ONE*size
	model(animal_root,sphere,mat,Vector3.ZERO,Vector3(.41,.39,1.07))
	for side in [-1,1]:
		model(animal_root,sphere,hull,Vector3(.145*side,.065,-.3),Vector3.ONE*.13)
		var fin := Node3D.new()
		animal_root.add_child(fin)
		wings.append(fin)
		for j in 5:
			var feather := model(fin,sphere,mat if j == 0 else leaves[j%4],Vector3(side*(.5-.047*j),0,-.22+.18*j),Vector3(1.05-.104*j,.08,.29))
			feather.rotation.y = side*(.25-j*.27)
		model(animal_root,sphere,mat,Vector3(.09*side,0,.79),Vector3(.045,.045,1.04)).rotation.y = side*.16
	return animal_root

func fauna(delta: float) -> void:
	for i in sky_fish.size():
		var fish := sky_fish[i]
		var phase := time*(4.1 if i else 8.)+i
		wings[i*2].rotation.z = sin(phase)*.65
		wings[i*2+1].rotation.z = -sin(phase)*.65
		if i:
			var a := i*2.31+time*.18
			fish.position = Vector3(19*sin(a),5+2*sin(a*3),-10*i+12*cos(a))
			fish.rotation = Vector3(.12*cos(a*3),a-PI*.5,.23)
	guide.visible = stage > 0
	var to := center(5,2.1)
	if stage == 1 and data.flights:
		to = center(6+Grove.ROUTE[data.flights-1],2.65)
	if stage == 2:
		to = center(9,2.85) if time < landing else center(13,2.3)
	if stage == 3:
		to = center(20,2.1)
	if target != to:
		origin = guide.position
		target = to
		travel = 1. if delta == 0 else 0.
		if delta > 0 and guide.visible:
			whistle.play()
	travel = minf(1.,travel+delta*.32)
	var bob := Vector3(.64*sin(time),.22*sin(time*2),.57*cos(time))
	guide.position = origin.lerp(target,smoothstep(0,1,travel))+Vector3.UP*5*sin(PI*travel)+bob
	guide.rotation.y = -time if travel == 1 else atan2(origin.x-target.x,origin.z-target.z)

func update(delta: float, players: PackedVector2Array) -> void:
	time += delta
	if stage != data.stage:
		if stage == 1 and data.stage == 2:
			landing = time+4.
		stage = data.stage
		hint = -1
		until = 0
		say(INTRO[stage])
	elif not previous.is_empty():
		if previous[3] != data.misses:
			say("The shell falls quiet. That offering didn't match the call.")
		elif previous[2] != data.fed:
			say("A tiny heartbeat answers. Half the shell is warm.")
		elif previous[4] != data.flights:
			hint = -1
			until = 0
			say("A root unfurls towards the next lens. She wants to go higher.")
		elif previous[21] != data.page:
			until = 0
			say(JOURNAL[data.reading])
	previous = data.snapshot()
	if data.victory and not finale:
		finale = true
		say("IRI   /   If you can hear this, keep your hands off the teeth. One of them just turned.",18)
	for i in runners.size():
		var bridge := runners[i]
		var growing := data.grown(Grove.LINKS[i])
		if growing and not bridge.visible:
			bridge.position.y = -4.
		bridge.visible = growing
		bridge.position.y = move_toward(bridge.position.y,0,delta*4.)
	for shell in eggs:
		shell.visible = stage == 0
	for j in 4:
		var y := 1.12+.63*data.bloom[j]
		buds[j].position = buds[j].position.lerp(center(6+j,y),1. if delta == 0 else 1.-exp(-6*delta))
		for k in 2:
			var star := stars[j*2+k]
			var lit := data.sap[j] > k and (role != j%2 or stage == 3)
			star.material_override = milk if lit else hull
	beam.visible = stage == 1
	lock.visible = stage == 1 and data.charge > 0
	if stage == 1:
		var a := center(10+data.flights,1.62)
		var b := buds[data.aim].position
		beam.position = (a+b)*.5
		beam.scale = Vector3(.083,.083,a.distance_to(b))
		beam.look_at(b)
		lock.position = b
		lock.scale = Vector3.ONE*(1.63-data.charge/float(Grove.HOLD))
	for i in labels.size():
		labels[i].text = title(i)
		labels[i].visible = players[role].distance_to(Grove.CENTERS[i]) > 1.7 and not labels[i].text.is_empty()
	fauna(delta)

func title(i: int) -> String:
	if i >= 21:
		return "Field note" if not (data.records & (1 << (i-21))) else ""
	if stage == 0:
		if i == 0:
			return "The call"
		if i >= 1 and i <= 4:
			return Grove.FLOWERS[i-1]
	if stage == 1:
		if i >= 6 and i <= 9:
			return Grove.PERCH[i-6]
		if i == 10+data.flights:
			return "Sun lens"
	if stage == 2 and i >= 14 and i <= 17:
		return Grove.VALVES[i-14]+("  ·  turn" if i%2 == role else "  ·  %d/2" % data.sap[i-14])
	if stage == 3 and i in [18,19,20]:
		return "Descent" if i == 20 else "↓"
	return ""

func say(text: String, seconds := 9) -> void:
	line = text
	line_end = time+seconds

func request_hint() -> void:
	hint = mini(hint+1,2)
	until = time+14

func clue() -> String:
	if hint == 0:
		return ["Why do you hear different things from the egg?", "Follow the beam. Compare the wind with the sonar.", "Watch two gauges when your companion turns a wheel.", "Follow the new root from Ice."][stage]
	if hint == 1:
		return ["Share what the egg needs. Only your partner can identify it in the flowers.", "Tell each other the perch and height. Tune the flower and lens, then both stay close.", "Each turn raises this vessel and the next one clockwise. Full wraps to empty.", "The descent needs both of you inside the luminous ring."][stage]
	var goal := data.goal(role)
	match stage:
		0:
			if data.fed & (1 << role):
				return "Your gift was accepted. Help your companion find "+Grove.FLOWERS[Grove.SOURCE[1-role]-1]+"."
			return "Offer your sample at the egg." if goal == 0 else "Collect a sample at "+title(goal)+" and bring it to the egg."
		1:
			return "Human at %s, raise to %s. Robot at the sun lens, aim at %s. Hold, then whistle." % [Grove.PERCH[Grove.ROUTE[data.flights]],Grove.HEIGHTS[Grove.LIFT[data.flights]],Grove.PERCH[Grove.ROUTE[data.flights]]]
		2:
			if goal == 13:
				return "Wait here and read the gauges to your companion."
			return "Turn %s %d more time(s)." % [Grove.VALVES[goal-14],data.turns()[goal-14]]
	return "Walk down to the great brass wheel together."

func caption() -> String:
	if time < until and hint >= 0:
		return "HINT   /   "+clue()
	return line if time < line_end else ""

func prompt(players: PackedVector2Array, key: String) -> String:
	var i := data.site(players[role])
	var use := "[ %s ]  " % key
	if i >= 21:
		return use+"Read Iri’s field note"
	match data.stage:
		0:
			var need := "The egg needs 4 beats" if role == 0 else "The egg needs honey"
			if i in [1,2,3,4]:
				var trait_name: String = Grove.SCENTS[i-1] if role == 0 else "%d beats" % Grove.BEATS[i-1]
				var action := "Gift accepted" if data.fed & (1 << role) else use+("Take nectar" if role == 0 else "Record song")
				return "%s   ·   %s   ·   %s" % [Grove.FLOWERS[i-1],trait_name,action]
			if data.fed & (1 << role):
				return "Gift accepted   ·   "+need
			if data.sample[role]:
				return (use+"Offer " if i == 0 else "Carrying  ·  ")+Grove.FLOWERS[data.sample[role]-1]+"   ·   "+need
			return need+"   ·   "+("Find the right nectar" if role == 0 else "Find the right song")
		1:
			if data.charge == Grove.HOLD:
				return use+"Whistle to the sunling" if role == 0 else "Keep the light steady   ·   Ask for a whistle"
			if data.charge:
				return "Hold still   ·   She’s about to leap"
			if role == 0:
				var wind: String = "Wind towards "+Grove.PERCH[Grove.ROUTE[data.flights]]
				if i >= 6 and i <= 9:
					return wind+"   ·   "+Grove.HEIGHTS[data.bloom[i-6]]+"   ·   "+use+"Lift petals"
				return wind+"   ·   Find the perch"
			var sonar: String = "Sonar  ·  "+Grove.HEIGHTS[Grove.LIFT[data.flights]]
			if i == 10+data.flights:
				return sonar+"   ·   Aimed at "+Grove.PERCH[data.aim]+"   ·   "+use+"Turn lens"
			return sonar+"   ·   Find the sun lens"
		2:
			var gauges := "Fill all four"
			for j in [1-role,3-role]:
				gauges += "   ·   %s %d/2" % [Grove.VALVES[j],data.sap[j]]
			if i >= 14 and i <= 17 and i%2 == role:
				return use+"Turn "+Grove.VALVES[i-14]+"   ·   "+gauges
			return gauges
	return "The descent begins" if data.victory else "Descend together to the wheel"


func sunling_call() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 24000
	var samples := PackedByteArray()
	samples.resize(48000)
	var phase := 0.
	for i in 24000:
		var t := i/24000.
		var sweep := smoothstep(.08,.41,t)-.47*smoothstep(.58,.87,t)
		phase += TAU*(586+430*sweep+7*sin(37*t))/24000.
		var volume := sin(PI*t)*(.69+.28*cos(18*t))
		samples.encode_s16(i*2,int(14600*volume*(sin(phase)+.23*sin(2.02*phase))))
	clip.data = samples
	return clip
