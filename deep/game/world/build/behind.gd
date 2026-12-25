extends SceneTree
# What can be seen from behind, where it has no surface: from every place somebody can stand, hang or ride, rays go out all round, and whatever
# they meet first from its unseen side is told, with where from.
#   run.sh headless --script res://world/build/behind.gd -- l1_station [two] [box=x0,y0,z0,x1,y1,z1 ...] [air=... ...] [rays=500]
#   box: stand anywhere in it (from the walking map)    air: hang or ride anywhere in it

func _process(_delta: float) -> bool:
	if not root.has_node(^"Behind"):
		var look: Node = load("res://world/build/behind_look.gd").new()
		look.name = "Behind"
		root.add_child(look)
	return false
