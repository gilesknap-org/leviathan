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
	var plain := base.model.skin_mesh("body").get_active_material(0) as BaseMaterial3D
	var dyed := e.model.skin_mesh("body").get_active_material(0) as BaseMaterial3D
	if not plain or not dyed or plain == dyed or plain.albedo_color == dyed.albedo_color:
		bad.append("tint absent or leaked to another miner")
	if base.model.hitboxes.size() != e.model.hitboxes.size():
		bad.append("looks changed the number of hitboxes")
	else:
		for i in base.model.hitboxes.size():
			var a := base.model.hitboxes[i]
			var b := e.model.hitboxes[i]
			if a.part != b.part or a.multiplier != b.multiplier or a.global_transform != b.global_transform:
				bad.append("look moved %s" % a.part)
	zone.free()
	var again := EncounterZone.new()
	add_child(again)
	saved.left.append(["host", 3.0, 0.0, 0.0, 0.0])
	again.load_state(saved)
	if again._survivors.size() != 2 or again._survivors[0].model.look != 1:
		bad.append("a saved survivor changed or an old save failed")
	again.free()
	base.free()
	return bad
