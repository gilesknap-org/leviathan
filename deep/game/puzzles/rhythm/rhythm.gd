class_name RhythmPuzzle extends QuietPuzzle
# A knot of nerves, shaking. It patters four beats at a time, much too fast, and shows them as beads of light on a thread.
# In front of it is a tight skin like a drum, and under its thread there is another for whoever answers.
# Copy it and it only agrees with you that things are bad. Answer a little slower and it comes with you. Much slower, and it
# does not know that you mean it. Nothing here can be spoiled: at worst it is as frightened as when you came in.

const BEATS := 4
## Seconds between its beats at first, and when it is well.
const FRIGHT := 0.26
const CALM := 0.95
## An answer is a comfort between these, as a share of its own pace. It comes no further than FOLLOW at once.
const SAME := 1.08
const LOST := 2.0
## The same for two while it is still very quick: a tap that has to come from the other side of the room is a slow one.
const LOST_TWO := 3.0
const FOLLOW := 1.45
## Metres of thread for a second.
const THREAD := 1.32
const LEFT := -2.0
const HERS := Color("b9a2ff")
const YOURS := Color("ffb45a")
const WELL := Color("ffc48a")

## With two: a skin on either side of the knot, too far apart for one, and it calls from side to side. It wants its answer the same
## way, one tap from each in turn, beginning where it began. After every answer it begins on the other side.
const ASIDE := 4.0
const SIDES := -4.3
## Seconds for whoever has the next tap, however fast it is itself.
const TURN := 1.15

## Two on one machine, for tests.
static var for_two := false

var spacing := FRIGHT
var answering := false
## Only with two. `one`, by the host's word: the skin in the middle for a single pair of hands. Which side it begins on.
var pair := false
var one := false
var first := 0

var _taps: Array[float] = []
var _clock := 0.0
var _next := 0.6
var _beat := 0
var _pattering := false
var _quiet := 0.0
var _shake := 0.0
var _slow := 0.0
var _drum: KeyPiece
var _sides: Array[KeyPiece] = []
var _side_lights: Array[LightFixture] = []
var _stem := Node3D.new()
## Which skin each tap was on.
var _from: Array[int] = []
var _alone := 0.0
var _sunk := 1.0
var _flash := [0.0, 0.0]
var _knot := Node3D.new()
var _lobes: Array[MeshInstance3D] = []
var _nerve: StandardMaterial3D
var _threads: StandardMaterial3D
var _core: LightFixture
var _around: Array[LightFixture] = []
var _her_beads: Array[MeshInstance3D] = []
var _your_beads: Array[MeshInstance3D] = []
var _buds: Array[Node3D] = []
var _cradle := Node3D.new()

# ---- the talk ----------------------------------------------------------

## What an answer with this spacing does to it.
static func answer_to(hers: float, yours: float, lost := LOST) -> float:
	if yours >= hers * lost:
		return hers
	if yours < hers * SAME:
		return clampf(yours, FRIGHT, hers)
	return minf(yours, hers * FOLLOW)

static func calm_of(gap: float) -> float:
	return clampf(log(gap / FRIGHT) / log(CALM / FRIGHT), 0.0, 1.0)

func _process(delta: float) -> void:
	_clock += delta
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	_slow = lerpf(_slow, calm_of(spacing) if not is_solved else 1.0, 1.0 - exp(-1.4 * delta))
	_live(delta)
	if pair:
		_mind_two(delta)
	if is_solved:
		_breathe()
		return
	if answering:
		_quiet += delta
		if _quiet > _patience():
			_judge()
		return
	if pair and Coop.guest and not _pattering:
		return                                   # it calls when the host says: both hear the same
	if not occupied() and not helping and not hands_off:
		# No one to hear: it shivers, but does not call.
		return
	_next -= delta
	if _next > 0.0:
		return
	if not _pattering:
		_begin()
		if pair:
			Coop.tell(self, &"calls", [first, spacing])
	_patter(_beat)
	_beat += 1
	if _beat >= BEATS:
		_pattering = false
		_next = spacing * 2.0 + 1.9
	else:
		_next += spacing

func _begin() -> void:
	_pattering = true
	_beat = 0
	_clear(_her_beads)

func _lost() -> float:
	return lerpf(LOST_TWO, LOST, calm_of(spacing)) if in_turn() else LOST

## Long enough for the slowest answer it would understand, and a little for thought.
func _patience() -> float:
	return maxf(spacing * _lost() * 1.15, TURN if in_turn() else 0.75)

# ---- for two -----------------------------------------------------------

## It has to be answered from both sides.
func in_turn() -> bool:
	return pair and not one and not is_solved

func _mind_two(delta: float) -> void:
	if not Coop.guest:
		var here := Coop.together() and Coop.paired or for_two
		_alone = 0.0 if here or Game.is_busy() else _alone + delta
		one = not here and (one or _alone >= CoopTale.ALONE) or helping
	var middle := one or is_solved
	_drum.enabled = middle
	for i in 2:
		_sides[i].enabled = in_turn()
		_flash[i] = move_toward(_flash[i], 0.0, delta * 2.4)
		_side_lights[i].base_energy = 0.35 + 2.2 * float(_flash[i])
	# The one in the middle draws itself in as long as nobody needs it
	_sunk = move_toward(_sunk, 0.0 if middle else 1.0, delta * 0.8)
	_stem.position.y = -1.3 * smoothstep(0.0, 1.0, _sunk)
	_drum.position.y = 0.94 + _stem.position.y
	_drum.visible = _sunk < 0.98
	_stem.visible = _drum.visible

## Two taps from one side, or begun on the wrong one: it starts, and forgets what it had heard.
func _flinch() -> void:
	answering = false
	_taps.clear()
	_from.clear()
	_clear(_your_beads)
	_shake = 1.0
	_next = 1.1
	for i in 2:
		PuzzleSound.play(&"nerve", _knot.global_position, -5.0, 1.75 + 0.2 * i, 6.0)

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"calls":
		if Coop.guest and value is Array and value.size() == 2:
			first = int(value[0]) % 2
			spacing = clampf(float(value[1]), FRIGHT, CALM * FOLLOW)
			if not answering:
				_begin()
				_next = 0.0
	elif what == &"flinch":
		_flinch()
	elif what == &"slips":
		_slip()
	elif what == &"comes":
		if Coop.guest:
			_comfort()
	else:
		super(what, value)

## Tests drive it without a player in the room.
var hands_off := false

func _patter(i: int) -> void:
	_shake = 1.0
	PuzzleSound.play(&"nerve", _knot.global_position, -2.0, lerpf(1.25, 0.8, calm_of(spacing)), 6.0)
	_show_bead(_her_beads[i], i * spacing, HERS)
	if in_turn():
		var side := (first + i) % 2
		_flash[side] = 1.0
		PuzzleSound.play(&"nerve", _sides[side].global_position, -3.0, 1.0 + 0.12 * side, 5.0)

func _tap(skin: KeyPiece) -> void:
	PuzzleSound.play(&"nerve", skin.global_position, 0.0, 0.62 + 0.07 * maxi(_sides.find(skin), 0), 5.0)
	if is_solved:
		return
	var side := _sides.find(skin)
	if side >= 0:
		_flash[side] = 0.7
	if not answering:
		answering = true
		_pattering = false
		_taps.clear()
		_from.clear()
		_clear(_your_beads)
	if side >= 0 and _taps.size() < BEATS and side != (first + _taps.size()) % 2:
		if not Coop.guest:
			Coop.tell(self, &"flinch")
		return
	if _taps.size() < BEATS:
		_taps.append(_clock)
		_from.append(side)
		_show_bead(_your_beads[_taps.size() - 1], _clock - _taps[0], YOURS)
	_quiet = 0.0
	if _taps.size() == BEATS:
		# It knows how many there are.
		_quiet = _patience() - 0.5

func _judge() -> void:
	answering = false
	_next = 0.7
	# Between two it is the going to and fro that counts, so it wants all four
	if pair and Coop.guest:
		return
	if _taps.size() < (BEATS if in_turn() else 3):
		_slip_off()
		return
	var yours := (_taps[-1] - _taps[0]) / (_taps.size() - 1)
	var before := spacing
	var lost := _lost()
	spacing = snappedf(answer_to(spacing, yours, lost), 0.001)
	if yours >= before * lost:
		_slip_off()
	if spacing > before * 1.01:
		_comfort()
		if pair:
			first = 1 - first
			Coop.tell(self, &"comes")
	changed.emit()
	check()

## Much too slow: it did not know that this was an answer. The beads lose hold of the thread and sink, one after the other, and
## the notes sink with them.
func _slip_off() -> void:
	if _taps.is_empty():
		return
	if pair:
		Coop.tell(self, &"slips")
	else:
		_slip()

func _slip() -> void:
	_next = maxf(_next, 1.6)
	for i in _taps.size():
		var bead := _your_beads[i]
		for t in bead.get_meta(&"tweens", []):
			(t as Tween).kill()
		var paint: StandardMaterial3D = bead.material_override
		var tween := bead.create_tween()
		tween.tween_interval(i * 0.2)
		tween.tween_callback(func() -> void: PuzzleSound.play(&"nerve", bead.global_position, -4.0, 0.6 - 0.07 * i, 5.0))
		tween.tween_property(bead, "position:y", bead.position.y - 1.1, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(paint, "albedo_color:a", 0.0, 0.9)
		bead.set_meta(&"tweens", [tween])

## It has come a little way with whoever answered.
func _comfort() -> void:
	PuzzleSound.play(&"nerve_calm", _knot.global_position, -6.0 + 4.0 * calm_of(spacing), lerpf(1.2, 1.0, calm_of(spacing)), 8.0)

func _is_right() -> bool:
	return spacing >= CALM

func next_move() -> Array:
	return [] if answering and _taps.size() >= BEATS else [_drum, 0]

## What Tully does, and the tests: tap four times, a third slower than it does.
func make_move(_move: Array) -> void:
	hands_off = true
	while _pattering and is_inside_tree():
		await get_tree().process_frame
	PuzzleSound.play(&"servo", _drum.global_position, -10.0)
	var gap := spacing * 1.38
	for i in BEATS:
		_drum.press()
		if i < BEATS - 1:
			await get_tree().create_timer(gap, false).timeout
	while answering and is_inside_tree():
		await get_tree().process_frame
	await get_tree().create_timer(0.5, false).timeout
	hands_off = false

## For the tests' hand: how long it waits between two taps.
func rest_after() -> float:
	return spacing * 1.38 - 7.0 / 60.0 if _taps.size() < BEATS else 0.0

func _until_still() -> void:
	while answering and _taps.size() >= BEATS and is_inside_tree():
		await get_tree().process_frame

func _hint_branch() -> String:
	if in_turn():
		return "_d"
	return "_b" if calm_of(spacing) > 0.2 else ""

func _more() -> Dictionary:
	return {spacing = spacing, one = one, first = first, helping = helping} if pair and Coop.active else {spacing = spacing}

func _more_back(data: Dictionary) -> void:
	spacing = clampf(float(data.get("spacing", FRIGHT)), FRIGHT, CALM * FOLLOW)
	if pair:
		first = int(data.get("first", 0)) % 2
		if Coop.guest:
			one = bool(data.get("one", false))
			helping = bool(data.get("helping", false))
	answering = false
	_taps.clear()

func _celebrate(now: bool) -> void:
	if now:
		_slow = 1.0
		_beat = 99
		_open(true)
		return
	await get_tree().create_timer(0.9, false).timeout
	# Slower than you, for the first time.
	_clear(_her_beads)
	for i in BEATS:
		if not is_inside_tree():
			return
		_shake = 0.5
		PuzzleSound.play(&"nerve", _knot.global_position, -3.0, 0.7, 7.0)
		if i < 3:
			_show_bead(_her_beads[i], i * 1.3, WELL)
		await get_tree().create_timer(1.3, false).timeout
	PuzzleSound.play(&"nerve_calm", _knot.global_position, 0.0, 1.0, 12.0)
	_open(false)

# ---- being seen --------------------------------------------------------

func _clear(beads: Array[MeshInstance3D]) -> void:
	for b in beads:
		var paint: StandardMaterial3D = b.material_override
		var tween := b.create_tween()
		tween.tween_property(paint, "albedo_color:a", 0.0, 0.25)
		b.set_meta(&"tweens", b.get_meta(&"tweens", []) + [tween])

func _show_bead(bead: MeshInstance3D, after: float, tone: Color) -> void:
	var x := minf(LEFT + after * THREAD, -LEFT + 0.6)
	bead.position = _on_thread(x, bead.get_meta(&"line"))
	var paint: StandardMaterial3D = bead.material_override
	for t in bead.get_meta(&"tweens", []):
		(t as Tween).kill()
	paint.albedo_color = Color(tone, 1.0)
	var tween := bead.create_tween()
	tween.tween_property(bead, "scale", Vector3.ONE, 0.4).from(Vector3.ONE * 2.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	bead.set_meta(&"tweens", [tween])

## Two threads, one under the other, hanging a little.
static func _on_thread(x: float, line: int) -> Vector3:
	return Vector3(x, 2.12 - line * 0.34 + 0.018 * x * x, -5.6 + 0.02 * x * x)

func _live(_delta: float) -> void:
	var t := _clock
	var fear := 1.0 - _slow
	for i in _lobes.size():
		var lobe := _lobes[i]
		var slow := sin(t * lerpf(2.6, 0.7, _slow) + i * 0.8)
		var fast := sin(t * 41.0 + i * 2.1) * (0.012 + 0.03 * _shake) * fear
		lobe.scale = Vector3.ONE * (1.0 + 0.035 * slow + 0.10 * _shake + fast) * (lerpf(0.86, 1.08, _slow))
	_knot.rotation.z = 0.012 * sin(t * 37.0) * fear
	var tone := HERS.lerp(WELL, _slow)
	_nerve.emission = tone
	_nerve.emission_energy_multiplier = 0.35 + 1.5 * _shake * lerpf(1.0, 0.5, _slow) + 0.6 * _slow
	_threads.emission = tone
	_threads.emission_energy_multiplier = 0.5 + 0.8 * _shake + 0.5 * _slow
	_core.color = tone
	_core.base_energy = 1.4 + 2.6 * _shake * lerpf(1.0, 0.4, _slow) + 1.6 * _slow
	for i in _around.size():
		# Calm spreads outward from the middle.
		var near := clampf(_slow * 1.8 - i * 0.2, 0.0, 1.0)
		_around[i].color = Color("6b5fae").lerp(Color("ffb888"), near)
		_around[i].base_energy = lerpf(0.7, 1.7, near)

## Well again: everything goes up and down once in four and a half seconds.
func _breathe() -> void:
	var s := 0.5 + 0.5 * sin(_clock * TAU / 4.5)
	_shake = s * 0.22
	# The floor moves a little under it, as it always used to.
	_cradle.rotation.z = lerpf(_cradle.rotation.z, 0.11 * sin(_clock * TAU / 4.5), 0.02)
	_cradle.position.x = 1.75 - _cradle.rotation.z * 0.5

func _open(now: bool) -> void:
	for i in _buds.size():
		var bud := _buds[i]
		if now:
			bud.scale = Vector3.ONE
			continue
		var tween := create_tween()
		tween.tween_interval(i * 0.22)
		tween.tween_callback(func() -> void: PuzzleSound.play(&"bloom", bud.global_position, -10.0, 1.0 + 0.06 * (i % 5), 5.0))
		tween.tween_property(bud, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---- the place ---------------------------------------------------------

func _build() -> void:
	play_on = true
	var m := Mold.new()
	m.grime = 0.0
	Shell.floor_of(m, size, {floor = "mat_flesh_healthy", surface = &"flesh"})
	m.build(self, "Floor")
	var c := Mold.new()
	c.grime = 0.0
	Shell.cave(c, size, "mat_flesh_healthy", 0.3, 21, false, 0.36)
	c.solid_faces("mat_flesh_healthy", &"flesh")
	c.build(self, "Shell")
	_ribs()
	_make_knot()
	_make_threads()
	pair = Coop.active and Coop.paired or for_two
	_make_drum()
	if pair:
		for i in 2:
			_make_side(i)
	_dress()

func _ribs() -> void:
	var m := Mold.new()
	m.grime = 0.05
	for i in 5:
		var z := -1.3 - i * 1.95
		var line := []
		for j in 25:
			var a := PI * j / 24.0
			line.append(Vector3(cos(a) * 5.85, 0.0 + pow(sin(a), 0.75) * 6.75, z + 0.25 * sin(a)))
		var thick := []
		for j in 25:
			thick.append(lerpf(0.2, 0.09, sin(PI * j / 24.0)))
		m.tube("mat_cartilage", line, thick, 9)
	Shell.door_frame(m, "mat_cartilage")
	m.build(self, "Ribs")

func _make_knot() -> void:
	_knot.name = "Knot"
	_knot.position = Vector3(0, 2.95, -7.9)
	add_child(_knot)
	_nerve = StandardMaterial3D.new()
	_nerve.albedo_color = Color("d9bfcf")
	_nerve.roughness = 0.32
	_nerve.metallic_specular = 0.7
	_nerve.rim_enabled = true
	_nerve.rim = 0.7
	_nerve.emission_enabled = true
	_nerve.emission = HERS
	_threads = _nerve.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	# Lobes packed about a middle, as a walnut is, by the golden angle.
	for i in 17:
		var y := 1.0 - 2.0 * (i + 0.5) / 17.0
		var a := i * 2.39996
		var out := Vector3(cos(a) * sqrt(1.0 - y * y), y * 0.82, sin(a) * sqrt(1.0 - y * y))
		var lobe := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = rng.randf_range(0.27, 0.38)
		ball.height = ball.radius * 1.9
		ball.radial_segments = 20
		ball.rings = 12
		ball.material = _nerve
		lobe.mesh = ball
		lobe.position = out * 0.5
		_knot.add_child(lobe)
		_lobes.append(lobe)
	var m := Mold.new()
	m.grime = 0.0
	# Nerves run from it to every wall.
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf_range(-0.1, 0.1)
		var up := rng.randf_range(-0.25, 0.8)
		var way := Vector3(cos(a), up, sin(a) * 0.7)
		var end := Vector3(cos(a) * 5.9, clampf(up * 6.0, -2.8, 3.7), sin(a) * (1.95 if sin(a) < 0.0 else 6.6))
		var middle := way.normalized() * 1.9 + Vector3(0, rng.randf_range(-0.9, -0.1), 0)
		if absf(end.x) < 2.2 and end.z > 3.0:
			end.y = maxf(end.y, 2.4)
			middle.y += 1.3
		# All the way into the wall.
		var wall := Shell.cave_wall(size, a, clampf(_knot.position.y + end.y, 0.4, size.y * 0.93))
		end = wall + Vector3(cos(a), 0.1, sin(a)) * 0.3 - _knot.position
		m.tube("", Mold.curve([way.normalized() * 0.4, middle, end.lerp(middle, 0.35) + Vector3(0, -0.2, 0), end], 7), _taper(22, 0.05, 0.022), 7, false)
	m.build(_knot, "Nerves", {"": _threads})
	_core = Shell.light(_knot, Vector3(0, 0.1, 1.1), HERS, 2.0, 8.0, true)
	for p: Vector3 in [Vector3(-2.6, 1.2, -7.6), Vector3(2.6, 1.2, -7.6), Vector3(-4.3, 2.4, -4.8), Vector3(4.3, 2.4, -4.8), Vector3(-3.2, 4.8, -2.4), Vector3(3.2, 4.8, -2.4)]:
		_around.append(Shell.light(self, p, HERS, 1.0, 5.5))

static func _taper(n: int, from: float, to: float) -> Array:
	var out := []
	for i in n:
		out.append(lerpf(from, to, float(i) / (n - 1)))
	return out

func _make_threads() -> void:
	var m := Mold.new()
	m.grime = 0.0
	for line in 2:
		var points := []
		for i in 33:
			points.append(_on_thread(lerpf(-2.95, 2.95, i / 32.0), line))
		m.tube("", points, 0.011, 6)
	m.build(self, "Threads", {"": _threads})
	# Two posts of gristle hold them.
	var p := Mold.new()
	for s: float in [-1.0, 1.0]:
		p.tube("mat_cartilage", Mold.curve([Vector3(s * 3.35, -0.1, -5.9), Vector3(s * 3.2, 1.1, -5.6), Vector3(s * 2.95, 2.1, -5.42), Vector3(s * 3.0, 2.7, -5.5)], 6), _taper(19, 0.12, 0.05), 9)
		p.solid_box(Vector3(0.3, 2.4, 0.3), Vector3(s * 3.2, 1.2, -5.6), &"flesh")
	p.build(self, "Posts")
	for line in 2:
		for i in BEATS:
			var bead := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.075
			ball.height = 0.15
			bead.mesh = ball
			var paint := PuzzleLook.veil(Color(HERS if line == 0 else YOURS, 0.0), true)
			paint.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			bead.material_override = paint
			bead.set_meta(&"line", line)
			bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(bead)
			(_her_beads if line == 0 else _your_beads).append(bead)
			bead.position = _on_thread(LEFT, line)

func _make_drum() -> void:
	_drum = KeyPiece.new()
	_drum.verb = "Tap the skin"
	_drum.tick_sound = &""
	_drum.give = Vector3(0, -0.035, 0)
	_drum.extra_reach = 0.6
	_drum.box = AABB(Vector3(-0.36, -0.08, -0.36), Vector3(0.72, 0.2, 0.72))
	add_piece(_drum, "Drum", Vector3(0, 0.94, -4.55))
	_drum.rotation_degrees.x = 14.0
	var skin := Mold.new()
	skin.grime = 0.0
	skin.lathe("mat_membrane", [Vector2(0.37, -0.03), Vector2(0.36, 0.01), Vector2(0.25, 0.028), Vector2(0.1, 0.035), Vector2(0, 0.036)], Vector3.ZERO, 32, 80.0)
	skin.build(_drum.body, "Skin")
	_drum.pressed.connect(_tap)
	var m := Mold.new()
	m.lathe("mat_cartilage", [Vector2(0.52, 0), Vector2(0.36, 0.12), Vector2(0.22, 0.4), Vector2(0.24, 0.62), Vector2(0.38, 0.84), Vector2(0.43, 0.92), Vector2(0.40, 0.97), Vector2(0.36, 0.93)], Mold.turned(Vector3(0, -0.04, -4.55), 0, 3), 28, 80.0)
	m.solid_drum(0.36, 0.95, Vector3(0, 0, -4.55), &"flesh")
	_stem.name = "Stalk"
	add_child(_stem)
	m.build(_stem, "Stem")

## Its fellow on either side: 0 left, 1 right. The same skin, on a stalk that leans in towards the knot.
func _make_side(i: int) -> void:
	var at := Vector3(ASIDE * (1.0 if i else -1.0), 0.94, SIDES)
	var skin := KeyPiece.new()
	skin.verb = "Tap the skin"
	skin.tick_sound = &""
	skin.give = Vector3(0, -0.035, 0)
	skin.extra_reach = 0.6
	skin.box = AABB(Vector3(-0.36, -0.08, -0.36), Vector3(0.72, 0.2, 0.72))
	add_piece(skin, "Side%d" % i, at)
	skin.rotation_degrees.x = 14.0
	var top := Mold.new()
	top.grime = 0.0
	top.lathe("mat_membrane", [Vector2(0.37, -0.03), Vector2(0.36, 0.01), Vector2(0.25, 0.028), Vector2(0.1, 0.035), Vector2(0, 0.036)], Vector3.ZERO, 32, 80.0)
	top.build(skin.body, "Skin")
	skin.pressed.connect(_tap)
	_sides.append(skin)
	var m := Mold.new()
	m.lathe("mat_cartilage", [Vector2(0.52, 0), Vector2(0.36, 0.12), Vector2(0.22, 0.4), Vector2(0.24, 0.62), Vector2(0.38, 0.84), Vector2(0.43, 0.92), Vector2(0.40, 0.97), Vector2(0.36, 0.93)], Mold.turned(Vector3(at.x, -0.04, at.z), 0, 3), 28, 80.0)
	m.solid_drum(0.36, 0.95, Vector3(at.x, 0, at.z), &"flesh")
	m.build(self, "SideStem%d" % i)
	_side_lights.append(Shell.light(self, at + Vector3(0, 0.55, -0.2), HERS, 0.35, 3.4))

func _dress() -> void:
	# Buds along the foot of the wall, shut until it is well.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 16:
		var s := -1.0 if i % 2 else 1.0
		var at := Vector3(s * rng.randf_range(3.5, 5.2), 0, -1.6 - 7.4 * (i / 15.0))
		var bud := Node3D.new()
		if pair and Vector2(at.x - s * ASIDE, at.z - SIDES).length() < 0.8:
			at.z -= 0.95
		bud.position = at
		bud.rotation.y = rng.randf() * TAU
		bud.scale = Vector3(0.35, 0.5, 0.35)
		add_child(bud)
		var m := Mold.new()
		m.grime = 0.0
		var tall := rng.randf_range(0.25, 0.75)
		m.tube("fungus_stem", [Vector3.ZERO, Vector3(0.04, tall * 0.5, 0), Vector3(0, tall, 0)], [0.025, 0.014, 0.018], 7)
		for k in 6:
			var turn := Basis(Vector3.UP, TAU * k / 6.0)
			var petal := []
			for j in 6:
				var u := j / 5.0
				petal.append(turn * Vector3(0.02 + 0.17 * u, tall + 0.09 * sin(u * 2.2), 0))
			m.tube("fungus_cap", petal, [0.012, 0.035, 0.045, 0.04, 0.026, 0.006], 7)
		m.build(bud, "Bud")
		var heart := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.035
		ball.height = 0.07
		ball.material = PuzzleLook.glow(WELL, 3.0)
		heart.mesh = ball
		heart.position.y = tall + 0.03
		bud.add_child(heart)
		_buds.append(bud)
	# The settlers sat here, long before anyone, on a stone worn hollow; and brought a cradle, which says it all.
	# With two they sat nearer the way in, or it would all stand between the one skin and the other.
	var by := Vector3(1.4, 0, 2.3) if pair else Vector3.ZERO
	var m := Mold.new()
	m.grime = 0.1
	m.block("~old_stone", Vector3(1.15, 0.42, 0.55), Mold.turned(Vector3(2.75, 0.21, -4.0) + by, -38), 0.1, true, &"stone")
	m.lathe("~old_stone", [Vector2(0.24, 0.0), Vector2(0.2, 0.025), Vector2(0, 0.012)], Mold.turned(Vector3(2.75, 0.415, -4.0) + by, -38), 20)
	# A slab with four rows of notches: close together, then further and further apart.
	var slab := Mold.turned(Vector3(-2.75, 0.78, -4.95), 28, -12)
	m.block("~old_stone", Vector3(1.25, 1.6, 0.2), slab, 0.07, true, &"stone")
	for row in 4:
		var gap := 0.1 * pow(1.42, row)
		for i in 4:
			m.block("window_dark", Vector3(0.026, 0.15, 0.012), slab * Transform3D(Basis(Vector3.BACK, 0.08 * sin(i * 5.0 + row)), Vector3(-0.45 + i * gap, 0.52 - row * 0.32, 0.1)), 0.004)
	m.build(self, "Settlers")
	_cradle.name = "Cradle"
	_cradle.position = Vector3(1.75, 0.0, -3.15) + by
	_cradle.rotation.y = 0.5
	add_child(_cradle)
	var c := Mold.new()
	c.grime = 0.15
	for s: float in [-1.0, 1.0]:
		var rocker := []
		for i in 13:
			var a := lerpf(-0.62, 0.62, i / 12.0)
			rocker.append(Vector3(sin(a) * 0.55, 0.57 - cos(a) * 0.55, s * 0.3))
		c.tube("wood_dark", rocker, 0.021, 7)
		c.block("wood", Vector3(0.36, 0.3, 0.025), Vector3(0, 0.27, s * 0.38), 0.01)
		for x: float in [-0.15, 0.15]:
			c.block("wood_dark", Vector3(0.03, 0.13, 0.1), Vector3(x, 0.095, s * 0.34), 0.004)
		c.lathe("wood", [Vector2(0.02, 0), Vector2(0.035, 0.03), Vector2(0, 0.06)], Vector3(0, 0.42, s * 0.38), 12)
		c.block("wood", Vector3(0.022, 0.26, 0.78), Mold.turned(Vector3(s * 0.21, 0.27, 0), 0, 0, -s * 14.0), 0.008)
	c.block("wood", Vector3(0.36, 0.02, 0.76), Vector3(0, 0.14, 0), 0.005)
	c.block("fabric_blanket", Vector3(0.34, 0.09, 0.66), Vector3(0, 0.2, 0.02), 0.04)
	c.block("fabric_white", Vector3(0.24, 0.07, 0.16), Vector3(0, 0.27, -0.26), 0.03)
	c.build(_cradle, "Wood")
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(2.45, 0.42, -4.24) + by
	add_child(lamp)

func stand_for(_p: PuzzlePiece) -> Vector3:
	return Vector3(0, 0, -3.55)

func views() -> Array:
	if pair:
		return [
			["two", Vector3(0, 0, -0.9), 0.0, 4.0, "four", 1.4],
			["left", Vector3(-ASIDE, 0, SIDES + 1.0), -25.0, 2.0, ""],
			["across", Vector3(-ASIDE, 0, SIDES + 1.0), -80.0, -4.0, ""],
			["right", Vector3(ASIDE, 0, SIDES + 1.0), 25.0, 2.0, ""],
			["right_down", Vector3(ASIDE - 0.2, 0, SIDES + 1.1), 0.0, -25.0, ""],
		]
	return [
		["knot", Vector3(0, 0, -3.2), 0.0, 6.0, "four", 1.4],
		["cradle", Vector3(0.2, 0, -2.0), -52.0, -18.0, ""],
		["slab", Vector3(-1.4, 0, -3.0), 32.0, -14.0, ""],
		["back", Vector3(-2.4, 0, -7.6), 160.0, 4.0, ""],
		["well", Vector3(0, 0, -1.8), 0.0, 6.0, "solve", 9.0],
	]

func four() -> void:
	hands_off = true
	spacing = 0.4
	for i in BEATS:
		_show_bead(_her_beads[i], i * 0.4, HERS)
		_show_bead(_your_beads[i], i * 0.55, YOURS)

## Any answers at all, quick, slow, broken off: it is always there to be calmed, and it always can be.
func fuzz(rng: RandomNumberGenerator, moves: int) -> Array[String]:
	var bad: Array[String] = []
	for i in moves * 20:
		var hers := rng.randf_range(FRIGHT, CALM)
		var next := answer_to(hers, rng.randf_range(0.02, 4.0))
		if next < FRIGHT or next > CALM * FOLLOW:
			bad.append("left the scale: %.2f to %.2f" % [hers, next])
	var most := 0
	for i in 200:
		var s := lerpf(FRIGHT, CALM, i / 200.0)
		var n := 0
		while s < CALM and n < 30:
			s = answer_to(s, s * 1.2)
			n += 1
		most = maxi(most, n)
	if most >= 30:
		bad.append("answers a fifth slower do not calm it")
	print("     rhythm: at most %d answers, each a fifth slower" % most)
	for i in 60:
		_drum.press()
		await get_tree().create_timer(rng.randf_range(0.02, 1.8)).timeout
		if is_solved:
			break
	if not is_solved:
		solve()
	for i in 6000:
		if is_solved:
			return bad
		await get_tree().process_frame
	bad.append("not calmed after random answers: %s" % [save_state()])
	return bad
