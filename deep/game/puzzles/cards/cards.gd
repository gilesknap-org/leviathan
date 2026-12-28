class_name CardsPuzzle extends QuietPuzzle
# Dr Vance's word cards. Five strips of notes, five cards, and five leaves of her log that say when each answer came.
# The leaves draw the rise and fall but not the notes, and say what was happening but not the word:
# strip to leaf by its shape, leaf to card by its story. One strip has a hole in it, and the card for it is a question mark.
# For two, one has to hold a lamp on for the other to read the strips by: ink_lamp.gd.

## Left to right on the wall.
const CARDS: Array[StringName] = [&"please", &"hello", &"go", &"thank_you", &"here"]
## Where the strips hang at first.
const LINE: Array[StringName] = [&"here", &"go", &"hello", &"thank_you", &"please"]
const LEAVES: Array[StringName] = [&"go", &"please", &"thank_you", &"hello", &"here"]
const WALL := -5.94
const STRIP := Vector2(0.54, 0.24)

## Tests only: laid out for two in a game of one.
static var for_two := false

var pegs: CarrySet
## Only with two players.
var lamp: InkLamp
var voice: PhraseVoice
var answer: PhraseVoice
var _glows: Array[StandardMaterial3D] = []
var _told := false

static func card_x(i: int) -> float:
	return (i - 2) * 0.86

func strip(word: StringName) -> CarryPiece:
	return piece("Strip_" + word) as CarryPiece

func _is_right() -> bool:
	for i in CARDS.size():
		if strip(CARDS[i]).value != 5 + i:
			return false
	return true

func next_move() -> Array:
	for i in CARDS.size():
		var s := strip(CARDS[i])
		if s.value != 5 + i:
			return [s, 5 + i]
	return []

func full() -> bool:
	return pegs.items.all(func(s: CarryPiece) -> bool: return s.value >= 5)

func right_count() -> int:
	var n := 0
	for i in CARDS.size():
		n += int(strip(CARDS[i]).value == 5 + i)
	return n

## Which hint suits: nothing hung yet, or a wall full of mistakes.
func _hint_branch() -> String:
	if lamp and not lamp.one:
		return "_d"
	return "_b" if full() else ""

func _aim(player: Player) -> void:
	super(player)
	if aimed and lamp and lamp.between(to_local(player.view.aim_origin()), to_local(aimed.use_point())):
		aimed = null

func _refresh(now: bool) -> void:
	if now or not pegs or is_solved:
		return
	# All five hung and not right: the bell under the cards says so once, and nothing else. It does not say which.
	if full() and not _is_right():
		if not _told:
			_told = true
			PuzzleSound.play(&"stuck", Vector3(0, 1, WALL) + global_position, -8.0)
	else:
		_told = false

func _celebrate(now: bool) -> void:
	var learned: Array[StringName] = [&"hello", &"here", &"please", &"go"]
	for word in learned:
		Phrases.learn(word)
	if now:
		for g in _glows:
			g.emission_energy_multiplier = 0.5
		return
	await get_tree().create_timer(0.8, false).timeout
	# Each is played under its word; the unfinished one breaks off as it always has.
	for i in CARDS.size():
		if not is_inside_tree():
			return
		create_tween().tween_property(_glows[i], "emission_energy_multiplier", 0.5, 0.5)
		voice.position.x = card_x(i)
		var notes := Phrases.notes(CARDS[i])
		await voice.play_notes(notes, Phrases.lengths(CARDS[i]))
		await get_tree().create_timer(0.35, false).timeout
	# And then, from behind the tiles, one of them again.
	await get_tree().create_timer(1.6, false).timeout
	if is_inside_tree():
		PhraseStrip.show_all_known(self, &"please")
		await answer.play(&"please")

# ---- the room ----------------------------------------------------------

func _build() -> void:
	if Coop.active and Coop.paired or for_two:
		lamp = InkLamp.new()
		lamp.name = "InkLamp"
		lamp.puzzle = self
	var m := Mold.new()
	Shell.station(m, size, {lower = "tile_green", upper = "tile_white", trim = "wood_dark", floor = "lino_green", dado = 1.05, rib = 0.0, beams = true})
	# A long shelf under the cards, and the picture rail they hang from.
	m.grime = 0.08
	m.block("wood", Vector3(4.9, 0.045, 0.34), Vector3(0, 0.94, WALL + 0.16), 0.008, true, &"wood")
	for x: float in [-2.2, 0.0, 2.2]:
		m.block("wood_dark", Vector3(0.05, 0.22, 0.26), Vector3(x, 0.81, WALL + 0.13), 0.006)
	m.block("wood_dark", Vector3(4.9, 0.05, 0.035), Vector3(0, 2.12, WALL + 0.02), 0.006)
	# Cork behind.
	m.block("~cardboard", Vector3(4.7, 0.92, 0.02), Vector3(0, 1.63, WALL + 0.005), 0.004)
	for s: float in [-1.0, 1.0]:
		m.block("wood_dark", Vector3(0.04, 0.98, 0.035), Vector3(s * 2.37, 1.63, WALL + 0.02), 0.006)
	# The string the strips wait on, along the left wall.
	var long := InkLamp.STRING if lamp else 4.2
	var sag := []
	for i in 13:
		var t := i / 12.0
		sag.append(Vector3(-3.86, 1.72 - 0.05 * sin(PI * t), -0.9 - long * t))
	m.tube("rope", sag, 0.005, 6)
	for z: float in [-0.9, -0.9 - long]:
		m.tube("brass", [Vector3(-3.99, 1.72, z), Vector3(-3.84, 1.72, z)], 0.007, 8)
	m.build(self, "Shell")
	_papers()
	_strips()
	_furnish()
	if lamp:
		add_child(lamp)
	voice = PhraseVoice.new()
	voice.voice = &"brass"
	voice.pace = 1.4
	voice.without = Phrases.MISSING
	voice.position = Vector3(0, 1.4, WALL + 0.3)
	add_child(voice)
	answer = PhraseVoice.new()
	answer.voice = &"wall"
	answer.position = Vector3(0, 1.8, WALL - 0.6)
	add_child(answer)

func _papers() -> void:
	var m := Mold.new()
	var own := {}
	for i in CARDS.size():
		var paint := PuzzleLook.picture("word_" + CARDS[i]).duplicate() as StandardMaterial3D
		paint.emission_enabled = true
		paint.emission_texture = paint.albedo_texture
		paint.emission = Color("ffd9a0")
		paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		paint.emission_energy_multiplier = 0.0
		_glows.append(paint)
		own["card%d" % i] = paint
		var tilt := [1.4, -0.8, 0.6, -1.7, 1.1][i] as float
		m.card("card%d" % i, Vector2(0.58, 0.3625), Mold.turned(Vector3(card_x(i), 1.86, WALL + 0.022), 0, 0, tilt))
		m.ball("brass", 0.011, Vector3(card_x(i), 2.02, WALL + 0.024), 8)
	# Her log, leaf by leaf, on the right wall.
	for i in LEAVES.size():
		var z := -1.05 - i * 0.98
		var tilt := [0.9, -1.2, 0.5, 1.5, -0.7][i] as float
		m.card("@evidence_" + LEAVES[i], Vector2(0.72, 0.92), Mold.turned(Vector3(3.985, 1.62, z), -90, 0, tilt))
		m.ball("brass", 0.012, Vector3(3.98, 2.05, z), 8)
	m.build(self, "Papers", own)

func _strips() -> void:
	pegs = CarrySet.new()
	pegs.name = "Pegs"
	add_child(pegs)
	var long := InkLamp.STRING if lamp else 4.2
	var box := AABB(Vector3(-STRIP.x * 0.5, -STRIP.y * 0.5, -0.03), Vector3(STRIP.x, STRIP.y, 0.06))
	for i in 5:
		var t := (i + 0.5) / 5.0
		pegs.add_place(self, "Line_%d" % i, Mold.turned(Vector3(-3.84, 1.72 - 0.05 * sin(PI * t) - STRIP.y * 0.5 - 0.015, -0.9 - long * t), 90), box)
	for i in 5:
		var peg := pegs.add_place(self, "Peg_%d" % i, Transform3D(Basis.IDENTITY, Vector3(card_x(i), 1.40, WALL + 0.03)), AABB(Vector3(-0.36, -0.2, -0.03), Vector3(0.72, 0.82, 0.06)))
		# An empty place shows itself while one is being carried: two pegs and a pencilled outline.
		var m := Mold.new()
		for s: float in [-0.2, 0.2]:
			m.block("wood", Vector3(0.018, 0.07, 0.016), Vector3(s, STRIP.y * 0.5 + 0.02, 0.004), 0.003)
		m.build(peg.body, "Pegs")
	for place in pegs.slots:
		place.verb = "Hang the strip here"
	for i in LINE.size():
		var word := LINE[i]
		var c := CarryPiece.new()
		c.pitch = 0.94 + 0.03 * i
		c.verb = "Take the strip"
		pegs.add_item(c, "Strip_" + word, i, box)
		var m := Mold.new()
		m.card("ink" if lamp else "@strip_" + word, STRIP, Vector3.ZERO, true)
		if word == &"thank_you":
			var wool := []
			for k in 18:
				wool.append(Vector3(0.245 + sin(k * 1.9) * 0.008, -0.11 - k * 0.005, 0.003 + cos(k * 1.7) * 0.004))
			m.tube("cable_yellow", wool, 0.003, 5)
		m.build(c.body, "Paper", {ink = lamp.ink(i, word)} if lamp else {})
		c.on_take = func() -> void:
			if lamp and not lamp.shows(c):
				return
			var notes := Phrases.notes(word)
			voice.global_position = c.global_position
			voice.play_notes(notes, Phrases.lengths(word))
	for i in 5:
		var clip := Mold.new()
		for s: float in [-0.2, 0.2]:
			clip.block("wood", Vector3(0.036, 0.065, 0.016), pegs.places[i] * Vector3(s, STRIP.y * 0.5 + 0.012, -0.008), 0.003)
		clip.build(self, "Clips")

func _furnish() -> void:
	Shell.prop(self, "table_long", Vector3(0.1, 0, -3.0), 0.0, true)
	Shell.prop(self, "tape_recorder", Vector3(0.55, 0.78, -2.95), 200.0)
	Shell.prop(self, "fork_box", Vector3(-0.75, 0.78, -3.05), 165.0)
	Shell.prop(self, "sketchbook", Vector3(-0.2, 0.78, -2.85), 12.0)
	Shell.prop(self, "mug", Vector3(0.1, 0.78, -3.2), 70.0)
	Shell.prop(self, "chair", Vector3(-0.35, 0, -2.2), 190.0, true)
	Shell.prop(self, "jars_shelf", Vector3(-1.9, 0.965, WALL + 0.18), 0.0)
	Shell.prop(self, "microscope", Vector3(1.85, 0.965, WALL + 0.18), 20.0)
	Shell.prop(self, "crate_wood_small", Vector3(3.3, 0, -5.45), 12.0, true)
	Shell.prop(self, "jar_glow", Vector3(3.25, 0.45, -5.45), 0.0)
	# She slept here more than once.
	Shell.prop(self, "vance_cot", Vector3(2.75, 0, -0.55), 90.0, true)
	Shell.prop(self, "vance_rug", Vector3(-0.2, 0.004, -1.75), 4.0, false, 1.5)
	Shell.prop(self, "pressed_plants", Vector3(-2.7, 1.95, -0.004), 180.0)
	Shell.prop(self, "photo_frame", Vector3(1.35, 0.97, WALL + 0.16), 8.0)
	# They would stand in the two ways round the sheet
	if not lamp:
		Shell.prop(self, "plant_pots", Vector3(-3.3, 0, -5.55), 10.0)
		Shell.prop(self, "cabinet", Vector3(-2.7, 0, -0.5), 180.0, true)
	Shell.prop(self, "poster_temple", Vector3(2.75, 1.85, -0.02), 180.0)
	var yellow := PuzzleLamp.new()
	yellow.name = "YellowLamp"
	yellow.position = Vector3(0.95, 0.785, -3.1)
	yellow.reach = 7.0
	add_child(yellow)
	for x: float in [-1.3, 1.3]:
		var s := Shell.light(self, Vector3(x, 3.6, -4.6), Color("ffe2bc"), 3.2, 4.5, false, "spot")
		s.angle = 44.0
		s.rotation_degrees.x = 32.0
	Shell.light(self, Vector3(2.0, 2.8, -2.8), Color("ffe2bc"), 1.5, 4.5)
	Shell.light(self, Vector3(-2.0, 2.8, -2.8), Color("ffe2bc"), 1.5, 4.5)

func _light() -> void:
	lamp._greeting = 60.0

func views() -> Array:
	if lamp:
		return [
			["dark", Vector3(1.6, 0, -0.7), 38.0, -4.0, ""],
			["switch", Vector3(1.9, 0, -3.0), -90.0, -12.0, ""],
			["blank", Vector3(-3.1, 0, -0.9), 20.0, -4.0, ""],
			["lit", Vector3(1.6, 0, -0.7), 38.0, -4.0, "_light", 1.0],
			["ink", Vector3(-3.0, 0, -0.75), 22.0, -4.0, ""],
			["near", Vector3(-2.75, 0, -3.0), 90.0, -4.0, ""],
			["far", Vector3(3.2, 0, -5.2), 85.0, -3.0, ""],
			["aside", Vector3(1.6, 0, -0.7), 38.0, -4.0, "solve", 3.0],
		]
	return [
		["cards", Vector3(0, 0, -4.35), 0.0, -2.0, ""],
		["line", Vector3(-2.3, 0, -3.0), 90.0, -2.0, ""],
		["log", Vector3(2.35, 0, -2.6), -90.0, 0.0, ""],
		["back", Vector3(-2.6, 0, -5.0), -150.0, -8.0, ""],
		["done", Vector3(0.0, 0, -4.35), 0.0, -2.0, "solve", 6.0],
	]
