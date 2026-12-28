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
## A weapon that lies where it was put, instead of turning a little to catch the light.
@export var still := false
## Out of sight and not to be had on Nightmare. The difficulty may change while it lies there.
@export var not_on_nightmare := false
## Not placed by a level: skipped by saves.
var dropped := false
## Where it will lie, for one that is still on its way down.
var lands := Vector3.INF
## What was left behind by someone with their pockets full; -1 when nothing has been taken.
var left := -1
# The least that anybody it was just given to had no room for.
var _over := 0

static var _said_full := {}

var _refused := 0.0
var _model: Node3D
var _spin := randf() * TAU

## A guest hears of it from the host: see CoopFoes.
static func drop(parent: Node, at: Vector3, kind_: StringName, amount_: int) -> void:
	if amount_ <= 0 or Coop.guest:
		return
	var p := Pickup.new()
	# Without one of its own it would shift the count by which two games know the nodes that have none
	p.name = "Dropped%d" % p.get_instance_id()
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
	# Not with every step: a guest's pickups take none
	if not_on_nightmare:
		Game.difficulty_changed.connect(_show_or_not)
		_show_or_not()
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

func _show_or_not() -> void:
	visible = Game.difficulty != Tuning.NIGHTMARE

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return {left = left} if left > 0 else null

func load_state(value: Variant) -> void:
	if value is Dictionary and value.has("left"):
		left = int(value.left)
	else:
		queue_free()

func _physics_process(delta: float) -> void:
	if not_on_nightmare and not visible:
		return
	_refused -= delta
	if StringName(kind) not in AUTO or _refused > 0.0:
		return
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		if player.alive and within(global_position, player.global_position):
			var took := take(player)
			if not took or left > 0:
				_refused = 1.0
				_say_full()
			# It goes to one of two who reach it at the same moment, not to both
			if took:
				return

## Near enough to be picked up in passing: from the shins to the chest, so that a shelf will do as well as the floor.
static func within(at: Vector3, feet: Vector3) -> bool:
	return at.distance_to(Geometry3D.get_closest_point_to_segment(at, feet + Vector3.UP * 0.4, feet + Vector3.UP * 1.4)) < 1.15

func _say_full() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now - _said_full.get(kind, -FULL_AGAIN) >= FULL_AGAIN:
		Game.toast.emit(FULL[StringName(kind)], StringName(kind))
	_said_full[kind] = now

func _process(delta: float) -> void:
	if kind == "weapon" and _model and not still:
		_spin += delta
		_model.rotation.y = sin(_spin * 0.7) * 0.3

func _use(player: Player) -> void:
	take(player)

## Give it to the player. False when there is no room.
func take(player: Player) -> bool:
	# Used up, and only not gone from the tree yet
	if is_queued_for_deletion():
		return false
	var first := left < 0
	var offer := left if left > 0 else _amount()
	_over = offer
	if Coop.active:
		if not Coop.share(self, player):
			return false
	else:
		var text := give(Game.loadout, player)
		if not text:
			return false
		Game.item_taken.emit(StringName(kind) if kind != "weapon" else item, text)
	Sfx.play(StringName("pickup_" + kind), global_position)
	Settings.rumble(0.2, 0.0, 0.06)
	if first:
		if flag_on_take:
			Game.set_flag(flag_on_take)
		if direct_on_take:
			Story.direct(direct_on_take)
		if objective_on_take:
			Game.set_objective(objective_on_take)
		taken.emit()
	left = _over if StringName(kind) in AUTO else 0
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

## Put it into somebody's pockets. What to tell them, or "" when there is no room.
## `draw` takes a new weapon in hand.
func give(load_: Loadout, player: Player, draw := true) -> String:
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
			_take_weapon(load_, player if draw else null)
		"key":
			load_.give_key(item)
	if got == 0:
		return ""
	_over = mini(_over, offer - got)
	if StringName(kind) in AUTO:
		text = "%s  +%d" % [title, got]
	return text if text else " "

func _take_weapon(load_: Loadout, player: Player) -> void:
	var data := WeaponData.load_id(item)
	load_.loaded[item] = data.magazine
	if data.ammo:
		load_.reserve[data.ammo] = maxi(load_.reserve.get(data.ammo, 0), data.magazine * 2)
	load_.give_weapon(item)
	if data.slot > 0 and player:
		player.arsenal.select(item)
