class_name KettleExit extends Interactable
# A way on: "up" by the staff stairs to the Heights, "down" to the cable car, which goes to everywhere else.
# Origin at the foot of the door, facing the player at -Z. Only the way the story goes next is open. The one to the cable car
# opens by itself once the slot beside it has its tokens, and the car behind it is the way out.

@export_enum("up", "down") var way := "up"

const SAY := {
	"up": ["to go up to Halden Heights", "The way to the Heights is shut"],
	"down": ["", KettleSlot.SHUT],
}
## Come up from the Workings, neither door leads on.
const HOIST := "Take the food hoist in the kitchen"
const WIDE := 1.08

var _leaf := Node3D.new()
var _open := false

func _ready() -> void:
	super()
	hold_time = 0.4
	takes_all = true
	_build()
	RestPaint.hold(_leaf)
	if way == "down":
		Game.flag_changed.connect(func(id: StringName, value: Variant) -> void:
			if id == KettleSlot.PAID and value and is_the_way():
				_swing(1.1))

func use_point() -> Vector3:
	return to_global(Vector3(0, 1.5, -0.12))

func is_the_way() -> bool:
	var next := (Game.level as Level).get("next_way") as String if Game.level else ""
	return next == way

func can_use(player: Player) -> bool:
	var back := (Game.level as Kettle).stairs if way == "up" and Game.level is Kettle else null
	return not _open and not (back and back.can_use(player)) and super(player)

## The level is in place: whoever has paid before finds it open.
func settle() -> void:
	var kettle := Game.level as Kettle
	if way == "down" and Game.flag(KettleSlot.PAID) and (is_the_way() or kettle.visit == 3):
		_swing(0.0)

func _swing(after: float) -> void:
	_open = true
	if after > 0.0:
		await get_tree().create_timer(after, false).timeout
		Sfx.play(&"door_open", use_point())
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_leaf, "rotation:y", deg_to_rad(100.0), 1.2 if after > 0.0 else 0.01)

func prompt(_player: Player) -> String:
	if is_the_way() and way == "up":
		if not everyone_here():
			return Coop.wait_for_them()
		return "Hold {interact} " + SAY[way][0]
	return HOIST if Game.level is Kettle and Game.level.visit == 3 else SAY[way][1]

func use(player: Player) -> void:
	if not is_the_way() or way == "down":
		Sfx.play(&"ui_deny", use_point())
		return
	super(player)

func _use(_player: Player) -> void:
	(Game.level as Level).finish()

func _build() -> void:
	# Hung on the side of its right hand, and opening away from the room
	_leaf.position = Vector3(WIDE * 0.5, 0, 0.02)
	add_child(_leaf)
	var hung := Node3D.new()
	hung.position = -_leaf.position
	_leaf.add_child(hung)
	var paint := WorldMaterials.find("paint_mustard" if way == "up" else "paint_red")
	var steel := WorldMaterials.find("steel_dark")
	Build.part(hung, Build.block(Vector3(1.08, 2.1, 0.06), 0.008), paint, Vector3(0, 1.05, 0.02))
	for s: float in [-1.0, 1.0]:
		Build.part(hung, Build.block(Vector3(0.05, 2.0, 0.09), 0.01), steel, Vector3(s * 0.46, 1.05, 0.02))
	for y: float in [0.45, 1.05, 1.7]:
		Build.part(hung, Build.block(Vector3(0.98, 0.05, 0.085), 0.01), steel, Vector3(0, y, 0.02))
	Build.part(hung, Build.block(Vector3(0.4, 0.045, 0.08), 0.012), WorldMaterials.find("brass"), Vector3(-0.2, 1.0, -0.045))
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 2.1, 0.14)
	shape.shape = box
	shape.position = Vector3(0, 1.05, 0.02)
	body.add_child(shape)
	hung.add_child(body)
