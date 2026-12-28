class_name QuietPuzzle extends Node3D
# Root of every quiet puzzle: a safe room with one idea in it. Origin at the middle of its door, on the floor, -Z leads in.
#
# A puzzle overrides:
#   _build()                    make the room; add_piece() everything that moves
#   _refresh(now)               work out and show what the pieces now do
#   _is_right() -> bool         whether that is the answer
#   next_move() -> Array        [piece, place] of one good move from here, from any state; [] when none is needed.
#                               Tully follows it, and the tests use it to prove that nothing can jam.
#   _celebrate(now)             the world's answer; `now` when a save is being loaded
#   _more() / _more_back(d)     state that is not a piece's place
# Everything about it is in save_state(), which is also what keeps two players' rooms alike. Each player's own hand moves the
# pieces on their own machine at once; the host is told, does the same, and decides when it is solved.

signal solved
## Any piece came to rest somewhere new.
signal changed
signal hinted(step: int)

@export var puzzle_id := &""
## Clear space inside: width, height, depth.
@export var size := Vector3(6, 4, 6)
## Music while inside. The room is quiet; only its own sounds are close.
@export var music := &"silence"

const TEXT := "res://puzzles/text.json"

var is_solved := false
## Hint steps already given, 0 to 3; 4 once Tully has offered.
var hints := 0
var pieces: Array[PuzzlePiece] = []
var aimed: PuzzlePiece
## Set while Tully is doing it.
var helping := false
## Pieces keep working after the answer is found.
var play_on := false

static var _words := {}
var _by_name := {}
var _inside: Array[Player] = []
var _loading := false
var _age := 0.0
var _music_was := &""
## Guest: piece -> when its own hand last moved it.
var _moved_at := {}
var _lamp_was := true
## Seconds the weapons stay up, because something hunts within sight.
var _danger := 0.0
var _resting := false
var _look_wait := 0.0

func _ready() -> void:
	add_to_group(&"persistent")
	add_to_group(&"quiet_puzzle")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var area := TriggerVolume.new()
	area.name = "Inside"
	area.size = size + Vector3(0, 0, 0.2)
	area.position = Vector3(0, size.y * 0.5, -size.z * 0.5)
	area.add_to_group(&"coop_local")
	area.player_entered.connect(_enter)
	area.player_left.connect(_leave)
	_loading = true
	_build()
	RestPaint.hold(self)
	add_child(area)
	_refresh(true)
	_loading = false

# ---- pieces ------------------------------------------------------------

## Names are save keys: keep them.
func add_piece(piece: PuzzlePiece, title: String, at: Vector3, parent: Node3D = self) -> PuzzlePiece:
	piece.name = title
	piece.puzzle = self
	piece.position = at
	piece.add_to_group(&"coop_local")
	parent.add_child(piece)
	pieces.append(piece)
	_by_name[title] = piece
	piece.moved.connect(_on_moved)
	return piece

func piece(title: String) -> PuzzlePiece:
	return _by_name.get(title)

func at(title: String) -> int:
	return (_by_name[title] as PuzzlePiece).value

func _on_moved(piece_: PuzzlePiece) -> void:
	if _loading:
		return
	if Coop.guest:
		for p in pieces:
			if p == piece_ or piece_ is CarryPiece and p is CarryPiece:
				_moved_at[p] = Time.get_ticks_msec()
		Coop.ask(self, &"put", [String(piece_.name), piece_.value])
	_refresh(false)
	changed.emit()
	check()

## Look at the state and finish if it is the answer. The guest waits for the host to say so.
func check() -> void:
	if not is_solved and Coop.host and _is_right():
		_finish(false)

func _finish(now: bool) -> void:
	is_solved = true
	helping = false
	Game.set_flag("puzzle_" + puzzle_id)
	if not play_on:
		for p in pieces:
			p.enabled = false
	for lamp: PuzzleLamp in lamps():
		lamp.swell(now)
	_celebrate(now)
	if not now:
		Settings.rumble(0.15, 0.3, 0.5)
		solved.emit()

func lamps() -> Array:
	return find_children("*", "PuzzleLamp", true, false)

# ---- the player --------------------------------------------------------

func level_player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player

func occupied() -> bool:
	return not _inside.is_empty()

func _enter(player: Player) -> void:
	_inside.append(player)
	if not Coop.mine(player):
		return
	# Look about before the weapon goes down
	_look_wait = 0.0
	_lamp_was = player.view.lamp_on
	player.view.lamp_on = false
	if music:
		_music_was = Music._base
		Music.set_state(music)
	_came_in(player)

func _leave(player: Player) -> void:
	_inside.erase(player)
	if not Coop.mine(player):
		return
	if not player.view.lamp_on:
		player.view.lamp_on = _lamp_was
	if music and Music._base == music and _music_was:
		Music.set_state(_music_was)
	_danger = 0.0
	_draw(player)

func _draw(player: Player) -> void:
	if not _resting:
		return
	_resting = false
	var arms := player.arsenal
	if arms.has_method(&"holster"):
		arms.call(&"holster", false)
	elif arms.current:
		arms._equip(arms.current)

func _came_in(_player: Player) -> void:
	pass

## Weapons stay down in a quiet room. Uses Arsenal.holster(on) if core has one.
func _rest_weapons(player: Player) -> void:
	_resting = true
	var arms := player.arsenal
	if arms.has_method(&"holster"):
		arms.call(&"holster", true)
		return
	arms._busy = 0.3
	arms._trigger = 0.0
	arms.hands.lower()

## Something may follow a player in here, or come for the one of two who fights outside. Whoever sees it has their weapon back,
## until nothing has been seen for a while.
func _watch(player: Player, delta: float) -> void:
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.2
		if _hunted(player):
			_draw(player)
			_danger = 4.0
	_danger = maxf(_danger - delta, 0.0)

func _hunted(player: Player) -> bool:
	var eye := player.view.aim_origin()
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if not e.alive or not e.is_hunting() or not e.hostile_to_player() or not e.is_visible_in_tree():
			continue
		var at := e.global_position + Vector3.UP * e.body_height * 0.6
		var gap := eye.distance_to(at)
		if gap < 3.0 or gap < 20.0 and not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at, Layers.WORLD)):
			return true
	return false

func _physics_process(delta: float) -> void:
	_age += delta
	var me: Player
	for player in _inside:
		if Coop.mine(player):
			me = player
	if not me:
		if aimed:
			aimed.warm(false, 1.0)
			aimed = null
		return
	_watch(me, delta)
	if _danger <= 0.0:
		_rest_weapons(me)
	if me.controlled:
		_aim(me)
		# What lights is what answers, in the same moment.
		if me.interact.target != aimed and (aimed or me.interact.target is PuzzlePiece):
			me.interact.look_again()
		var target := me.interact.target as PuzzlePiece
		if target and target.puzzle == self and _danger <= 0.0 and Input.is_action_just_pressed(&"fire"):
			target.take(me, &"fire")
		if Input.is_action_just_pressed(&"sense"):
			_remind()
	for p in pieces:
		p.warm(p == aimed and me.interact.target == p, delta)

## The piece under the gaze. Forgiving when nothing is quite under it, and it does not flicker between two.
func _aim(player: Player) -> void:
	var eye := player.view.aim_origin()
	var ahead := player.view.forward()
	var best: PuzzlePiece
	var least := deg_to_rad(7.0 if Controls.pad_active else 5.0)
	for p in pieces:
		if not p.enabled or not p.is_visible_in_tree():
			continue
		var m := p.miss(eye, ahead)
		if p == aimed:
			m *= 0.94
		if m < least:
			least = m
			best = p
	aimed = best

# ---- the other player --------------------------------------------------

## Strike a key, here and on the other machine: both rooms hear the note and go on from it alike.
func press(key: KeyPiece) -> void:
	if Coop.guest:
		key.strike()
		Coop.ask(self, &"press", String(key.name))
	else:
		Coop.tell(self, &"press", String(key.name))

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"press" and piece(value) is KeyPiece:
		(piece(value) as KeyPiece).strike()
	elif Coop.guest and what in [&"pick", &"drop", &"not_yours"] and piece(value) is CarryPiece:
		var it := piece(value) as CarryPiece
		if what == &"pick":
			it.carry.they_pick(it)
		elif what == &"drop":
			it.carry.they_drop()
		elif it.carry.held == it:
			it.carry.give_back()

## What this hand has taken, or hung back, for the other machine.
func say_hand(what: StringName, it: CarryPiece) -> void:
	if Coop.guest:
		Coop.ask(self, what, String(it.name))
	elif Coop.together():
		Coop.tell(self, what, String(it.name))

## Host: the guest's hand has moved something.
func coop_asked(player: Player, what: StringName, value: Variant) -> void:
	var title: Variant = value[0] if value is Array and value.size() == 2 else value
	if not title is String:
		return
	var p := piece(title)
	if p is CarryPiece and what == &"drop":
		# Also from outside: going out hangs it back
		if (p as CarryPiece).carry.theirs == p:
			(p as CarryPiece).carry.they_drop()
		return
	if is_solved and not play_on or not _within(player):
		return
	if p is CarryPiece and what == &"pick":
		if not (p as CarryPiece).carry.they_pick(p):
			Coop.tell(self, &"not_yours", title)
		return
	if not p or p.held or p is CarryPiece and (p as CarryPiece).carry.held == p:
		return
	if what == &"put" and value is Array and value[1] is int:
		p.try_value(value[1])
	elif what == &"press" and p is KeyPiece:
		(p as KeyPiece).strike()

func _within(player: Player) -> bool:
	return AABB(Vector3(-size.x * 0.5, 0, -size.z), size).grow(2.0).has_point(to_local(player.global_position))

## Guest: how the host has it, as it changes. What this hand moved a moment ago is not news.
func show_state(state: Variant) -> void:
	if not state is Dictionary:
		return
	_loading = true
	hints = int(state.get("hints", 0))
	var places: Dictionary = state.get("places", {})
	for title: String in places:
		var p := piece(title)
		if p and not p.held and p.value != int(places[title]) and Time.get_ticks_msec() - int(_moved_at.get(p, -10000)) > 500:
			p.place(int(places[title]), false)
	var more: Dictionary = state.get("more", {})
	if more.is_empty() or more != _more():
		_more_back(more)
	_loading = false
	_refresh(false)
	if state.get("solved", false) and not is_solved:
		_finish(false)
	changed.emit()

# ---- help --------------------------------------------------------------

static func words() -> Dictionary:
	if _words.is_empty():
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEXT))
		_words = read if read is Dictionary else {}
	return _words

## A text of this puzzle, or of all of them.
func say(key: String) -> String:
	var mine: Dictionary = words().get(String(puzzle_id), {})
	return mine.get(key, words().get("shared", {}).get(key, ""))

func ask_prompt() -> String:
	return say("ask_do" if hints >= 4 else "ask_again" if hints > 0 else "ask")

## One step more. The fourth is an offer, the fifth takes it.
func ask() -> void:
	if is_solved or helping:
		return
	if hints >= 4:
		solve()
		return
	hints += 1
	_tell(hints)
	hinted.emit(hints)

func _tell(step: int) -> void:
	var id := "offer" if step >= 4 else "hint_%d%s" % [step, _hint_branch()]
	if not say(id):
		id = "hint_%d" % step
	Story.say_line(Story.find_line(StringName("pz_%s_%s" % ["any" if step >= 4 else String(puzzle_id), id])))

## Every hint by its name, for Story.find_line(): the other machine is only told the name. `asked`: shown without subtitles too.
static func hint_lines() -> Dictionary:
	var out := {}
	for whose: String in words():
		var mine: Variant = words()[whose]
		for key: String in mine if mine is Dictionary else {}:
			if key.begins_with("hint_") or key == "offer":
				var id := StringName("pz_%s_%s" % ["any" if whose == "shared" else whose, key])
				out[id] = {id = String(id), who = "tully", text = mine[key], asked = true}
	return out

## Lets a hint suit what the player has already done: "_b" looks for "hint_2_b" first.
func _hint_branch() -> String:
	return ""

## Asked for bearings in here: the phrases learned so far, and the last hint again.
func _remind() -> void:
	PhraseStrip.show_known(self)
	if hints > 0 and hints < 4 and not is_solved:
		_tell(hints)

## Tully does it, one unhurried move at a time. Scripted walks call this too.
func solve() -> void:
	if is_solved or helping:
		return
	helping = true
	for i in 200:
		if is_solved or not is_inside_tree():
			break
		await _until_still()
		if is_solved or not is_inside_tree():
			break
		var move := next_move()
		if move.is_empty():
			await get_tree().create_timer(0.3, false).timeout
			continue
		await make_move(move)
	helping = false

func make_move(move: Array) -> void:
	var p: PuzzlePiece = move[0]
	PuzzleSound.play(&"servo", p.global_position, -6.0)
	await get_tree().create_timer(0.25, false).timeout
	if p is KeyPiece:
		(p as KeyPiece).press()
	else:
		walk_to(p, int(move[1]))
	await get_tree().create_timer(0.45, false).timeout

## Place by place, as a hand would.
func walk_to(p: PuzzlePiece, to: int) -> bool:
	if p is CarryPiece:
		return p.try_value(to)
	for i in p.count:
		if p.value == to:
			break
		var step := signi(to - p.value)
		if p.wraps:
			step = 1 if posmod(to - p.value, p.count) * 2 <= p.count else -1
		if not p.try_value(posmod(p.value + step, p.count)):
			return false
	p.set_down.emit(p)
	return p.value == to

## Override when things go on moving after a move: trains, water, sound.
func _until_still() -> void:
	pass

func reset() -> void:
	if is_solved:
		return
	_loading = true
	for p in pieces:
		p.place(int(p.get_meta(&"home", 0)), false)
	_more_back({})
	_loading = false
	_refresh(false)
	changed.emit()

# ---- state -------------------------------------------------------------

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	var places := {}
	for p in pieces:
		if p.count > 1:
			places[String(p.name)] = p.value
	var out := {solved = is_solved, hints = hints, places = places}
	var more := _more()
	if more:
		out.more = more
	return out

## At load it is simply so; later, from another player's machine, it is seen to happen.
func load_state(state: Variant) -> void:
	if not state is Dictionary:
		return
	var now := _age < 0.5
	_loading = true
	hints = int(state.get("hints", 0))
	var places: Dictionary = state.get("places", {})
	for title: String in places:
		if _by_name.has(title):
			(_by_name[title] as PuzzlePiece).place(int(places[title]), now)
	_more_back(state.get("more", {}))
	_loading = false
	_refresh(now)
	# Saved while the last train still ran, it is right with nothing left to notice it.
	if (state.get("solved", false) or _is_right()) and not is_solved:
		_finish(now)
	changed.emit()

func start_at(p: PuzzlePiece, place: int) -> void:
	p.set_meta(&"home", place)
	p.place(place)

# ---- to override -------------------------------------------------------

func _build() -> void:
	pass

func _refresh(_now: bool) -> void:
	pass

func _is_right() -> bool:
	return false

func next_move() -> Array:
	return []

func _celebrate(_now: bool) -> void:
	pass

func _more() -> Dictionary:
	return {}

func _more_back(_data: Dictionary) -> void:
	pass
