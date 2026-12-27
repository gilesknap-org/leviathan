class_name KettleExit extends Interactable
# A way on: "up" by the staff stairs to the Heights, "down" by the cable car to everywhere else.
# Origin at the foot of the door, facing the player at -Z. Only the way the story goes next is open.

@export_enum("up", "down") var way := "up"

const SAY := {
	"up": ["to go up to the Heights", "The way to the Heights is shut"],
	"down": ["to take the cable car", "The cable car is out of service"],
}
## Come up from the Workings, neither door leads on.
const HOIST := "Take the food hoist in the kitchen"

func _ready() -> void:
	super()
	hold_time = 0.4
	takes_all = true
	_build()

func use_point() -> Vector3:
	return to_global(Vector3(0, 1.5, -0.12))

func is_the_way() -> bool:
	var next := (Game.level as Level).get("next_way") as String if Game.level else ""
	return next == way

func prompt(_player: Player) -> String:
	if is_the_way():
		if not everyone_here():
			return Coop.wait_for_them()
		return "Hold {interact} " + SAY[way][0]
	return HOIST if Game.level is Kettle and Game.level.visit == 3 else SAY[way][1]

func use(player: Player) -> void:
	if not is_the_way():
		Sfx.play(&"ui_deny", use_point())
		return
	super(player)

func _use(_player: Player) -> void:
	(Game.level as Level).finish()

func _build() -> void:
	var paint := WorldMaterials.find("paint_mustard" if way == "up" else "paint_red")
	var steel := WorldMaterials.find("steel_dark")
	Build.part(self, Build.block(Vector3(1.08, 2.1, 0.06), 0.008), paint, Vector3(0, 1.05, 0.02))
	for s: float in [-1.0, 1.0]:
		Build.part(self, Build.block(Vector3(0.05, 2.0, 0.09), 0.01), steel, Vector3(s * 0.46, 1.05, 0.02))
	for y: float in [0.45, 1.05, 1.7]:
		Build.part(self, Build.block(Vector3(0.98, 0.05, 0.085), 0.01), steel, Vector3(0, y, 0.02))
	Build.part(self, Build.block(Vector3(0.4, 0.045, 0.08), 0.012), WorldMaterials.find("brass"), Vector3(-0.2, 1.0, -0.045))
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 2.1, 0.14)
	shape.shape = box
	shape.position = Vector3(0, 1.05, 0.02)
	body.add_child(shape)
	add_child(body)
