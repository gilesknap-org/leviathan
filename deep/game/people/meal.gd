class_name Meal extends Interactable
# A bowl, a mug or a plate on Olwen's counter. Taking one is the choice for this visit; the others go
# back in the kitchen. Give the ones that belong together the same `table`. Of two, each has one, and sees
# what is there for them.

@export_enum("soup", "tea", "toast") var meal := "soup"
## Flag that remembers something was chosen here, for each: see Meals.whose().
@export var table := &"ate"

var _model: Node3D

func _ready() -> void:
	super()
	verb = "Choose one   %s: %s" % [Meals.MENU[StringName(meal)].title, Meals.MENU[StringName(meal)].good]
	_model = Node3D.new()
	add_child(_model)
	call("_" + meal)
	add_to_group(&"meal")

func open(table_: StringName) -> void:
	table = table_
	visible = not Game.flag(Meals.whose(table, _me()))

func _me() -> int:
	return Coop.number((Game.level as Level).player)

func can_use(player: Player) -> bool:
	# The host's own plate may be gone while there is still the other one's
	return not Game.flag(Meals.whose(table, Coop.number(player))) and (super(player) or not Coop.mine(player))

func use_point() -> Vector3:
	return global_position + Vector3.UP * 0.06

func _use(player: Player) -> void:
	if not can_use(player):
		return
	Meals.eat(StringName(meal), player)
	Game.set_flag(Meals.whose(table, Coop.number(player)))
	Coop.tell(self, &"eaten", Coop.number(player))
	Game.save()

func coop_told(_what: StringName, who: Variant) -> void:
	HouseSound.play(&"cup_drink", self)
	if who != _me():
		return
	if Coop.guest and meal == "toast":
		Meals.pocket(Game.loadout)
	Sfx.play(&"injector", null, -14.0, 0.7)
	Game.item_taken.emit(&"injector", "%s: %s" % [Meals.MENU[StringName(meal)].title, Meals.MENU[StringName(meal)].good])
	for other: Meal in get_tree().get_nodes_in_group(&"meal"):
		if other.table == table:
			other._put_away(other == self)

func _put_away(eaten: bool) -> void:
	var tween := create_tween()
	tween.tween_interval(0.1 if eaten else 0.9)
	tween.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.25)
	tween.tween_callback(hide)

func _soup() -> void:
	var bowl := Build.paint("cfc6b0", 0.0, 0.2)
	Build.part(_model, StandIn.loft([[0.0, 0.045, 0.045], [0.012, 0.05, 0.05], [0.04, 0.085, 0.085], [0.062, 0.1, 0.1], [0.066, 0.097, 0.097], [0.05, 0.084, 0.084]], 32, 2.0), bowl)
	Build.part(_model, Build.tube(0.09, 0.09, 0.004, 32), Build.paint("7f8f35", 0.0, 0.18), Vector3(0, 0.054, 0))
	for i in 6:
		Build.part(_model, Build.ball(Vector3.ONE * 0.014), Build.paint("98a83e", 0.0, 0.3), Vector3(cos(i * 2.1) * 0.05, 0.056, sin(i * 2.1) * 0.045))
	Build.part(_model, Build.tube(0.003, 0.003, 0.13, 8), Build.paint("b9bcbd", 1.0, 0.25), Vector3(0.09, 0.075, 0), Vector3(0, 0, -62))

func _tea() -> void:
	var mug := Build.paint("35564a", 0.0, 0.22)
	Build.part(_model, StandIn.loft([[0.0, 0.036, 0.036], [0.008, 0.041, 0.041], [0.092, 0.042, 0.042], [0.095, 0.039, 0.039], [0.08, 0.037, 0.037]], 28, 2.0), mug)
	Build.part(_model, Build.tube(0.038, 0.038, 0.003, 28), Build.paint("6a2f10", 0.0, 0.08), Vector3(0, 0.083, 0))
	var ear := TorusMesh.new()
	ear.inner_radius = 0.018
	ear.outer_radius = 0.028
	Build.part(_model, ear, mug, Vector3(0.048, 0.05, 0), Vector3(90, 0, 0))

func _toast() -> void:
	Build.part(_model, StandIn.loft([[0.0, 0.05, 0.05], [0.008, 0.08, 0.08], [0.014, 0.095, 0.095], [0.016, 0.092, 0.092], [0.01, 0.078, 0.078]], 32, 2.0), Build.paint("d8d3c4", 0.0, 0.2))
	for i in 2:
		Build.part(_model, Build.block(Vector3(0.095, 0.014, 0.1), 0.005), Build.paint("8a5426", 0.0, 0.9), Vector3(-0.015 + i * 0.03, 0.022 + i * 0.015, 0), Vector3(0, 14 - i * 30, i * 5))
		Build.part(_model, Build.block(Vector3(0.083, 0.004, 0.088), 0.0015), Build.paint("d79c4c", 0.0, 0.8), Vector3(-0.015 + i * 0.03, 0.030 + i * 0.015, 0), Vector3(0, 14 - i * 30, i * 5))
	Build.part(_model, Build.block(Vector3(0.024, 0.012, 0.02), 0.004), Build.paint("f0d070", 0.0, 0.3), Vector3(0.012, 0.047, 0.01), Vector3(0, 20, 5))
