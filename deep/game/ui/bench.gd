class_name BenchScreen extends Screen
# Spend red amber. Weapon on a turntable, its upgrades beside it.

var player: Player

var _weapons := HBoxContainer.new()
var _list := column(0)
var _amber := Look.label("", 40, Color("ff7a45"), &"SemiBold")
var _hint := Look.label("", 22, Look.DIM)
var _stand := Node3D.new()
var _ids: Array[StringName] = []
var _shown := 0

func _build() -> void:
	footer = "{ui_accept} Fit   {ui_cancel} Leave   {tab_left} {tab_right} Change weapon"
	backdrop(0.74, 3.5)
	for id in WeaponData.ALL:
		if Game.loadout.has_weapon(id) and WeaponData.load_id(id).upgrades:
			_ids.append(id)
	add_child(_table())
	var all := column(0)
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	all.offset_left = 120
	all.offset_top = 90
	all.offset_right = -120
	all.offset_bottom = -110
	all.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(all)
	var top := HBoxContainer.new()
	var head := heading("Workbench")
	head.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(head)
	var purse := column(0)
	purse.add_child(Look.label("RED AMBER", 15, Look.DIM, &"SemiBold", 3))
	_amber.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	purse.add_child(_amber)
	top.add_child(purse)
	all.add_child(top)
	all.add_child(space(22))
	_weapons.add_theme_constant_override(&"separation", 8)
	all.add_child(_weapons)
	all.add_child(Look.rule(Color(1, 1, 1, 0.12)))
	all.add_child(space(26))
	_list.custom_minimum_size.x = 780
	_list.size_flags_horizontal = SIZE_SHRINK_BEGIN
	all.add_child(_list)
	all.add_child(space(20))
	_hint.custom_minimum_size.x = 780
	_hint.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	all.add_child(_hint)
	for i in _ids.size():
		var b := button(WeaponData.load_id(_ids[i]).title, _show.bind(i), true, 22)
		b.focus_mode = FOCUS_NONE
		_weapons.add_child(b)
	_show(maxi(_ids.find(player.arsenal.current), 0))

## A lit turntable in its own little world.
func _table() -> SubViewportContainer:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	frame.offset_left = -980
	frame.offset_top = 230
	frame.offset_bottom = -120
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	frame.add_child(view)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a6a78")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.environment = env
	view.add_child(world)
	for spec: Array in [[Vector3(1.2, 1.4, 1.0), Color("ffc98a"), 5.0], [Vector3(-1.4, 0.4, -0.9), Color("6fb4ff"), 3.5]]:
		var lamp := OmniLight3D.new()
		lamp.position = spec[0]
		lamp.light_color = spec[1]
		lamp.light_energy = spec[2]
		lamp.omni_range = 5.0
		view.add_child(lamp)
	var camera := Camera3D.new()
	camera.fov = 32
	camera.position = Vector3(0, 0.28, 1.75)
	camera.rotation_degrees.x = -8
	view.add_child(camera)
	view.add_child(_stand)
	return frame

func _process(delta: float) -> void:
	_stand.rotation.y += delta * 0.45

func _unhandled_input(event: InputEvent) -> void:
	if _ids.size() > 1 and (event.is_action_pressed(&"tab_right") or event.is_action_pressed(&"tab_left")):
		_show(wrapi(_shown + (1 if event.is_action_pressed(&"tab_right") else -1), 0, _ids.size()))
		Sfx.play(&"ui_move")
		get_viewport().set_input_as_handled()
	else:
		super(event)

func _show(index: int, keep := 0) -> void:
	_amber.text = str(Game.loadout.amber)
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if _ids.is_empty():
		_list.add_child(Look.label("You have nothing to work on yet.", 26, Look.DIM))
		return
	if index != _shown or _stand.get_child_count() == 0:
		_set_model(_ids[index])
	_shown = index
	for i in _weapons.get_child_count():
		(_weapons.get_child(i) as Button).add_theme_color_override(&"font_color", Look.AMBER if i == index else Color(Look.BONE, 0.6))
	var data := WeaponData.load_id(_ids[index])
	_about(data)
	var focus_on: Control
	for i in data.upgrades.size():
		var row := UpgradeRow.new(data.upgrades[i], _ids[index])
		row.chosen.connect(_buy.bind(row, i))
		row.focus_entered.connect(_about.bind(data))
		_list.add_child(row)
		if i == keep:
			focus_on = row
	if is_inside_tree() and focus_on:
		focus_on.grab_focus.call_deferred()

func _about(data: WeaponData) -> void:
	_hint.text = data.blurb
	_hint.add_theme_color_override(&"font_color", Look.DIM)

func _set_model(id: StringName) -> void:
	for c in _stand.get_children():
		c.queue_free()
	var model := FpModel.new()
	_stand.add_child(model)
	model.setup(id, true)
	# Centre whatever was built on the turntable.
	var box := AABB()
	var first := true
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not m.visible:
			continue
		var part := _stand.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var grow := 0.95 / maxf(box.size.length(), 0.1)
	model.scale = Vector3.ONE * grow
	model.position = -box.get_center() * grow

func _buy(row: UpgradeRow, index: int) -> void:
	var u := row.data
	if Game.loadout.has_upgrade(row.weapon, u.id):
		return
	if not Game.loadout.buy(row.weapon, u.id, u.cost):
		Sfx.play(&"ui_deny")
		row.shudder()
		_hint.text = "You need %d more red amber." % (u.cost - Game.loadout.amber)
		_hint.add_theme_color_override(&"font_color", Look.AMBER)
		return
	Coop.people.bought(row.weapon, u.id)
	Sfx.play(&"upgrade")
	Settings.rumble(0.3, 0.6, 0.18)
	player.arsenal.refresh()
	_show(_shown, index)
