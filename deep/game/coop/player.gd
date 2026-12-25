class_name CoopPlayer extends Player
# The player of this machine when two are playing. The same as in a solo game, but falls instead
# of dying, may leave a menu open while the world goes on, and is only hurt by what the host says.

const LAMPS := [Color("ffe9c8"), Color("c6ecff")]

var down := false
var down_for := 0.0
var in_menu := false
## The last firm ground stood on.
var safe := Vector3.ZERO

var _firm := 0.0
var _shield := 0.0
var _stepped := false
var _ride: Node3D
var _off := 0.0

func _init() -> void:
	super()
	interact.free()
	interact = CoopInteract.new()

func _ready() -> void:
	super()
	view.lamp.light_color = LAMPS[Coop.number(self)]

func _physics_process(delta: float) -> void:
	if not _stepped:
		_step_aside()
	_mind_menu()
	Coop.echo.mine += 1
	super(delta)
	Coop.echo.mine -= 1
	_shield = maxf(_shield - delta, 0.0)
	down_for = down_for + delta if down else 0.0
	_firm = _firm + delta if alive and is_on_floor() and not standing_on() is AnimatableBody3D and get_floor_normal().y > 0.8 else 0.0
	if _firm > 0.4:
		safe = global_position

## The two start on the same spot. Marlow steps left and Moss right, if there is floor there.
func _step_aside() -> void:
	_stepped = true
	if not Coop.active or Coop.people.late:
		return
	var from := global_position
	var side := Basis(Vector3.UP, view.yaw).x * (0.6 if Coop.guest else -0.6)
	move_and_collide(side)
	if not test_move(global_transform, Vector3.DOWN * 0.6):
		global_position = from
	reset_physics_interpolation()

func _mind_menu() -> void:
	var level := Game.level as Level
	var open: bool = level and level.hud and level.hud._open != null
	if open and controlled:
		set_control(false)
	elif in_menu and not open and alive and not controlled and not Story.in_cutscene and not (level and level.finished):
		set_control(true)
	in_menu = open

## The lift or raft underfoot, if any. A moving floor slips from under the feet for a tick now
## and then; it still counts for a moment, or the other player would see a stutter.
func riding(delta: float) -> Node3D:
	var now := standing_on()
	_off = 0.0 if now else _off + delta
	if now or _off > 0.2 or motor.mode != PlayerMotor.Mode.WALK or not is_instance_valid(_ride):
		_ride = now
	return _ride

func standing_on() -> Node3D:
	if not is_on_floor():
		return null
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_normal().y > 0.6:
			return hit.get_collider() as Node3D
	return null

func take_hit(hit: Hit) -> void:
	if hit.source is Player and hit.source != self:
		return
	if Coop.guest and not Coop.people.hurting and hit.kind != &"fall" and hit.source != self:
		return
	if _shield > 0.0 and hit.kind != &"fall":
		return
	if hit.kind == &"fall" and hit.damage >= health and alive and not invulnerable and safe != Vector3.ZERO:
		_climb_back()
		return
	super(hit)

## A drop costs a breath, not a life, while there is somebody to go on with.
func _climb_back() -> void:
	health = maxf(health - 25.0, 10.0)
	Game.loadout.health = health
	health_changed.emit(health)
	Sfx.play(&"player_hurt")
	place(Transform3D(Basis(Vector3.UP, view.yaw), safe))
	_shield = 1.0

func _die(hit: Hit) -> void:
	if not Coop.people.present():
		super(hit)
		return
	down = true
	down_for = 0.0
	alive = false
	controlled = false
	arsenal.relax()
	Settings.rumble(1.0, 1.0, 0.6)
	Sfx.play(&"player_death")
	control_changed.emit(false)
	Coop.people.do(&"fall", null)

func get_up() -> void:
	if not down:
		return
	down = false
	alive = true
	health = CoopPeople.HELPED_HEALTH
	Game.loadout.health = health
	_shield = 2.0
	view.reset()
	set_control(true)
	health_changed.emit(health)
	Sfx.play(&"injector")
	Coop.people.do(&"rise", null)

## Down with nobody left to help.
func give_up() -> void:
	down = false
	died.emit(Hit.make(0.0, &"alone", null, global_position, Vector3.UP))
