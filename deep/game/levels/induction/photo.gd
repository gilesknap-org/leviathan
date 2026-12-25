class_name InductionPhoto extends CoopPiece
# A camera that goes off when both players stand still on its marks, one on each.

signal done
## The shutter has gone, on this machine.
signal flashed

const Doll := preload("res://levels/induction/doll.gd")
const WAIT := 2.4
const NEAR := 0.75
## From the flash to what comes after it.
const AFTER := 2.5

var marks: Array[Vector3] = []
## Seconds both have stood there.
var held := 0.0
var taken := false
var _since := 0.0

func state() -> Variant:
	return [snappedf(held, 0.1), taken]

func save_state() -> Variant:
	return null

func take(value: Variant, now: bool) -> void:
	held = value[0]
	if value[1] and not taken:
		taken = true
		if not now:
			_flash()

func posed() -> bool:
	var both := Pair.players()
	if both.size() < 2:
		return false
	var on := [false, false]
	for p in both:
		if not Pair.is_up(p) or p.velocity.length() > 0.6:
			return false
		for i in 2:
			on[i] = on[i] or to_global(marks[i]).distance_to(p.global_position) < NEAR
	return on[0] and on[1]

func run(delta: float) -> void:
	if taken:
		_since += delta
		if _since >= AFTER and _since - delta < AFTER:
			done.emit()
		return
	held = held + delta if posed() else 0.0
	if held >= WAIT:
		taken = true
		_flash()

## The picture itself, taken on each machine for its own certificate.
static var picture: ImageTexture

func _flash() -> void:
	var eye := to_global((marks[0] + marks[1]) * 0.5 + Vector3(0, 1.8, -3.5))
	Sfx.play(&"switch", eye)
	Sfx.play(&"secret")
	feel(0.3, 0.7, 0.2, 20.0)
	flashed.emit()
	await _snap()
	if is_inside_tree() and not Coop.guest:
		Fx.flash(eye, Color("fff6e0"), 14.0, 16.0, 0.6)

## Behind a white screen, two dolls take the players' places for as long as the shutter is open: nobody has a body of
## their own to photograph.
func _snap() -> void:
	picture = null
	if DisplayServer.get_name() == "headless":
		return
	var white := CanvasLayer.new()
	white.layer = 50
	white.process_mode = Node.PROCESS_MODE_ALWAYS
	var sheet := ColorRect.new()
	sheet.color = Color("fff6e0")
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.add_child(sheet)
	add_child(white)
	var hidden: Array[Node3D] = []
	var dolls: Array[Node3D] = []
	for p in Pair.players():
		if p is CoopPartner and p.diver:
			hidden.append(p.diver)
			p.diver.hide()
		var doll := Doll.new()
		add_child(doll)
		doll.stand(Pair.slot_of(p))
		doll.position = marks[0] if to_global(marks[0]).distance_to(p.global_position) < to_global(marks[1]).distance_to(p.global_position) else marks[1]
		dolls.append(doll)
	var film := SubViewport.new()
	film.size = Vector2i(720, 540)
	film.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var lens := Camera3D.new()
	lens.fov = 56.0
	lens.cull_mask = 0xFFFFF & ~WeaponHands.LAYER
	film.add_child(lens)
	add_child(film)
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("fff0d8")
	bulb.light_energy = 2.2
	bulb.omni_range = 9.0
	bulb.position = (marks[0] + marks[1]) * 0.5 + Vector3(0.5, 2.0, -2.7)
	add_child(bulb)
	var middle := (marks[0] + marks[1]) * 0.5
	lens.look_at_from_position(to_global(middle + Vector3(0, 1.5, -2.7)), to_global(middle + Vector3(0, 1.05, 0)))
	lens.make_current()
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := film.get_texture().get_image()
	if image and not image.is_empty():
		picture = ImageTexture.create_from_image(image)
	film.queue_free()
	bulb.queue_free()
	for doll in dolls:
		doll.queue_free()
	for diver in hidden:
		if is_instance_valid(diver):
			diver.show()
	var fade := white.create_tween()
	fade.tween_property(sheet, "color:a", 0.0, 0.7)
	fade.tween_callback(white.queue_free)
