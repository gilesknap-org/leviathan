extends Node3D

const Wing = preload("res://wing.gd")
const NAMES := ["Human","Robot"]
const MEMORY := "IRI   /   My sister slept here for three nights. On the fourth, it brought her a blanket."
const VOICE := [
	"ROBOT   /   It keeps trying to fly.    HUMAN   /   Let’s lend it a wing.",
	"HUMAN   /   I saw its shadow go ahead of it.",
	"ROBOT   /   The lines cross here. It’s looking at me.",
	"HUMAN   /   That’s the call from downstairs."
]
var data: Wing
var rendered_players := PackedVector2Array()
var role: int
var art := preload("res://wing_art.gd").new()
var positions := PackedVector2Array()
var hint := 0
var guidance := 0.
var story := ""
var duration := 0.
var last_stage := -1
var last_heard := false
var last_flight := false
var last_brush := 0
var signs: Array[Label3D] = []
var whistle := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var sheltered := false
var answered := false

func sign_at(p: Vector3, text: String, limit: float) -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.text = text
	label.position = p
	label.font_size = 42
	label.outline_size = 11
	label.pixel_size = .006
	label.visibility_range_end = limit
	add_child(label)
	return label

func call_song() -> void:
	var song := AudioStreamWAV.new()
	song.format = AudioStreamWAV.FORMAT_16_BITS
	song.mix_rate = 16000
	var bytes := PackedByteArray()
	bytes.resize(64000)
	var phase := 0.
	for j in 32000:
		var t := j/16000.
		var f := 660.*pow(2.,[0,4,7,12][j/8000]/12.)
		phase += TAU*f*(1.-.1*exp(-fmod(t,.5)*36.)+.01*sin(t*39.))/16000
		var amp := sin(PI*fmod(t,.5)*2.)
		bytes.encode_s16(j*2,int((sin(phase)+.16*sin(2.*phase))*amp*5100))
	song.data = bytes
	whistle.stream = song
	add_child(whistle)

func breeze() -> void:
	var sound := AudioStreamWAV.new()
	sound.mix_rate = 16000
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = 48000
	var bytes := PackedByteArray()
	bytes.resize(sound.loop_end*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 342
	var fast := 0.
	var low := 0.
	for j in sound.loop_end:
		fast = lerpf(fast,rng.randf_range(-1,1),.18)
		low = lerpf(low,fast,.024)
		var t := float(j)/sound.loop_end
		var fade := minf(1.,minf(t,1.-t)*23.)
		bytes.encode_s16(j*2,int((fast-low)*fade*(.8+.15*cos(TAU*t))*17500))
	sound.data = bytes
	wind.stream = sound
	wind.volume_db = -34
	add_child(wind)
	wind.play()

func build(state: Wing, player: int) -> void:
	data = state
	role = player
	last_heard = data.heard
	add_child(art)
	art.build()
	call_song()
	breeze()
	answered = state.victory
	for side in 2:
		signs.append(sign_at(Vector3.ZERO,["Keel","Quill"][side],13))
		var q := Wing.perch(side)
		sign_at(Vector3(q.x,31.12,q.y),NAMES[side],12)
	sign_at(Vector3(Wing.NEST.x,21.24,Wing.NEST.y),"Iri",9)
	update(0,data.checkpoint())

func say(text: String, seconds := 6.) -> void:
	story = text
	duration = seconds

func update(dt: float, players: PackedVector2Array) -> void:
	positions = players
	art.animate(data,players if rendered_players.is_empty() else rendered_players,dt)
	var d := fposmod(-players[role].y,Wing.PITCH)
	var aloft := d > 16 and d < 34
	wind.volume_db = move_toward(wind.volume_db,-14. if aloft or data.remaining else -34.,dt*16.)
	if data.victory and not answered:
		answered = true
		whistle.pitch_scale = 1.5
		whistle.play()
	if not sheltered and art.bird.wrap > .5:
		sheltered = true
		say("ROBOT   /   I can feel its heart through my shell.")
	guidance -= dt
	if guidance <= 0:
		duration -= dt
	if last_stage != data.stage:
		hint = 0
		guidance = 0
		last_stage = data.stage
		say(VOICE[last_stage])
	if last_heard != data.heard:
		last_heard = data.heard
		say(MEMORY,8)
	if data.remaining and not last_flight:
		whistle.play()
		guidance = 0
	last_flight = data.remaining > 0
	if data.brushed > last_brush:
		say("A slack line." if data.caught != 3 else "A flurry of down. The bird settles back.",3)
	last_brush = data.brushed
	for k in 2:
		var label := signs[k]
		label.visible = data.stage < 3 and not data.caught & (1<<k)
		if label.visible:
			var q := Wing.cleat(data.stage,k)
			label.position = Vector3(q.x,data.stage*10+(.91 if k else 1.23),q.y+.6)

func attempted(p: Vector2) -> void:
	if data.heard and p.distance_to(Wing.NEST)<=1.75:
		guidance = 0
		say(MEMORY,8)

func prompt(players: PackedVector2Array, key: String) -> String:
	var p := players[role]
	var use := "[ %s ]   " % key
	if data.stage >= 2 and p.distance_to(Wing.NEST) <= 1.75:
		return use+"Listen at the nest"
	if data.stage == 3:
		if p.distance_to(Wing.perch(role)) <= 1.75 and not data.released & (1<<role):
			return use+"Whistle back"
	elif not data.remaining:
		if data.caught & (1<<role):
			if data.groove(role,p):
				return "Walk along the line   ·   Step off to park"
			if Wing.lip(data.stage,p):
				return "Step back to try again"
		elif p.distance_to(Wing.cleat(data.stage,role)) <= 1.45:
			return use+["Take the keel line","Hook the silk inside the quill"][role]
	return ""

func request_hint() -> void:
	if not data.victory:
		hint = mini(3,hint+1)
		guidance = 11

func caption() -> String:
	if data.victory:
		return "ROBOT   /   It waited for us."
	if guidance > 0:
		return "HINT   /   "+clue()
	return story if duration > 0 else ""

func clue() -> String:
	var i := data.stage
	var p := positions[role]
	if data.remaining:
		return "Watch the two trails unfurl behind it. They’ll hold your weight."
	var shelf := maxi(0,floori((-p.y+2)/Wing.PITCH))
	if shelf < i:
		if hint == 1:
			return "The bird has left ribbons behind it."
		if hint == 2:
			return "Either ribbon carries either of you, both ways."
		var path := data.route[shelf]
		return ["","Walk up the light under the bent tree.","Follow the light through the cleft.",
			"Take either stream around the outside.","Walk up either of the two rising streams."][path]
	if i == 3:
		if hint == 1:
			return "There are two warm hollows by the nest."
		if hint == 2:
			return "The little bird is waiting for an answer from both of you."
		var who := 1-role if data.released & (1<<role) else role
		return NAMES[who]+", use the "+["left amber","right jade"][who]+" hollow to whistle back."
	if hint == 1:
		if i == 0 and role == 1:
			return "Watch the bits of down caught in the vents at your feet."
		return ["Where does the down rise? Look beyond the tips to the bent tree.",
			"Look where the shadow’s tips touch stone. There’s wind outside it, too.",
			"Trace the crossed cords. Where do the two columns of down rise?"][i]
	if hint == 2:
		return ["Slide the two ends along their grooves. The nose follows the midpoint.",
			"Bring both ends in equally to hold the nose still, or span the two outer currents.",
			"Robot now draws the left tip. Stretch both ends over the rising air."][i]
	if data.caught != 3:
		var who := 1-role if data.caught & (1<<role) else role
		var direction: String = ["left","right"][Wing.side(i,who)]
		return NAMES[who]+", use the "+direction+[" amber hook."," jade line inside the low arch."][who]
	for path: int in Wing.paths(i):
		if Wing.fits(path,data.ends(i)):
			var action := "Step back, then onto " if Wing.lip(i,p) else "Walk onto "
			return action+["","the sill under the tree.","the sill facing the cleft.",
				"either outer sill.","the sill between the two plumes."][path]
	var goal: Vector2 = Wing.GOAL[i]
	var s := Wing.side(i,role)
	if data.ends(i)[s] == goal[s]:
		s = 1-s
	var name: String = NAMES[Wing.side(i,s)]
	var notch: String = ["inner","middle","outer"][Wing.NOTCH.find(absf(goal[s]))]
	return "%s, walk the %s groove to its %s notch, then step off." % [name,["left","right"][s],notch]
