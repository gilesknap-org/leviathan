class_name CoopPartner extends Player
# The other player as seen from here. Follows what their machine says, a moment late and evenly.
# To enemies, triggers and doors it is a Player like any other; hits on it are sent home.

const CROUCHED := 1
const RUNNING := 2
const GROUNDED := 4
const LAMP := 8
const AIMING := 16
const RELOADING := 32
const DOWN := 64
const BEAM := 128
const HOOK := 256
const MENU := 512
const CONTROL := 1024
const SWING := 2048

var down := false
var down_for := 0.0
var flags := 0
var weapon := &""
## Where the hook is, while it is out.
var hook_at := Vector3.ZERO
var diver: CoopDiver
## Never looked through: it knows what they can see.
var eyes := Camera3D.new()

var _track := CoopTrack.new()
var _pace := CoopPace.new(1.0 / CoopPeople.PER_SECOND)
var _pitch := 0.0
var _eye := 1.64
var _speed := Vector3.ZERO

func _init() -> void:
	super()
	_scrap(view, [])
	view.free()
	view = CoopPartnerView.new()

func _ready() -> void:
	motor.setup(self)
	(view as CoopPartnerView).body = self
	add_child(view)
	motor.ladder = null
	# Until their machine says where they are: they would be drawn standing in the one here.
	visible = false
	health = MAX_HEALTH
	diver = CoopDiver.new()
	diver.setup(self, Coop.number(self))
	add_child(diver)
	eyes.top_level = true
	eyes.fov = 80.0
	eyes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(eyes)
	var help := CoopHelp.new()
	help.name = "Help"
	help.position.y = 0.4
	add_child(help)

func _physics_process(_delta: float) -> void:
	pass

## The parts of a Player that are never put to work here still have to be thrown away, and so do
## the parts that those made for themselves and never hung anywhere.
## Only once out of the tree: water and the like let go of a leaving player, and look at its parts.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if is_inside_tree():
			get_parent().remove_child(self)
		var a := arsenal
		var parts: Array[Node] = [a.hands, a.gun, a.beam, a.spanner, a.flares, a.grapple, motor, a, interact, sound]
		for part: Node in parts + ([view] as Array[Node]):
			_scrap(part, parts)
		for part in parts:
			part.free()

static func _scrap(of: Node, but: Array[Node]) -> void:
	for p in of.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type == TYPE_OBJECT:
			var part: Variant = of.get(p.name)
			if is_instance_valid(part) and part is Node and not part.get_parent() and part != of and part not in but and not part is Player:
				part.free()

func heard(sent: float, ride: Node3D, at: Vector3, yaw: float, speed: Vector3, pitch: float, eye: float, flags_: int, health_: int,
		weapon_: int, mode: int, head: Vector3) -> void:
	_pace.note(sent)
	_track.add(sent, at, Quaternion(Vector3.UP, yaw), ride)
	_speed = speed
	_pitch = pitch
	_eye = eye
	flags = flags_
	hook_at = head
	if health != health_:
		health = health_
		health_changed.emit(health)
	weapon = WeaponData.ALL[weapon_ - 1] if weapon_ > 0 and weapon_ <= WeaponData.ALL.size() else &""
	motor.mode = clampi(mode, 0, PlayerMotor.Mode.size() - 1) as PlayerMotor.Mode
	down = flags & DOWN != 0
	alive = not down

## Where they last said they were, without the smoothing.
func reported() -> Vector3:
	return global_position if _track.empty() else _track.last().place()

func follow(delta: float) -> void:
	down_for = down_for + delta if down else 0.0
	motor.crouched = flags & CROUCHED != 0
	motor.sprinting = flags & RUNNING != 0
	motor.on_ground = flags & GROUNDED != 0
	view.lamp_on = flags & LAMP != 0
	arsenal.current = weapon
	controlled = flags & CONTROL != 0
	velocity = _speed
	var tall := PlayerMotor.CROUCH_HEIGHT if motor.crouched or down else PlayerMotor.STAND_HEIGHT
	if motor.height != tall:
		motor._set_height(tall)
	motor.eye_was = motor.eye
	motor.eye = lerpf(motor.eye, _eye, 1.0 - exp(-18.0 * delta))
	view.pitch = lerpf(view.pitch, _pitch, 1.0 - exp(-20.0 * delta))
	if _track.empty():
		return
	var at := _track.sample(_pace.time(delta))
	global_position = at.origin
	if not visible:
		visible = true
		reset_physics_interpolation()
	if motor.on_ground and _track.last().ride:
		_stand_on_deck()
	view.yaw = at.basis.get_euler().y
	if _track.jumped:
		reset_physics_interpolation()
	view.global_position = eye_position()
	eyes.global_transform = Transform3D(Basis.from_euler(Vector3(view.pitch, view.yaw, 0)), eye_position())

## On a rising lift their own feet lag behind the deck by a tick or two, and so sink into it here.
func _stand_on_deck() -> void:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 0.4, Layers.WORLD)
	var found := get_world_3d().direct_space_state.intersect_ray(ray)
	if found:
		global_position.y = found.position.y

func act(what: StringName, with: Variant) -> void:
	match what:
		&"fire":
			if with is StringName and with in WeaponData.ALL:
				diver.shoot(with)
		&"flare":
			_throw(with)
		&"dash":
			Sfx.play(&"player_dash", global_position)
		&"jump":
			Sfx.play(&"player_jump", global_position, -6.0)
		&"inject":
			Sfx.play(&"injector", aim_point())
		&"fall":
			Sfx.play(&"player_death", aim_point())
		&"rise":
			Sfx.play(&"injector", aim_point())
		&"point":
			Coop.signs.point(self, with)
		&"gesture":
			Coop.signs.gesture(self, with)

func _throw(with: Variant) -> void:
	if not (with is Array and with.size() == 2 and with[0] is Vector3 and with[1] is Vector3) or with[0].distance_to(global_position) > 12.0:
		return
	if get_tree().get_nodes_in_group(&"flare").size() > 12:
		return
	var data := WeaponData.load_id(&"flare").upgraded(Game.loadout.upgrades.get(&"flare", []))
	var flare := Flare.new()
	flare.burn_time = data.vent_time
	flare.reach = data.reach
	flare.incendiary = &"incendiary" in WeaponData.load_id(&"flare").effects(Game.loadout.upgrades.get(&"flare", []))
	flare.thrower = self
	get_parent().add_child(flare)
	flare.global_position = with[0]
	flare.reset_physics_interpolation()
	flare.linear_velocity = (with[1] as Vector3).limit_length(30.0)
	Sfx.play(&"flare_strike", global_position)

# ---- answers for the rest of the game ----------------------------------

func targetable() -> bool:
	return alive and Coop.people.present()

func set_control(_on: bool) -> void:
	pass

func sense() -> void:
	pass

func inject() -> bool:
	return false

func place(at: Transform3D) -> void:
	if Coop.host:
		Coop.people.place(at)

func top_up(to: float) -> void:
	if Coop.host:
		Coop.people.top_up(to)

func take_hit(hit: Hit) -> void:
	if Coop.host and targetable() and not Story.in_cutscene and not hit.source is Player:
		Coop.people.hurt(hit)

func report_hit(hit: Hit, killed: bool) -> void:
	if Coop.host:
		Coop.people.answer(hit, killed, Coop.echo.bloodless)
