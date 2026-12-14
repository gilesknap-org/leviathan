extends SceneTree

const Fleet = preload("res://paper_fleet.gd")
const Campaign = preload("res://campaign.gd")

func _init() -> void:
	var layer := CanvasLayer.new()
	var fleet := Fleet.new()
	root.add_child(layer)
	root.add_child(fleet)
	fleet.setup(layer)
	assert(Campaign.ROUTE.size() == Fleet.SHEETS.size())
	for region in Campaign.ROUTE:
		var room := Campaign.create(Campaign.ROUTE.find(region))
		var sheet: Array = Fleet.SHEETS[region]
		room.stage = sheet[0]
		if region == "highstreet":
			room.pose = room.goal
		var pair: PackedVector2Array = room.checkpoint()
		for role in 2:
			fleet.present(region,room,pair,role,true)
			assert(not fleet.reading.visible, region)
			var route := []
			if region == "grove":
				route = [Vector2(-14,3),Vector2(-28,0)]
			if region == "highstreet" and role == 0:
				route = [Vector2(4,12)]
			if region == "lowstreet" and role == 0:
				route = [Vector2(4,9)]
			route.append(sheet[role+1])
			for target: Vector2 in route:
				for step in 300:
					if pair[role].distance_to(target)<.09:
						break
					pair[role] = room.move(pair[role],pair[role].direction_to(target)*.08,role)
			assert(pair[role].distance_to(sheet[role+1]) < Fleet.REACH, "%s %d %s" % [region,role,pair[role]])
		room.tick(pair)
		assert(room.stage == sheet[0] and not room.victory, region)
		for role in 2:
			fleet.present(region,room,pair,role,true)
			assert(fleet.visible and fleet.reading.text == sheet[role+3]+"\n"+sheet[5])
			var apart := pair.duplicate()
			apart[1-role] = room.checkpoint()[1-role]
			fleet.present(region,room,apart,role,true)
			assert(fleet.reading.visible and not fleet.reading.text.ends_with(sheet[5]))
			fleet.present(region,room,pair,role,false)
			assert(fleet.reading.text.begins_with(sheet[role+3]) and not fleet.reading.text.ends_with(sheet[5]))
			fleet.clear()
			assert(not fleet.visible and not fleet.reading.visible)
			fleet.present(region,room,pair,role,true)
			assert(fleet.reading.text.ends_with(sheet[5]))
			fleet.present("horizon",room,pair,role,true)
			assert(not fleet.visible and fleet.reading.text.is_empty())
			fleet.present(region,room,room.checkpoint(),role,true)
			assert(not fleet.reading.visible and fleet.reading.text.is_empty())
	quit()
