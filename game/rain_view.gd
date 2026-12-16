extends Node3D

const Rain = preload("res://rain.gd")
const VERBS := ["","Take the sling","Hook the bough","Let go","Splice the tips","Part the graft",
	"Take the aerial root","Let go","Hitch it over the lip","Unhitch","Free the feeder",
	"Splice the feeder","Graft from below","Catch the sock"]
const VOICES := [
	"ROBOT   /   I thought it was raining. Then a drop went up my sleeve.",
	"HUMAN   /   She hung her washing out. She meant to be back by now.",
	"ROBOT   /   Little stitches in the cuffs. Somebody’s let them out twice.",
	"HUMAN   /   Look through the glass. Those little lights are swimming."
]
var data: Rain
var rendered_players := PackedVector2Array()
var role: int
var positions := PackedVector2Array()
var art := preload("res://rain_art.gd").new()
var previous := []
var stories: Array[String] = []
var story := ""
var story_time := 0.
var hint := 0
var tip := ""
var tip_time := 0.
var context := []
var notes: Array[AudioStreamPlayer3D] = []

func change_role(state: Rain, player: int) -> void:
	data = state
	role = player
	tip_time = 0.
	hint = 0

func build(state: Rain, player: int) -> void:
	data = state
	role = player
	add_child(art)
	art.build()
	for i in 3:
		var player3d := AudioStreamPlayer3D.new()
		var water := AudioStreamWAV.new()
		water.format = AudioStreamWAV.FORMAT_16_BITS
		water.mix_rate = 16000
		var bytes := PackedByteArray()
		bytes.resize(64000)
		for k in 32000:
			var t := float(k)/water.mix_rate
			var pitch := 196.*pow(1.5,i)
			var phase := TAU*pitch*(t+.12*t*t)
			var tone := sin(phase)+.32*sin(phase*2.01)+.23*sin(phase*3.99)
			bytes.encode_s16(2*k,int(11000*tone*sin(PI*t*.5)*exp(-t)))
		water.data = bytes
		player3d.stream = water
		player3d.unit_size = 9
		player3d.position = [Vector3(0,3,-10),Vector3(-7,5,-40),Vector3(7,5,-40)][i]
		add_child(player3d)
		notes.append(player3d)
	update(0,data.checkpoint())

func update(delta: float, players: PackedVector2Array) -> void:
	positions = players.duplicate()
	art.update(data,players if rendered_players.is_empty() else rendered_players,delta)
	var now := [data.stage,data.graft,data.feed,data.sock,data.victory]
	if now != previous:
		if previous.is_empty():
			stories.append(VOICES[data.stage])
		else:
			if data.stage > previous[0]:
				stories.append(VOICES[data.stage])
			if data.graft != previous[1]:
				notes[0].play()
			for s: int in [-1,1]:
				if data.raised(s) != (previous[2] == s or previous[0] == 3):
					var sound := notes[1+Rain.index(s)]
					sound.pitch_scale = 1. if data.raised(s) else .58
					sound.play()
			if data.sock and not previous[3]:
				stories.append("ROBOT   /   There. Two again.    HUMAN   /   You even matched the stripes.")
		if data.victory:
			stories.clear()
			story = "ROBOT   /   I can see the soles of our shoes.    HUMAN   /   They can see us too."
			story_time = 10.
			tip_time = 0.
		previous = now
	var frame := [data.stage,data.graft,data.feed,data.tied,data.tug,data.hauling,data.sock,
		data.spring==Rain.RISE,data.lift[0]==0,data.lift[1]==0,minf(players[0].y,players[1].y)<-20]
	if context != frame or (hint == 3 and tip_time > 0 and not tip.ends_with(instruction())):
		if context.is_empty() or context[0] != data.stage:
			hint = 0
		tip_time = 0.
		context = frame
	tip_time -= delta
	if tip_time <= 0:
		story_time -= delta
		if story_time <= 0 and not stories.is_empty():
			story = stories.pop_front()
			story_time = 6.

func instruction() -> String:
	for i: int in [role,1-role]:
		var step := data.suggest(i,positions)
		if step.is_empty() or (not step[2] and positions[i].distance_to(step[0])<.32):
			continue
		return ("Human   /   " if i==0 else "Robot   /   ")+step[1]
	return "Watch where the branches settle."

func request_hint() -> void:
	if data.victory:
		return
	hint = mini(3,hint+1)
	var question := data.stage
	if question == 1 and minf(positions[0].y,positions[1].y) < -20:
		question = 2
	var msg := ""
	if hint == 1:
		msg = ["The fruit hangs between two curved horns. What grows beyond the low arches?",
			"Look past the fruit. Has the far end moved?",
			"Look at the two gardens from the fork below. Which one is drinking?",
			"Can you see the light beneath the washing from here?"][question]
	elif hint == 2:
		msg = ["Human can walk the sling sideways. Robot can join a feeder on either side where the tips meet.",
			"The joined tip carries both of you. The little roots lead down from the washing.",
			"One feeder lifts one garden. An aerial root hitched above reaches a branch only when it sinks.",
			"The parted roots lead to a common pool. You can take different slopes."][question]
	else:
		msg = instruction()
	tip = "HINT   /   "+msg
	tip_time = 12.

func caption() -> String:
	if tip_time>0:
		return tip
	return story if story_time>0 else ""

func prompt(players: PackedVector2Array, key: String) -> String:
	var action := data.action(role,players)
	if action:
		return "[ %s ]   %s" % [key,VERBS[action]]
	var p := players[role]
	var s := 1 if p.x > 0 else -1
	if role and not data.graft and p.distance_to(Rain.splice(s))<1.4:
		return "Sling loose" if data.tug else "Tips apart"
	if role and data.stage==2 and p.distance_to(Rain.well(s))<1.4 and p.y >= -44.5:
		return "Dry cut" if data.tied != s else "No sap in the fork"
	if role and data.stage==1 and p.distance_to(Rain.splice(data.graft))<1.4:
		return "Graft under strain"
	return ""
