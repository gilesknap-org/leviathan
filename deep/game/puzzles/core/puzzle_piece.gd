class_name PuzzlePiece extends Interactable
# Anything in a quiet puzzle that a hand can move. It always rests in one of `count` places, called `value`,
# so there is nothing to be nearly right about, and state is one number.
#
# One rule for all of them: look at it and press to move it one place; or hold and pull, and it follows the hand
# and settles where it is let go. The use button and the fire button both do it.
# Kinds: TurnPiece, SlidePiece, KeyPiece, CarryPiece.

## The value changed, by hand, by Tully or by loading.
signal moved(piece: PuzzlePiece)
## A hand let go of it, or tapped it: it has been set on purpose.
signal set_down(piece: PuzzlePiece)
signal gripped(piece: PuzzlePiece)

@export var count := 2
@export var wraps := false
## Sound of passing a place, of arriving, and how far they carry.
@export var tick_sound := &"tick"
@export var rest_sound := &"settle"
@export var pitch := 1.0

var value := 0
## Where it is seen to be: follows `value` with a little spring.
var shown := 0.0
var puzzle: Node3D
## The part that moves. Meshes go here.
var body := Node3D.new()
## What the eye may rest on, in this node's space.
var box := AABB(Vector3.ONE * -0.15, Vector3.ONE * 0.3)
## func(piece, from, to) -> bool. Something in the way says no.
var allowed := Callable()
var held := false

var _raw := 0.0
var _speed := 0.0
var _pull := 0.0
var _thud := 0.0
var _way := 1
var _hot := 0.0
var _meshes: Array[GeometryInstance3D] = []
var _aim_point := Vector3.ZERO

func _init() -> void:
	body.name = "Body"
	add_child(body)

func _ready() -> void:
	super()
	_aim_point = global_position
	_pose(shown)

# ---- being looked at ---------------------------------------------------

func use_point() -> Vector3:
	return _aim_point

func can_use(_player: Player) -> bool:
	return enabled and is_visible_in_tree() and not held and puzzle and puzzle.aimed == self

func use(player: Player) -> void:
	take(player, &"interact")

func take(player: Player, action: StringName) -> void:
	used.emit(player)
	PuzzleGrip.of(player).start(self, action)

## How far a gaze misses this, in radians, and the nearest point; INF when out of reach.
func miss(eye: Vector3, ahead: Vector3) -> float:
	var to_local := global_transform.affine_inverse()
	var e := to_local * eye
	var d := (to_local.basis * ahead).normalized()
	var hit: Variant = box.intersects_ray(e, d)
	var at: Vector3
	if box.has_point(e):
		at = box.get_center()
	elif hit != null:
		at = hit
	else:
		var along := maxf((box.get_center() - e).dot(d), 0.0)
		at = (e + d * along).clamp(box.position, box.end)
		along = maxf((at - e).dot(d), 0.0)
		at = (e + d * along).clamp(box.position, box.end)
	_aim_point = global_transform * at
	var to := _aim_point - eye
	if to.length() > PlayerInteract.REACH + extra_reach:
		return INF
	if hit != null:
		# Several under the gaze: the one whose middle it passes closest. In metres, not degrees: seen aslant, the farther
		# of two would look nearer to the gaze than it is.
		var middle := global_transform * box.get_center() - eye
		return (middle - ahead * middle.dot(ahead)).length() * 0.01
	return ahead.angle_to(to)

## A warm rim on the thing that would answer the button.
func warm(on: bool, delta: float) -> void:
	var want := 1.0 if on or held else 0.0
	if want == _hot:
		return
	var was := _hot
	# Alight at once; the last one goes out quickly, so that two never glow together.
	_hot = move_toward(maxf(_hot, 0.6), 1.0, delta * 8.0) if want else move_toward(_hot, 0.0, delta * 16.0)
	if _meshes.is_empty():
		for m: GeometryInstance3D in body.find_children("*", "GeometryInstance3D", true, false):
			if not m is Label3D and not m.has_meta(&"no_rim"):
				_meshes.append(m)
	for m in _meshes:
		if was == 0.0:
			m.material_overlay = PuzzleLook.rim()
		m.set_instance_shader_parameter(&"amount", _hot)
		if _hot == 0.0:
			m.material_overlay = null

# ---- being moved -------------------------------------------------------

## One place on, for a tap. At the end of its travel it comes back.
func nudge() -> void:
	var to := value + _way
	if wraps:
		to = posmod(to, count)
	elif to < 0 or to >= count:
		_way = -_way
		to = value + _way
	if not try_value(to):
		if not wraps and value - _way >= 0 and value - _way < count and try_value(value - _way):
			_way = -_way
		else:
			_refuse(float(_way))
	set_down.emit(self)

func start_pull() -> void:
	held = true
	_raw = float(value)
	_pull = 0.0
	PuzzleSound.play(&"grab", global_position, -8.0)
	gripped.emit(self)
	set_process(true)

## It may yet be a tap: give a little after the hand, and go nowhere.
func yield_to(places: float) -> void:
	_raw = value + clampf(places, -0.3, 0.3)
	if not wraps:
		_raw = clampf(_raw, -0.2, count - 0.8)

## Follow the hand by this many places.
func pull(places: float) -> void:
	_raw += places
	_pull += absf(places)
	if not wraps:
		if _raw < -0.2 or _raw > count - 0.8:
			_raw = clampf(_raw, -0.2, count - 0.8)
	# One place at a time, so nothing in the way is ever jumped over.
	for i in 8:
		var next := roundi(_raw)
		if next == _unwrapped():
			break
		var step := signi(next - _unwrapped())
		if not try_value(posmod(_unwrapped() + step, count) if wraps else value + step):
			_raw = _unwrapped() + step * 0.34
			_refuse(0.0)
			break
	if wraps and absf(_raw) > count * 4.0:
		_raw = fposmod(_raw, count)

## Returns false if it was hardly moved, which makes it a tap.
func end_pull() -> bool:
	held = false
	shown = _seen()
	if wraps:
		shown = value + wrapf(shown - value, -count * 0.5, count * 0.5)
	if _pull < 0.25:
		return false
	_way = 1 if _raw >= value else -1
	set_down.emit(self)
	return true

## Move there if nothing is in the way. The one door through which every change goes.
func try_value(to: int) -> bool:
	if to < 0 or to >= count:
		return false
	if to == value:
		return true
	if allowed.is_valid() and not allowed.call(self, value, to):
		return false
	var before := value
	value = to
	if wraps and not held:
		_short_way(to)
	PuzzleSound.play(tick_sound, global_position, -6.0, pitch * (1.0 + 0.02 * (value % 3)))
	Settings.rumble(0.0, 0.25, 0.04)
	set_process(true)
	_changed(before)
	moved.emit(self)
	return true

func _short_way(to: int) -> void:
	shown = to - wrapf(to - shown, -count * 0.5, count * 0.5) if count > 2 else shown - (count if shown > to else 0)

## Put it there without fuss: loading, or the other player's hand.
func place(to: int, now := true) -> void:
	if held:
		return
	to = clampi(to, 0, maxi(count - 1, 0))
	if to == value and not now:
		return
	value = to
	if wraps and not now:
		_short_way(to)
	if now:
		shown = float(to)
		_speed = 0.0
		_pose(shown)
	set_process(true)
	_changed(to)

func _unwrapped() -> int:
	if not wraps:
		return value
	var turns := roundi((_raw - value) / count)
	return value + turns * count

func _refuse(lean: float) -> void:
	if lean:
		_speed += lean * 5.0
		set_process(true)
	if _thud <= 0.0:
		_thud = 0.35
		PuzzleSound.play(&"stuck", global_position, -6.0)
		Settings.rumble(0.3, 0.0, 0.08)

## Hand position bent towards the places, so they can be felt.
func _seen() -> float:
	var near := roundf(_raw)
	var off := _raw - near
	return near + signf(off) * pow(absf(off) * 2.0, 1.7) * 0.5

func _process(delta: float) -> void:
	_thud -= delta
	if held:
		shown = lerpf(shown, _seen(), 1.0 - exp(-26.0 * delta))
		_pose(shown)
		return
	var before := shown
	var s := Spring.settle(shown - value, _speed, 260.0, 22.0, delta)
	shown = value + s[0]
	_speed = s[1]
	if absf(before - value) > 0.06 and absf(shown - value) <= 0.06 and rest_sound:
		PuzzleSound.play(rest_sound, global_position, -8.0, pitch)
	_pose(shown)
	if absf(shown - value) < 0.002 and absf(_speed) < 0.02:
		shown = float(value)
		_speed = 0.0
		_pose(shown)
		set_process(false)

# ---- for the kinds -----------------------------------------------------

## Show the piece at a place, which may lie between two.
func _pose(_at: float) -> void:
	pass

func _changed(_before: int) -> void:
	pass

## Turn a movement of the look (radians, right and down) into places.
func reading(look: Vector2, _view: Basis, _distance: float) -> float:
	return look.x + look.y
