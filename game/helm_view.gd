extends Node3D

const Helm = preload("res://helm.gd")
const HAUL := ["hard left","left","straight","right","hard right"]
const RAYS := ["tuck","half fan","full fan"]
const INTRO := [
	"IRI   /   I can hear you. You’re up on her shoulder. Can you see the light over the inlet?",
	"ROBOT   /   Two lights. And the water’s pulling at my feet.",
	"IRI   /   Turn her towards the sunrise for me. I’d like to see where she’s looking.",
	"HUMAN   /   I’ve let go. Come up to the bow with me."
]
var data: Helm
var role: int
var art := preload("res://helm_art.gd").new()
var positions := PackedVector2Array()
var context := []
var hint := 0
var help := ""
var help_time := 0.
var story := ""
var story_time := 0.
var voice := AudioStreamPlayer.new()

# A breath below the chord. The high partial arrives after the water turns.
func breath() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 16000
	var bytes := PackedByteArray()
	bytes.resize(8*wave.mix_rate)
	for i in 4*wave.mix_rate:
		var t := float(i)/wave.mix_rate
		var a := TAU*(83*t+5*t*t+1.2*sin(2*t))
		var tone := sin(a)+.34*sin(a*1.5)+smoothstep(.6,2.7,t)*.46*sin(a*3.)
		bytes.encode_s16(2*i,int(tone*6100*pow(sin(PI*t*.25),2)))
	wave.data = bytes
	return wave

func build(state: Helm, player: int) -> void:
	data = state
	role = player
	add_child(art)
	art.build()
	add_child(voice)
	voice.stream = breath()
	voice.volume_db = -11
	update(0,data.checkpoint())

func say(text: String) -> void:
	story = text
	story_time = 7.

func update(delta: float, players: PackedVector2Array) -> void:
	positions = players.duplicate()
	art.update(data,players,delta)
	var now := [data.stage,data.reach,data.set_mask,data.ticks > 0,data.victory]
	if context != now:
		help_time = 0
		var new_stage: bool = context.is_empty() or context[0] != data.stage
		if new_stage or context[1] != data.reach:
			hint = 0
		if new_stage:
			if data.reach == 2 or data.stage != 1:
				say(INTRO[data.stage])
			else:
				say("ROBOT   /   I can feel another current under the first.")
		if data.victory:
			say("ROBOT   /   She’s still turning.    HUMAN   /   I know.")
		elif data.ticks:
			voice.pitch_scale = .75 if data.stage == 3 else .94+data.fan*.04
			voice.play()
			if data.stage == 3:
				say("IRI   /   Wait…")
			elif data.reach == 0 and data.through():
				say("HUMAN   /   The whole coast! We moved the whole coast!")
			elif data.reach == 2 and data.through():
				say("ROBOT   /   There’s a river under the sea." if data.landing(data.course(data.edge,data.fan)) < 19 else
					"HUMAN   /   They’re keeping pace with us!")
		elif not context.is_empty() and context[3] and data.missed:
			say("The light is still out there." if data.heading else "The wake straightens.")
		elif data.reach == 1 and not context.is_empty() and context[1] == 0:
			say("ROBOT   /   I think she liked that. Again?")
		elif data.reach == 4 and not context.is_empty() and context[1] == 3:
			say("HUMAN   /   There’s the library. Those four lines went right past its spire.")
		context = now
	help_time -= delta
	if help_time <= 0:
		story_time -= delta

func caption() -> String:
	if help_time > 0:
		return "HINT   /   "+(instruction() if hint == 3 else help)
	return story if story_time > 0 else ""

func instruction() -> String:
	if data.stage == 3:
		return "Leave both rails. Walk back to the crossing, then out along the middle path together."
	var choice := data.suggest()
	for i in 2:
		if data.set_mask & (1<<i) and data.setting(i,positions[i]) != choice[i]:
			return ("Human" if i == 0 else "Robot")+", use your rail again to release it."
	var who := 1-role if data.set_mask & (1<<role) else role
	if not Helm.on_rail(positions[who],who):
		return "Human, follow the single amber line to the left rail." if who == 0 else \
			"Robot, follow the twin lines under the low rib on the right."
	if who == 0:
		return "Human, use notch %d of five from the left (%s), facing the sea." % [choice.x+3,HAUL[choice.x+2]]
	return "Robot, use the %s group of rays (%s), facing the sea." % [["left","middle","right"][choice.y-1],RAYS[choice.y-1]]

func request_hint() -> void:
	if data.ticks or data.victory:
		return
	hint = mini(3,hint+1)
	help_time = 12.
	if hint == 1:
		help = ["What happens to the amber sight and the fin as you walk along each rail?",
			"Which way do the jade ripples run? Are they the same at every ray?",
			"Compare the water at the narrowest and widest parts of the fan.",
			"The middle path points out to sea. Is anyone still on the fin?"][data.stage]
	elif hint == 2:
		help = ["Meet the white sight with the amber one. Each notch turns by the number of rays. Set both rails to stroke.",
			"Add the sideways drift to the pull. Either light at the fork will do. A wide turn can take two strokes.",
			"Deep water now runs against the surface. Try a different spread to catch the other current.",
			"Let her take the last turn. Stand side by side at the bow."][data.stage]

static func direction(n: int) -> String:
	return "ahead" if not n else str(absi(n))+(" left" if n < 0 else " right")

func prompt(players: PackedVector2Array, key: String) -> String:
	if data.victory or data.ticks or data.stage == 3:
		return ""
	var p := players[role]
	if not Helm.on_rail(p,role):
		return ""
	var pull := data.setting(0,players[0])
	var width := data.setting(1,players[1])
	var action := "Release" if data.set_mask & (1<<role) else "Set"
	if data.set_mask & (1<<(1-role)):
		action = "Stroke"
	var detail := ""
	if role == 0:
		var marks := PackedStringArray()
		for x in Helm.MARKS[data.reach]:
			marks.append(direction(data.bearing(x)-data.heading))
		detail = "%s    ·    Pull %s    /    Light %s" % [HAUL[pull+2],direction(pull*width)," or ".join(marks)]
	else:
		var flow := data.current(width)
		detail = "%s    ·    %d %s    /    Drift %s" % [RAYS[width-1],width,"ray" if width == 1 else "rays",direction(flow) if flow else "still"]
	return "[ %s ]   %s    ·    %s" % [key,action,detail]
