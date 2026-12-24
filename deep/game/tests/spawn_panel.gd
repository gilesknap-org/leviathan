extends PanelContainer
# Arena debug panel (F1): spawn enemies, change difficulty, hand out kit.

const IDS: Array[StringName] = [&"skitter", &"host", &"spitter", &"stalker", &"warden", &"foreman"]
var arena: Node

func _ready() -> void:
	theme = Look.theme()
	position = Vector2(60, 140)
	var box := VBoxContainer.new()
	add_child(box)
	box.add_child(Look.label("PROVING GROUND", 20, Look.AMBER, &"SemiBold", 3))
	for id in IDS:
		var row := HBoxContainer.new()
		box.add_child(row)
		for n: int in [1, 3]:
			_button(row, "%s ×%d" % [id, n], func() -> void:
				for i in n:
					arena.spawn(id))
	var row := HBoxContainer.new()
	box.add_child(row)
	for i in 3:
		_button(row, Tuning.NAMES[i], func() -> void: Game.difficulty = i)
	_button(box, "Everything, topped up", func() -> void:
		for id in WeaponData.ALL:
			Game.loadout.give_weapon(id)
			Game.loadout.loaded[id] = WeaponData.load_id(id).magazine
		Game.loadout.reserve = {rivets = 60, shells = 16}
		Game.loadout.injectors = 3
		Game.loadout.flares = 6
		Game.loadout.amber = 40
		arena.player.health = 100.0
		Game.loadout.changed.emit())
	_button(box, "Invulnerable on / off", func() -> void: arena.player.invulnerable = not arena.player.invulnerable)
	_button(box, "Warden truce on / off", func() -> void: Game.set_flag(&"warden_truce", not Game.flag(&"warden_truce")))
	_button(box, "Clear", arena.clear_enemies)

func _button(parent: Node, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override(&"font_size", 18)
	b.pressed.connect(action)
	parent.add_child(b)
