class_name Pickup extends Interactable
# Something to take. Ammunition, injectors, flares and amber are taken by walking over them;
# weapons and key items by looking and pressing.

const TITLES := {
	&"rivets": "Rivets", &"shells": "Shells", &"injector": "Injector", &"flare": "Flare", &"amber": "Red amber",
}
const FULL := {
	&"rivets": "Rivets full", &"shells": "Shells full", &"injector": "Injectors full", &"flare": "Flares full", &"amber": "Red amber full",
}
## How long before the same supply is called full again, in seconds.
const FULL_AGAIN := 60.0
const AUTO: Array[StringName] = [&"rivets", &"shells", &"injector", &"flare", &"amber"]

signal taken

@export_enum("rivets", "shells", "injector", "flare", "amber", "weapon", "key") var kind := "rivets"
@export var amount := 12
## Weapon id for a weapon, key id for a key item.
@export var item := &""
@export var title := ""
@export var flag_on_take := &""
@export var direct_on_take := &""
@export var objective_on_take := ""
## Not placed by a level: skipped by saves.
var dropped := false
## What was left behind by someone with their pockets full; -1 when nothing has been taken.
var left := -1

static var _said_full := {}

var _refused := 0.0
var _model: Node3D
var _spin := randf() * TAU

static func drop(parent: Node, at: Vector3, kind_: StringName, amount_: int) -> void:
	if amount_ <= 0:
		return
	var p := Pickup.new()
	p.kind = kind_
	p.amount = amount_
	p.dropped = true
	parent.add_child(p)
	var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 12.0, Layers.WORLD)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	p.global_position = hit.position if hit else at
	p.get_tree().create_timer(60.0, false).timeout.connect(p.queue_free)

func _ready() -> void:
	super()
	if not dropped:
		add_to_group(&"persistent")
	if kind in ["weapon"] and Game.loadout.has_weapon(item) or kind == "key" and item in Game.loadout.keys:
		queue_free()
		return
	if not title:
		title = TITLES.get(StringName(kind), "")
		if kind == "weapon":
			title = WeaponData.load_id(item).title
	# "Take Kit's kite", but "Take tuning fork"
	verb = "Take " + (title if title.get_slice(" ", 0).ends_with("'s") else title.left(1).to_lower() + title.substr(1))
	_model = PickupModels.make(StringName(kind), item)
	add_child(_model)
	if StringName(kind) in AUTO:
		remove_from_group(&"interactable")

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return null

func load_state(value: Variant) -> void:
	if value is Dictionary and value.has("left"):
		left = int(value.left)
	else:
		queue_free()

func _physics_process(delta: float) -> void:
	_refused -= delta
	if StringName(kind) not in AUTO or _refused > 0.0:
		return
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		if player.alive and global_position.distance_to(player.global_position + Vector3.UP * 0.4) < 1.15:
			if not take(player) or left > 0:
				_refused = 1.0
				_say_full()

func _say_full() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now - _said_full.get(kind, -FULL_AGAIN) >= FULL_AGAIN:
		Game.toast.emit(FULL[StringName(kind)], StringName(kind))
	_said_full[kind] = now

func _process(delta: float) -> void:
	if kind == "weapon" and _model:
		_spin += delta
		_model.rotation.y = sin(_spin * 0.7) * 0.3

func _use(player: Player) -> void:
	take(player)

## Give it to the player. False when there is no room.
func take(player: Player) -> bool:
	var load_ := Game.loadout
	var text := title
	var got := 1
	var offer := left if left > 0 else _amount()
	match kind:
		"rivets", "shells":
			got = load_.give_ammo(StringName(kind), offer)
		"injector":
			got = load_.give(&"injectors", offer, Loadout.MAX_INJECTORS)
		"flare":
			got = load_.give(&"flares", offer, Loadout.MAX_FLARES)
		"amber":
			got = load_.give(&"amber", offer, 999)
		"weapon":
			_take_weapon(player)
		"key":
			load_.give_key(item)
	if got == 0:
		return false
	if StringName(kind) in AUTO:
		text = "%s  +%d" % [title, got]
	Sfx.play(StringName("pickup_" + kind), global_position)
	Settings.rumble(0.2, 0.0, 0.06)
	Game.item_taken.emit(StringName(kind) if kind != "weapon" else item, text)
	if left < 0:
		if flag_on_take:
			Game.set_flag(flag_on_take)
		if direct_on_take:
			Story.direct(direct_on_take)
		if objective_on_take:
			Game.set_objective(objective_on_take)
		taken.emit()
	left = offer - got if StringName(kind) in AUTO else 0
	if not dropped:
		Persistent.remember(self, {left = left} if left > 0 else true)
	if left <= 0:
		queue_free()
	return true

## How much is on offer to begin with.
func _amount() -> int:
	match kind:
		"rivets", "shells":
			return maxi(1, roundi(amount * (1.0 if dropped else Tuning.value(&"ammo_pickup"))))
		"injector":
			return amount if amount < 4 else 1
		"flare":
			return mini(amount, 3)
		"amber":
			return amount if amount < 10 else 1
	return 1

func _take_weapon(player: Player) -> void:
	var data := WeaponData.load_id(item)
	Game.loadout.loaded[item] = data.magazine
	if data.ammo:
		Game.loadout.reserve[data.ammo] = maxi(Game.loadout.reserve.get(data.ammo, 0), data.magazine * 2)
	Game.loadout.give_weapon(item)
	if data.slot > 0:
		player.arsenal.select(item)
