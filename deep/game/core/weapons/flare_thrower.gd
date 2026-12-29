class_name FlareThrower extends Node
# Throws flares with a real arc.

const SPEED := 13.0
## When the drawn throw lets go: `release` in fp_flare.json over the rate in WeaponHands.GESTURES.
const RELEASE := 0.3

var arsenal: Arsenal

func setup(owner_arsenal: Arsenal) -> void:
	arsenal = owner_arsenal

func throw() -> bool:
	if Game.loadout.flares <= 0:
		Sfx.play(&"ui_deny")
		return false
	Game.loadout.flares -= 1
	Game.loadout.learn([&"threw_flare"])
	Game.loadout.changed.emit()
	arsenal.gesture(&"flare")
	Sfx.play(&"flare_strike")
	get_tree().create_timer(RELEASE, false, true).timeout.connect(_let_go)
	return true

func _let_go() -> void:
	if not is_inside_tree():
		return
	var player := arsenal.player
	var data := arsenal.info(&"flare")
	var flare := Flare.new()
	flare.burn_time = data.vent_time
	flare.reach = data.reach
	flare.incendiary = arsenal.has_effect(&"flare", &"incendiary")
	flare.thrower = player
	var ahead := player.view.forward()
	player.get_parent().add_child(flare)
	flare.global_position = player.view.aim_origin() + ahead * 0.35 + player.view.camera.global_basis.x * -0.2
	flare.reset_physics_interpolation()
	flare.linear_velocity = ahead * SPEED + Vector3.UP * 2.2 + player.velocity * 0.5
	flare.angular_velocity = player.view.camera.global_basis.x * -11.0
