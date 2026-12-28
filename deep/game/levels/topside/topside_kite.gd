class_name TopsideKite extends Node3D
# Kit's kite. Take the string: it flies where you look, the wind argues, and a camera on its spine takes a picture of the
# whole island if you get it high enough over the crater. Kit has always wanted one of those.

signal photographed

const LINE := 46.0
## The camera's trigger is a clothes peg. It goes off when the string is this steep and pulls the right way.
const STEEP := 0.72

## With two the other one waits their turn, and sees it fly. Whoever flies it, both get the picture.
class KiteString extends Interactable:
	var by: Player
	func prompt(player: Player) -> String:
		return Coop.wait_for_them() if is_instance_valid(by) and by != player else super(player)

var held := false
var photo: Texture2D
## Its picture has been taken, and is held up to whoever sits at this machine.
var shown := false
var _hold := KiteString.new()
var _said := 0.0
var _at := Vector3(0, 0.4, 0)
var _speed := Vector3.ZERO
var _kite := Node3D.new()
var _tail: Array[MeshInstance3D] = []
## How it lies in the grass when nobody holds it, and its tail with it.
var _rest: Transform3D
var _tail_at: Array[Vector3] = []
var _string := MeshInstance3D.new()
var _lines := ImmediateMesh.new()
var _player: Player
var _good := 0.0
var _time := 0.0
var _hum: AudioStreamPlayer3D
var _album: CanvasLayer

func _ready() -> void:
	_hold.name = "String"
	_hold.verb = "Fly Kit's kite"
	_hold.position = Vector3(0, 1.0, 0)
	_hold.used.connect(_on_string)
	add_child(_hold)
	Game.flag_changed.connect(func(id: StringName, on: Variant) -> void:
		if id == &"topside_photo" and on and held:
			_take_picture())
	_kite.top_level = true
	add_child(_kite)
	_build()
	_string.top_level = true
	_string.mesh = _lines
	_string.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var thread := StandardMaterial3D.new()
	thread.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	thread.albedo_color = Color("e8dcc0")
	_string.material_override = thread
	add_child(_string)
	_at = global_position + Vector3(1.4, 0.5, 0.6)
	_rest = Transform3D(Basis.from_euler(Vector3(-1.3, 0.6, 0.2)), _at)
	_stake()
	_lie_down()
	_hum = TopsideSound.loop("kite", _kite, -10.0, 9.0)

## What the string is pegged to.
func _stake() -> void:
	_box(Vector3(0.05, 1.7, 0.05), Vector3(0, 0.38, 0), "wood", self)
	_box(Vector3(0.18, 0.04, 0.04), Vector3(0, 1.13, 0), "wood", self)

## Flat on the ground, as soon as there is any to feel for.
func _lie_down() -> void:
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var ground := func(at: Vector3) -> Vector3:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 2.5, 1))
		return hit.position if hit else at
	var way := Vector3(0.45, 0, 0.9).normalized()
	var mid: Vector3 = _rest.origin
	var side := way.cross(Vector3.UP)
	var down: Vector3 = ground.call(mid + way) - ground.call(mid - way * 0.7)
	var over: Vector3 = ground.call(mid + side * 0.7) - ground.call(mid - side * 0.7)
	var up := over.cross(down).normalized()
	up = up if up.y > 0.0 else -up
	# It lies on its camera, spine down
	var b := Basis(over.normalized(), -down.normalized(), Vector3.ZERO)
	b.z = up
	b.x = b.y.cross(b.z).normalized()
	b.y = b.z.cross(b.x).normalized()
	_rest = Transform3D(b, (ground.call(mid) as Vector3) + up * 0.06)
	for i in _tail.size():
		var at: Vector3 = ground.call(_rest * Vector3(0, -1.05 - i * 0.34, 0))
		_tail_at.append(_rest.affine_inverse() * (at + Vector3.UP * 0.012))
	if not held:
		_at = _rest.origin

func _on_string(who: Player) -> void:
	if held and is_instance_valid(_player) and who != _player:
		return
	_take_string(null if held else who)
	Coop.tell(self, &"string", _slot())
	if held:
		Game.set_flag(&"topside_kite")

## Which of the two has it, or -1.
func _slot() -> int:
	return Coop.number(_player) if held and is_instance_valid(_player) else -1

func coop_told(_what: StringName, value: Variant) -> void:
	_said = 0.0
	if value is int and value != _slot():
		_take_string(null)
		for p in Coop.players():
			if Coop.number(p) == value:
				_take_string(p)

func _take_string(who: Player) -> void:
	held = who != null
	_player = who
	_hold.by = who
	_hold.verb = "Peg the string down" if held else "Fly Kit's kite"
	_good = 0.0
	if held:
		_speed = Vector3.UP * 9.0
		TopsideSound.once("flap", _kite, 0.0, 12.0)

func _physics_process(delta: float) -> void:
	_time += delta
	var hand := global_position + Vector3.UP * 1.15
	if held:
		_said += delta
		if not _still_flies():
			_take_string(null)
			Coop.tell(self, &"string", -1)
			return
		if Coop.together() and Coop.host and _said > 1.0:
			_said = 0.0
			Coop.tell(self, &"string", _slot(), true)
		var eyes: Node3D = (_player as CoopPartner).eyes if _player is CoopPartner else _player.view.camera
		hand = eyes.global_position + eyes.global_basis * Vector3(0.25, -0.35, -0.5)
		# The use point follows the hand, so that letting go is always in reach
		_hold.global_position = eyes.global_position + _player.view.forward() * 1.2
		var want := _player.view.forward()
		want.y = clampf(want.y, 0.10, 0.96)
		var gust := Vector3(sin(_time * 1.3) + sin(_time * 2.9) * 0.5, sin(_time * 1.9 + 2.0) * 0.6, cos(_time * 1.1)) * 2.6
		var goal := hand + want.normalized() * LINE + gust
		_speed += ((goal - _at) * 2.6 - _speed * 1.9) * delta
		_at += _speed * delta
		var out := _at - hand
		if out.length() > LINE:
			_at = hand + out.normalized() * LINE
		_look_for_picture(hand, delta)
	else:
		_hold.position = Vector3(0, 1.0, 0)
		_at = _at.move_toward(_rest.origin, 14.0 * delta)
		_speed = Vector3.ZERO
	_pose(hand)

## The host says when it is let go; a guest who hears nothing more of it lets it go too.
func _still_flies() -> bool:
	if not is_instance_valid(_player):
		return false
	return _said < 4.0 if Coop.guest else _player.global_position.distance_to(global_position) <= 24.0 and not Game.in_combat()

func _look_for_picture(hand: Vector3, delta: float) -> void:
	var up := (_at - hand).normalized()
	_good = _good + delta if up.y > STEEP else maxf(_good - delta, 0.0)
	if _good > 2.2 and not Game.flag(&"topside_photo"):
		Game.set_flag(&"topside_photo")

func _pose(hand: Vector3) -> void:
	_kite.global_position = _at
	var down := hand - _at
	var lying := not held and _at.is_equal_approx(_rest.origin)
	if not lying:
		var side := _speed.slide(down.normalized())
		_kite.global_basis = Basis.looking_at(down.normalized(), (Vector3.UP + side * 0.06).normalized())
	else:
		_kite.global_basis = _rest.basis
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var sag := 1.6 if held else 0.1
	for i in 25:
		var t := i / 24.0
		_lines.surface_add_vertex(hand.lerp(_at, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t))
	_lines.surface_end()
	for i in _tail.size():
		var wave := Vector3(sin(_time * 5.0 - i * 0.9) * 0.10 * i, 0.0, cos(_time * 4.2 - i * 0.8) * 0.07 * i) if held else Vector3.ZERO
		_tail[i].position = _tail_at[i] if lying and _tail_at else Vector3(0, -1.05 - i * 0.34, 0.03) + wave
	if _hum:
		_hum.volume_db = lerpf(-30.0, -7.0, clampf(_speed.length() / 14.0, 0.0, 1.0)) if held else -60.0

func _build() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := [Vector3(0, 0.75, 0), Vector3(0.72, 0.18, 0.05), Vector3(0, -1.0, 0), Vector3(-0.72, 0.18, 0.05), Vector3(0, 0.18, -0.07)]
	var inks := [Color("e2502e"), Color("f0b63a"), Color("e2502e"), Color("f0b63a")]
	for i in 4:
		for v: Vector3 in [points[i], points[(i + 1) % 4], points[4]]:
			st.set_color(inks[i])
			st.add_vertex(v)
	st.generate_normals()
	var sail := MeshInstance3D.new()
	sail.mesh = st.commit()
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.backlight_enabled = true
	cloth.backlight = Color(0.5, 0.3, 0.15)
	cloth.roughness = 0.9
	sail.material_override = cloth
	_kite.add_child(sail)
	for part: Array in [[Vector3(0.018, 1.75, 0.018), Vector3(0, -0.12, 0.02), "wood"], [Vector3(1.44, 0.016, 0.016), Vector3(0, 0.18, 0.05), "wood"], [Vector3(0.11, 0.08, 0.09), Vector3(0, -0.3, -0.09), "leather"], [Vector3(0.04, 0.04, 0.05), Vector3(0, -0.3, -0.15), "brass"]]:
		_box(part[0], part[1], part[2], _kite)
	for i in 9:
		_tail.append(_box(Vector3(0.22, 0.09, 0.01), Vector3.ZERO, ["paint_red", "paint_cream", "paint_teal"][i % 3], _kite))

func _box(size: Vector3, at: Vector3, paint: String, parent: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = at
	m.material_override = WorldMaterials.find(paint)
	parent.add_child(m)
	return m

# ---- the picture -------------------------------------------------------

func _take_picture() -> void:
	shown = true
	Sfx.play(&"switch", _kite.global_position, 6.0)
	Fx.flash(_at, Color.WHITE, 6.0, 40.0, 0.12)
	# A machine that draws nothing would wait for ever for the picture
	if DisplayServer.get_name() == "headless":
		return
	var view := SubViewport.new()
	view.size = Vector2i(1024, 1024)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.msaa_3d = Viewport.MSAA_4X
	add_child(view)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.fov = 48.0
	cam.far = 2000.0
	cam.look_at_from_position(Vector3(-4, 385, 6), Vector3(-4, 0, 5), Vector3(0, 0, -1))
	cam.make_current()
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot := view.get_texture().get_image()
	view.queue_free()
	shot.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	shot.adjust_bcs(1.05, 1.1, 0.55)
	photo = ImageTexture.create_from_image(shot)
	photographed.emit()
	await get_tree().create_timer(1.1, false).timeout
	_show_picture()

## Held up in front of you for as long as it takes to notice.
func _show_picture() -> void:
	_album = CanvasLayer.new()
	_album.layer = 4
	add_child(_album)
	var card := Panel.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("efe7d4")
	paper.shadow_size = 18
	paper.shadow_color = Color(0, 0, 0, 0.45)
	card.add_theme_stylebox_override("panel", paper)
	card.size = Vector2(430, 500)
	card.pivot_offset = card.size / 2.0
	_album.add_child(card)
	var pic := TextureRect.new()
	pic.texture = photo
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.position = Vector2(22, 22)
	pic.size = Vector2(386, 386)
	card.add_child(pic)
	var note := Label.new()
	note.text = "Our island. K."
	note.position = Vector2(26, 428)
	note.add_theme_color_override("font_color", Color("3a3026"))
	note.add_theme_font_size_override("font_size", 30)
	card.add_child(note)
	var screen := get_viewport().get_visible_rect().size
	card.position = Vector2(screen.x * 0.5 - 215, screen.y + 40)
	card.rotation = 0.12
	var t := create_tween()
	t.tween_property(card, "position:y", screen.y * 0.5 - 260, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(card, "rotation", -0.04, 0.9)
	t.tween_interval(6.5)
	t.tween_property(card, "position:y", screen.y + 60, 0.6).set_ease(Tween.EASE_IN)
	t.tween_callback(_album.queue_free)
