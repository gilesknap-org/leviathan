extends Node

const Looks := preload("res://enemies/creature_looks.gd")

func run() -> Array[String]:
	var bad: Array[String] = []
	var rows := [{"weight": 0}, {"weight": 1}, {"weight": 2, "levels": ["yard"]}]
	var counts := [0, 0, 0]
	seed(783)
	var first := randi()
	seed(783)
	for i in 1000:
		var key := "Gate/Roof/%d" % i
		var look := Looks.pick(rows, &"yard", key)
		counts[look] += 1
		if look != Looks.pick(rows, &"yard", key) or Looks.pick(rows, &"hall", key) != 1:
			bad.append("unstable choice or wrong level")
			break
	if counts[0] or counts[2] < 600 or counts[2] > 740 or first != randi():
		bad.append("wrong weights or gameplay RNG changed %s" % [counts])
	if Looks.pick([], &"yard", "empty") != -1:
		bad.append("empty catalogue changed the default")
	if Looks.choose(&"host", &"l1_station", "Play/CommonFight/wave/2/2") != Looks.named(&"host", "4"):
		bad.append("scaled wave lost the second miner")
	if Looks.choose(&"host", &"heights", "Play/FightDinner/Host0") != Looks.named(&"host", "10"):
		bad.append("fixed resident lost its costume")
	if Looks.named(&"host", "unknown") != -1:
		bad.append("unknown look was not plain")
	var zone := EncounterZone.new()
	add_child(zone)
	var e := Host.new()
	e.model.look = 1
	zone.add_child(e)
	e.set_physics_process(false)
	zone._survivors.append(e)
	var saved: Variant = JSON.parse_string(JSON.stringify(zone.save_state()))
	var base := Host.new()
	base.model.look = -1
	add_child(base)
	base.set_physics_process(false)
	var plain := base.model.skin_mesh("body").get_active_material(0)
	var dyed := e.model.skin_mesh("body").get_active_material(0)
	if not plain or not dyed or plain == dyed or _colour(plain) == _colour(dyed):
		bad.append("tint absent or leaked to another miner")
	if base.model.hitboxes.size() != e.model.hitboxes.size():
		bad.append("looks changed the number of hitboxes")
	else:
		for i in base.model.hitboxes.size():
			var a := base.model.hitboxes[i]
			var b := e.model.hitboxes[i]
			if a.part != b.part or a.multiplier != b.multiplier or a.global_transform != b.global_transform:
				bad.append("look moved %s" % a.part)
	# Stand in for two future hair meshes on the rider's existing damage split.
	var head := base.model.skin_mesh("head")
	for label: String in ["crop", "curls"]:
		var cap := head.duplicate() as MeshInstance3D
		cap.name = "head__hair__" + label
		head.get_parent().add_child(cap)
	Looks.dress(base.model.skeleton, {"parts": {"hair": "crop"}})
	var cap := base.model.skin_mesh("head__hair__crop")
	if not cap or not cap.visible or base.model.skin_mesh("head__hair__curls").visible:
		bad.append("wrong hair selected")
	base.model.detach(&"head", Vector3.UP)
	if cap and cap.visible:
		bad.append("hair left behind")
	base.model.restore(&"head")
	if cap and not cap.visible:
		bad.append("hair not restored")
	zone.free()
	var again := EncounterZone.new()
	add_child(again)
	saved.left.append(["host", 3.0, 0.0, 0.0, 0.0])
	again.load_state(saved)
	if again._survivors.size() != 2 or again._survivors[0].model.look != 1 or again._survivors[1].model.look != -1:
		bad.append("a saved survivor changed or an old save failed")
	again.free()
	base.free()
	return bad


func _colour(paint: Material) -> Color:
	return paint.albedo_color if paint is BaseMaterial3D else paint.get_shader_parameter(&"tint")
