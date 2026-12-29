extends Node
# Every entry uses the very same sac, even when a peer supplies a look after spawn.
const Looks := preload("res://enemies/creature_looks.gd")

func run() -> Array[String]:
	var bad: Array[String] = []
	var e := Spitter.new()
	e.model.look = -1
	add_child(e)
	e.set_physics_process(false)
	var model := e.model
	var skin := model.skin_mesh("sac")
	var mantle := model.skin_mesh("mantle")
	var timber := model.skin_mesh("body__brace__timber")
	var chalk := model.skin_mesh("body__deposit__chalk")
	if not (skin and mantle and timber and chalk):
		e.free()
		return ["spitter wardrobe mesh missing"]
	if not mantle.visible or timber.visible or chalk.visible:
		bad.append("legacy spawn did not use the plain skin")
	var cases := [
		["l2_workings", "Play/FightSpitter/Spitter0", "prop_shoe"],
		["l2_workings", "Play/FightPump/wave/1/1", "plain"],
		["l3_cisterns", "Play/Threads/Spitter0", "chalk"],
		["topside", "Play/RigFight/wave/2/1", "plain"],
		["l4_fever", "Play/Welcome/wave/2/1", "chalk"],
		["garden", "Play/Defend/wave/1/1", "chalk"],
		["l5_engine", "Play/FightShelf/wave/2/1", "chalk"],
		["l1_station", "Play/PumpFight/wave/1/1", "plain"]
	]
	for wave in [1, 3]:
		for n in [1, 2]:
			cases.append(["l2_workings", "Play/FightStoreHall/wave/%d/%d" % [wave,n], "prop_shoe"])
	for c in cases:
		var look := Looks.label(&"spitter", Looks.choose(&"spitter", c[0], c[1]))
		model.receive_look(look)
		if look != c[2] or (look == "prop_shoe") != timber.visible or timber.visible == mantle.visible \
				or (look == "chalk") != chalk.visible or skin != model.skin_mesh(model.info.sac_mesh):
			bad.append("wrong spitter mesh at %s" % c[1])
		if model.info.spit.tell != 0.8 or model.info.spit.contact != 0.88 or model.info.muzzle_bone != "nozzle":
			bad.append("spit tell or nozzle changed")
		skin.hide()
		if not model.skin_mesh("body").visible:
			bad.append("cup disappeared with the sac")
		skin.show()
	e.free()
	return bad
