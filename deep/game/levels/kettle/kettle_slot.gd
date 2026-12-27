class_name KettleSlot extends Interactable
# Takes the three tokens for the cable car, all at one press. Beside its door, facing the room at -Z. Flag: heights_paid, as it
# was called while the slot hung in the Heights; whoever paid there is not asked again.

const PAID := &"heights_paid"
const SHUT := "The cable car takes three tokens"

var _lamp := StandardMaterial3D.new()

func _ready() -> void:
	super()
	verb = "to put in three tokens"
	locked_text = SHUT
	hold_time = 0.4
	extra_reach = 0.4
	_build()
	Game.flag_changed.connect(func(id: StringName, value: Variant) -> void:
		if id == PAID and value:
			_taken())
	_light()

## Nobody is asked how many there are: they come from the Heights with three.
func ready_to_use() -> bool:
	return Game.level is Kettle and (Game.level as Kettle).next_way == "down"

func can_use(player: Player) -> bool:
	return not Game.flag(PAID) and super(player)

func _use(_player: Player) -> void:
	Game.set_flag(PAID)
	Game.save()

func _taken() -> void:
	for i in 3:
		HeightsParts.chirp(self, "coin", 0.9 + i * 0.12)
		await get_tree().create_timer(0.32, false).timeout
	_light()

func _light() -> void:
	var on := Color("7fe08a") if Game.flag(PAID) else Color("ff4a30")
	_lamp.albedo_color = on.darkened(0.4)
	_lamp.emission_enabled = true
	_lamp.emission = on
	_lamp.emission_energy_multiplier = 2.0

func _build() -> void:
	var paint := WorldMaterials.find("paint_red")
	var brass := WorldMaterials.find("brass")
	Build.part(self, Build.block(Vector3(0.24, 0.42, 0.13), 0.012), paint, Vector3(0, 0, 0.065))
	Build.part(self, Build.block(Vector3(0.15, 0.13, 0.02), 0.004), brass, Vector3(0, 0.07, -0.008))
	Build.part(self, Build.block(Vector3(0.012, 0.075, 0.012), 0.001), WorldMaterials.find("rubber"), Vector3(0, 0.07, -0.015))
	Build.part(self, Build.block(Vector3(0.13, 0.05, 0.05), 0.006), brass, Vector3(0, -0.14, -0.02))
	Build.part(self, Build.ball(Vector3.ONE * 0.034), _lamp, Vector3(0, 0.17, -0.004))
