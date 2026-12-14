extends Node3D

const Springs = preload("res://springs.gd")
const VOICES := [
	"HUMAN   /   Iri warned us in the orchard. Last spring’s heart is still beating.",
	"ROBOT   /   Two little voices. I can feel them right through my feet.",
	"HUMAN   /   Look at the bend. That little one hatched on the wrong side.",
	"ROBOT   /   She can rest now. Listen… one, two, three. Where’s the fourth?"
]
const DOCKS := ["the grille","the near bud","the fork","the far bud","the last stop by the folded gate"]
var data: Springs
var role: int
var rendered_players := PackedVector2Array()
var positions := PackedVector2Array()
var art := preload("res://springs_art.gd").new()
var thump := AudioStreamPlayer.new()
var previous := []
var hint := 0
var help := ""
var help_time := 0.
var line := ""
var remaining := 0.

func build(state: Springs, player: int) -> void:
	data = state
	role = player
	add_child(art)
	art.build()
	# The second softer knock belongs to the same contraction.
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 16000
	var bytes := PackedByteArray()
	bytes.resize(16000)
	for i in 8000:
		var t := i/16000.
		var strike := sin(TAU*t*68.)*exp(-19.*t)
		if t > .17:
			strike += .68*sin(TAU*(t-.17)*91.)*exp(-21.*(t-.17))
		bytes.encode_s16(2*i,roundi(strike*13500))
	sound.data = bytes
	thump.stream = sound
	thump.volume_db = -10
	add_child(thump)
	update(0,data.checkpoint())

func update(delta: float, players: PackedVector2Array) -> void:
	positions = players.duplicate()
	var before := int(art.time*.91)
	var human := players[0] if rendered_players.is_empty() else rendered_players[0]
	art.update(data,delta,human.y)
	var beat := int(art.time*.91)
	if beat != before and (data.stage < 3 or beat%4 != 3):
		thump.pitch_scale = 1.+data.cuff*.00095
		thump.play()
	help_time -= delta
	if help_time <= 0:
		remaining -= delta
	var context := [data.stage,data.learned,data.valves,data.held,roundi(data.cuff/60.),data.nested,
		data.leading,data.sheltered(),data.can_nest(),data.victory,players[1].distance_to(data.cradle())<=2.1]
	if context != previous:
		help_time = 0
		if previous.is_empty() or data.stage != previous[0]:
			hint = 0
			line = VOICES[data.stage]
			remaining = 8.
		elif data.nested and not previous[5]:
			line = "HUMAN   /   The old wall’s warm again. She tucked it under her wing."
			remaining = 6.
		elif data.learned != previous[1]:
			line = "ROBOT   /   It’s beating on its own!"
			remaining = 5.
		elif data.cuff == 240 and not data.nested and not data.held:
			line = "HUMAN   /   The old heart’s gone so pale."
			remaining = 5.
		elif data.stage == 0 and data.valves == 3 and previous[2] != 3:
			line = "ROBOT   /   Both are open. I can barely feel a pulse."
			remaining = 5.
		if data.victory:
			line = "Three beats, then silence. The little one is safe under her wing."
			remaining = 9.
		previous = context

func prompt(players: PackedVector2Array, key: String) -> String:
	if data.stage == 3:
		return ""
	var use := "[ %s ]   " % key
	var p := players[role]
	if role == 0:
		if data.held:
			return use+"Set cuff at "+DOCKS[roundi(data.cuff/60.)]
		return use+"Take cuff" if data.near_cuff(p) else ""
	var bit := data.valve(p)
	if bit:
		return use+("Close valve" if bit & data.valves else "Open valve")
	if data.stage == 2 and not data.nested:
		if data.at_nest(p):
			return use+"Settle the little one"
		if data.leading:
			return use+"Let it rest"
		if p.distance_to(data.cradle())<=2.1:
			return use+"Offer your hand"
	return ""

func caption() -> String:
	if help_time > 0:
		return "HINT   /   "+help
	return line if remaining > 0 else ""

func instruction() -> String:
	if data.stage == 3:
		return "Follow the open ribs downhill together."
	if data.stage < 2:
		var change := data.next_valves() ^ data.valves
		if change:
			var bit := 1 if change & 1 else 2
			return "Robot, %s the %s valve under the winged animal." % [
				"close" if data.valves & bit else "open","near" if bit==1 else "far"]
	elif not data.nested:
		if data.at_nest(positions[1]):
			return "Robot, use your hand again at the amber nest."
		if not data.leading:
			if positions[1].distance_to(data.cradle())<=2.1:
				return "Robot, offer your hand to the little one here."
			var side := "amber" if data.child > 60 else "jade"
			return "Robot, find the little one on the %s side of the raised bend and offer your hand." % side
		if data.child < 112:
			if data.sheltered() or absi(data.cuff-data.target_cuff())>24:
				return "Human, bring the cuff level with the little one. Keep it in your hand."
			if positions[1].distance_to(data.cradle()) > 2.1:
				return "Robot, walk back to the little one on the raised bend."
			return "Robot, walk towards the amber nest. Human, walk the cuff alongside."
		if data.can_nest():
			return "Robot, go to the amber nest on the raised bend."
	if not data.held:
		return "Human, take the bronze cuff from the high path opposite the low arch."
	return "Human, walk the cuff to "+DOCKS[roundi(data.target_cuff()/60.)]+" and set it down."

func request_hint() -> void:
	if data.victory:
		return
	hint = mini(3,hint+1)
	if hint == 3:
		help = instruction()
	elif hint == 1:
		help = ["What moves under each pair of little wings?",
			"Where do the two beats meet?",
			"Which part of the bend is warm?",
			"Look beyond the last stop."][data.stage]
	else:
		help = ["Each bud needs the cuff opposite it and the whole pulse to itself.",
			"The middle stop can feed both open valves now.",
			"The little one follows a hand only in the cuff’s warmth. Its nest is by the old heart.",
			"The two paths meet again under the ribs."][data.stage]
	if data.nested and data.stage == 2 and hint < 3:
		help = "Which heart is carrying her now?" if hint == 1 else "The return is safe. The cuff can go all the way."
	help_time = 12.
