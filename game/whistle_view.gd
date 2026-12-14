extends Node3D

const W = preload("res://whistle.gd")
const STORY := [
	"IRI   /   My sister and I had a song for the walk home. We never played it the same way twice.",
	"ROBOT   /   Did you see her take a breath?",
	"HUMAN   /   The wind’s coming back. She’s turning our song around.",
	"IRI   /   I used to stop outside our door so we could finish the last line."
]
var data: W
var role: int
var art := preload("res://whistle_art.gd").new()
var song := preload("res://whistle_song.gd").new()
var last_stage := -1
var last_state := PackedInt32Array()
var line := ""
var duration := 0.
var hint := 0
var help := ""
var remaining := 0.
var here := Vector2.ZERO
var was_playing := false
var feedback := false

func build(state: W, player: int) -> void:
	data = state
	role = player
	add_child(art)
	art.build()
	add_child(song)
	update(0.,data.checkpoint())

func say(text: String, seconds := 7.) -> void:
	feedback = false
	line = text
	duration = seconds

func update(delta: float, players: PackedVector2Array) -> void:
	here = players[role]
	duration -= delta
	remaining -= delta
	var changed := last_stage != data.stage
	if changed:
		last_stage = data.stage
		hint = 0
		say(STORY[data.stage])
	var state := data.snapshot()
	state[3] = int(data.playback > 0)
	if state != last_state:
		remaining = 0
		last_state = state
	if was_playing and not data.playback and data.stage in [0,2] and not changed:
		var reason := data.conflict()
		if reason:
			say(reason,5.)
			feedback = true
	if feedback and (data.held[0] >= 0 or data.held[1] >= 0):
		duration = 0
	was_playing = data.playback > 0
	art.animate(delta,data)
	song.advance(delta,data)

func request_hint() -> void:
	if data.playback or data.victory:
		return
	hint = mini(3,hint+1)
	remaining = 13.
	help = "HINT   /   "
	if data.stage == 3:
		if here.y >= -W.SPAN-18:
			help += "Walk past the ends of the rails, then turn in towards the two rings. "
		help += "Follow the centre planks to the spiral together."
	elif -here.y < W.SPAN*data.bar()-2.:
		help += "The first sails are open. Follow the planks to the second comb."
	elif hint == 1:
		help += ["The small bird opens both wings between the tall feathers.","Watch the bird’s blue feathers. Where does your reed sit level with one?"][data.bar()]
	elif hint == 2:
		help += ["Keep all three reeds audible. Leave two adjacent gaps between notes of different heights, plus one separate gap.",
			"Give each reed its own empty beat. Its pitch must differ from the bird on either adjacent beat."][data.bar()]
	else:
		help += next_move()

func next_move() -> String:
	var lane := data.held[role]
	var step := data.suggestion(role)
	if lane >= 0 and lane != step.x:
		return "Walk off the track to put %s back." % "ABC"[lane]
	if step.x >= 0:
		var target := W.track(data.bar(),role,step.x,step.y)
		var name := "reed" if role == 0 else "sleeve"
		var stop: String = W.NAMES[step.y] if role == 0 else "beat %d" % (step.y+1)
		if lane >= 0:
			if data.cursor[role] == step.y:
				return "Use to park %s at %s." % ["ABC"[lane],stop]
			return "Walk towards the %s to %s, then park." % ["sails" if target.y < here.y else "entrance",stop]
		return "Take %s %s on the %s track. Walk to %s and park it." % [name,"ABC"[step.x],["inner","middle","outer"][step.x],stop]
	var other := data.suggestion(1-role)
	if other.x >= 0:
		return ("Robot can move sleeve %s to beat %d." % ["ABC"[other.x],other.y+1] if role == 0
			else "Human can tune reed %s to %s." % ["ABC"[other.x],W.NAMES[other.y]])
	if data.ready & (1<<role):
		return "Your bellows is set. Your partner can finish at the other ring."
	if data.held[1-role] >= 0:
		return "Your part fits. Wait for the other handle to settle before using the bellows."
	return "Stand on the %s ring in front of the feathers and use the bellows." % ["amber","jade"][role]

func caption() -> String:
	if data.stage == 3 and data.beat_index() >= 13:
		return "The flock sings both parts. On the old tape, Iri breaks into laughter."
	if remaining > 0:
		return help
	return line if duration > 0 else ""

# Keep a compact, silent copy of the comb visible from the far ends of the
# tracks. The same column lights on both clients, at the server's beat.
func phrase() -> String:
	var beat := data.beat_index()
	var b := (0 if beat < 8 else 1) if data.stage == 3 else data.bar()
	var parts := PackedStringArray()
	for i in 8:
		var mark := data.mark(b,i,true,true)
		var token := "%d  %s" % [i+1,mark]
		parts.append("[ "+token+" ]" if data.playback and beat >= 0 and beat < (16 if data.stage == 3 else 8) and beat%8 == i else token)
	return ("   " if b == 1 else "     ").join(parts)

func prompt(players: PackedVector2Array, key: String) -> String:
	var p := players[role]
	var use := "[ %s ]   " % key
	if data.playback:
		return phrase()
	var at_ring := p.distance_to(W.bellows(data.bar(),role)) <= 1.45
	if data.stage == 3:
		if at_ring and players[1-role].y >= -W.SPAN-18:
			return use+"Hear our song again   ·   Or follow the spiral together"
		return "Wait for your companion at the spiral" if p.y <= W.END else "Follow the spiral together"
	var lane := data.lane_at(role,p)
	if lane >= 0:
		var n := data.notch_at(role,p)
		var mark: String = W.NAMES[n] if role == 0 else "beat %d" % (n+1)
		var noun := "reed" if role == 0 else "sleeve"
		if data.held[role] == lane:
			return phrase()+"\nWalk along the track   ·   Leave to undo   ·   "+use+"Park %s at %s" % ["ABC"[lane],mark]
		var parked := data.value(data.bar(),role,lane)
		var status: String = "free" if parked < 0 else (W.NAMES[parked] if role == 0 else "beat %d" % (parked+1))
		return phrase()+"\n"+use+"Take %s %s    ·    %s" % [noun,"ABC"[lane],status]
	if at_ring:
		if data.held[1-role] >= 0:
			return phrase()+"\nYour partner is still shaping the tune"
		return phrase()+"\n"+use+("Release bellows" if data.ready & (1<<role) else "Offer our tune")
	if -p.y < W.SPAN*data.bar()-2.:
		return ""
	if -p.y < W.SPAN*data.bar()+5.35:
		return ["Wind comb   ·   Three amber reeds","Inside the low whistle   ·   Three jade sleeves"][role]
	return phrase()+"\n"+("Meet at the two rings" if not data.incomplete() else "Amber reeds   ·   Jade sleeves")
