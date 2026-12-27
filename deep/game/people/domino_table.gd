class_name DominoTable extends TableGame
# Dominoes with Mr Lamb across his desk. Origin on the table top, the player sits at -Z.
# Left and right pick a tile, or point at it; fire or jump plays it.

const LENGTH := 0.0515
const REACH := 0.215
const BEND := 0.037
const PAUSE := 1.1

@export var opponent := &"lamb"

var rules := DominoRules.new()

var _random := RandomNumberGenerator.new()
var _mine: Array[Node3D] = []
var _theirs: Array[Node3D] = []
var _pile: Array[Node3D] = []
var _laid: Array[Node3D] = []
var _picked := 0
var _ends_to_choose: Array = []
var _end := 0
var _wait := 0.0
var _marks: Array[MeshInstance3D] = []
var _box: Node3D
var _over := false
## Metres of the path used up at the left and right ends.
var _used := [0.0, 0.0]

func _ready() -> void:
	super()
	if verb == "Use":
		verb = "Play dominoes with Mr Lamb"
	if needs_flag == &"":
		needs_flag = &"keep_dominoes"
	extra_reach = 0.4
	_random.randomize()
	_box = KeepsakeModels.make(&"dominoes")
	_box.position = Vector3(-0.30, 0, 0.12)
	_box.rotation_degrees.y = 24
	add_child(_box)
	_box.visible = ready_to_use()
	for i in 2:
		var m := Build.part(self, Build.block(Vector3(0.056, 0.002, 0.032), 0.0008), Build.paint("ffc66a", 0.0, 0.5, 2.2))
		m.hide()
		_marks.append(m)

func _process(delta: float) -> void:
	super(delta)

func show_box() -> void:
	_box.show()

func _seat() -> Transform3D:
	var at := global_transform * Vector3(0, 0.47, -0.40)
	return Transform3D(Basis.IDENTITY, at).looking_at(global_transform * Vector3(0, -0.02, 0.015), Vector3.UP)

func _lens() -> float:
	return 47.0

func _opened() -> void:
	_new_game()
	# No stamping among the tiles
	var with := People.find(get_tree(), opponent)
	if with:
		with.pastime = "listen"

func _closed() -> void:
	var with := People.find(get_tree(), opponent)
	# Of two, the other one may have sent him to the measuring door meanwhile. That puts him back to work itself
	if with and with.position.distance_to(with.home) < 0.1:
		with.pastime = "work"
	_sweep()
	_box.show()

func _sweep() -> void:
	for list: Array[Node3D] in [_mine, _theirs, _pile, _laid]:
		for n in list:
			n.queue_free()
		list.clear()
	for m in _marks:
		m.hide()

func _new_game() -> void:
	_sweep()
	_over = false
	_ends_to_choose = []
	rules.deal(_random)
	_used = [0.0, 0.0]
	for tile: Array in rules.hands[0]:
		_mine.append(_tile(tile))
	for tile: Array in rules.hands[1]:
		_theirs.append(_tile(tile))
	for tile: Array in rules.yard:
		_pile.append(_tile(tile))
	for i in _pile.size():
		var at := Transform3D(Basis(Vector3.UP, i * 0.7).rotated(Vector3.RIGHT, PI), Vector3(0.265 + (i % 3) * 0.030, 0.009 + (i / 6) * 0.009, -0.045 + (i % 6) / 3 * 0.055))
		_pile[i].transform = at
	_picked = 0
	_arrange(true)
	HouseSound.play(&"domino_shuffle", self)
	_wait = PAUSE
	_prompt()

func _tile(tile: Array) -> Node3D:
	var d := KeepsakeModels.domino(tile[0], tile[1])
	add_child(d)
	return d

## Stand both hands up in rows.
func _arrange(at_once := false) -> void:
	for i in _mine.size():
		var x := (i - (_mine.size() - 1) * 0.5) * 0.031
		var up := 0.011 if i == _picked and rules.turn == 0 and not _over else 0.0
		# On end, leaning back, faces to the player.
		var stand := Basis(Vector3.RIGHT, deg_to_rad(-62)) * Basis(Vector3.UP, PI * 0.5)
		_move(_mine[i], Transform3D(stand, Vector3(-x, 0.021 + up, -0.205)), at_once)
	for i in _theirs.size():
		var x := (i - (_theirs.size() - 1) * 0.5) * 0.031
		_move(_theirs[i], Transform3D(Basis(Vector3.RIGHT, deg_to_rad(82)) * Basis(Vector3.UP, PI * 0.5), Vector3(x, 0.026, 0.205)), at_once)

func _move(node: Node3D, to: Transform3D, at_once := false, time := 0.18) -> void:
	if at_once:
		node.transform = to
		return
	node.create_tween().set_trans(Tween.TRANS_SINE).tween_property(node, "transform", to, time)

## A point `s` metres out along the winding line the tiles are laid on, and the way it runs there.
static func path(s: float) -> Array:
	var x := 0.0
	var z := 0.0
	var way := 1.0
	var left := s
	var run := REACH
	for row in 8:
		if left <= run:
			return [Vector2(x + way * left, z), Vector2(way, 0)]
		left -= run
		x += way * run
		var bend := PI * BEND
		if left <= bend:
			var a := left / BEND
			return [Vector2(x + way * sin(a) * BEND, z + (1.0 - cos(a)) * BEND), Vector2(way * cos(a), sin(a))]
		left -= bend
		z += BEND * 2.0
		way = -way
		run = REACH * 2.0
	return [Vector2(x, z), Vector2(way, 0)]

## Where the next tile goes at an end.
func _place_for(tile: Array, end: int) -> Transform3D:
	if rules.played.size() <= 1 and _laid.is_empty():
		return Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var double: bool = tile[0] == tile[1]
	var length := 0.0265 if double else LENGTH
	var spot := path(_used[end] + length * 0.5)
	# The player looks along +Z, so their right is -X.
	var side := -1.0 if end == DominoRules.RIGHT else 1.0
	var at: Vector2 = spot[0] * side
	var way: Vector2 = spot[1] * side
	var along := Vector3(way.x, 0, way.y)
	if double:
		along = along.cross(Vector3.UP)
	return Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3(at.x, 0, at.y))

func _lay(who: int, index: int, end: int) -> void:
	var node: Node3D = (_mine if who == 0 else _theirs)[index]
	var first := rules.chain.is_empty()
	if not rules.play(who, index, end):
		return
	(_mine if who == 0 else _theirs).remove_at(index)
	var oriented: Array = rules.played[-1][0]
	var to := _place_for(oriented, end)
	var length := 0.0265 if oriented[0] == oriented[1] and not first else LENGTH
	if first:
		_used = [LENGTH * 0.5, LENGTH * 0.5]
	else:
		_used[end] += length
	node.queue_free()
	var fresh := _tile(oriented)
	fresh.transform = node.transform
	_laid.append(fresh)
	_move(fresh, to, false, 0.28)
	HouseSound.play(&"domino", self)
	Settings.rumble(0.15, 0.0, 0.03)
	_picked = clampi(_picked, 0, maxi(_mine.size() - 1, 0))
	_arrange()
	_wait = PAUSE + randf() * 0.7
	_ends_to_choose = []
	if rules.winner >= 0:
		_finish()
	_prompt()

func _take(who: int) -> void:
	if not rules.draw(who):
		return
	var node: Node3D = _pile.pop_back()
	(_mine if who == 0 else _theirs).append(node)
	HouseSound.play(&"domino", self, -6.0, 1.2)
	if who == 0:
		_picked = _mine.size() - 1
	_arrange()

func _tick(delta: float) -> void:
	if not Controls.pad_active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_wait -= delta
	for m in _marks:
		m.visible = false
	if _over:
		if _wait <= 0.0 and yes():
			_new_game()
		return
	if rules.turn == 1:
		if _wait <= 0.0:
			_their_turn()
		return
	_our_turn()

func _their_turn() -> void:
	var move := rules.choose(1)
	if move:
		_lay(1, move[0], move[1])
	elif rules.yard:
		_take(1)
		_wait = 0.55
	else:
		rules.pass_turn(1)
		_wait = PAUSE
		if rules.winner >= 0:
			_finish()
		_prompt()

func _our_turn() -> void:
	if not rules.can_play(0):
		if yes() and _wait <= PAUSE - 0.2:
			if rules.yard:
				_take(0)
				_wait = 0.2
			else:
				rules.pass_turn(0)
				_wait = PAUSE
				if rules.winner >= 0:
					_finish()
			_prompt()
		return
	var step := sideways()
	if _ends_to_choose:
		if step:
			_end = 0 if step < 0 else 1
		elif not Controls.pad_active:
			var pointed := _nearest(_ends_to_choose.map(func(end: int) -> Vector3: return _place_for(rules.hands[0][_picked], end).origin), 160.0)
			if pointed >= 0:
				_end = pointed
		_show_ends()
		if yes():
			_lay(0, _picked, _ends_to_choose[_end])
		return
	if step:
		_picked = posmod(_picked + step, _mine.size())
		HouseSound.play(&"domino", self, -16.0, 1.5)
		_arrange()
	elif not Controls.pad_active and Input.get_last_mouse_velocity().length() > 1.0:
		var pointed := _nearest(_mine.map(func(n: Node3D) -> Vector3: return n.position), 70.0)
		if pointed >= 0 and pointed != _picked:
			_picked = pointed
			_arrange()
	var fits := rules.fits(rules.hands[0][_picked])
	for i in fits.size():
		_mark(i, fits[i], 0.4)
	if yes():
		if fits.is_empty():
			HouseSound.play(&"domino", self, -10.0, 0.7)
		elif fits.size() == 1 or rules.ends()[0] == rules.ends()[1] and rules.chain.size() == 1:
			_lay(0, _picked, fits[0])
		else:
			_ends_to_choose = fits
			_end = 1
			_prompt()

func _show_ends() -> void:
	for i in _ends_to_choose.size():
		_mark(i, _ends_to_choose[i], 1.0 if i == _end else 0.35)

func _mark(i: int, end: int, strength: float) -> void:
	var m := _marks[i]
	m.visible = true
	m.transform = _place_for(rules.hands[0][_picked], end).scaled_local(Vector3(strength, 1, strength))

## Which of some points in this node's space the mouse is nearest to on the screen, or -1.
func _nearest(points: Array, within: float) -> int:
	var mouse := get_viewport().get_mouse_position()
	var best := -1
	for i in points.size():
		var d := camera.unproject_position(to_global(points[i])).distance_to(mouse)
		if d < within:
			within = d
			best = i
	return best

func _finish() -> void:
	_over = true
	_wait = 0.8
	for i in _theirs.size():
		_move(_theirs[i], Transform3D(Basis.IDENTITY, Vector3((i - (_theirs.size() - 1) * 0.5) * 0.056, 0, 0.2)), false, 0.4)
	match rules.winner:
		0:
			var wins := maxi(Scores.best(&"dominoes"), 0) + 1
			Scores.post(&"dominoes", wins)
			say("You win by %d.  Total wins: %d" % [rules.points, wins], Look.AMBER)
			Sfx.play(&"ui_accept")
		1: say("Mr Lamb's, by %d. He has written it down." % rules.points)
		2: say("A draw. There is a form for that.")
	var lamb := People.find(get_tree(), opponent)
	if lamb and rules.winner == 0:
		lamb.nod()

func _prompt() -> void:
	if _over:
		hint.set_text("{fire} Another      {interact} Leave", 22)
		return
	if rules.turn == 1:
		say("Mr Lamb is thinking", Look.DIM)
		hint.set_text("{interact} Leave", 22)
	elif not rules.can_play(0):
		say("Nothing fits")
		hint.set_text(("{fire} Draw one" if rules.yard else "{fire} Pass") + "      {interact} Leave", 22)
	elif _ends_to_choose:
		say("Which end?")
		hint.set_text("{move_left} {move_right} Choose end      {fire} Lay it      {interact} Leave", 22)
	else:
		say("Your turn", Look.DIM)
		hint.set_text("{move_left} {move_right} Choose      {fire} Lay it      {interact} Leave", 22)
