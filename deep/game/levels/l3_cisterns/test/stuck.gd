extends SceneTree
# Every piece of floor a body could land on must lead on to the lake, on foot, by a crawl or by a drop.
# run.sh headless --script res://levels/l3_cisterns/test/stuck.gd
# What it lists can still be left by swimming, jumping or the grapple: look at each by hand.

const HERE := "res://levels/l3_cisterns/"
const GOAL := Vector3(0, 23.2, 88)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var nav: NavigationMesh = load(HERE + "nav.res")
	var map := WorldNav.add(stage, nav)
	var level: Node = (load(HERE + "l3_cisterns.tscn") as PackedScene).instantiate()
	var links := level.get_node("Links")
	level.remove_child(links)
	links.owner = null
	stage.add_child(links)
	level.free()
	await WorldNav.ready(map, nav, self)
	for i in 120:
		await physics_frame
	# Islands: polygons that share a corner
	var at := nav.get_vertices()
	var parent := {}
	var root_of := func(k: Variant) -> Variant:
		while parent[k] != k:
			k = parent[k]
		return k
	for p in nav.get_polygon_count():
		var first: Variant = null
		for v in nav.get_polygon(p):
			var k := Vector3i((at[v] * 20.0).round())
			if not parent.has(k):
				parent[k] = k
			if first == null:
				first = k
			else:
				parent[root_of.call(k)] = root_of.call(first)
	var islands := {}
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		var middle := Vector3.ZERO
		var area := 0.0
		for i in poly.size():
			middle += at[poly[i]] / poly.size()
			if i > 1:
				area += (at[poly[i - 1]] - at[poly[0]]).cross(at[poly[i]] - at[poly[0]]).length() * 0.5
		var key: Variant = root_of.call(Vector3i((at[poly[0]] * 20.0).round()))
		var row: Array = islands.get(key, [0.0, middle, 0.0])
		if area > row[2]:
			row[1] = middle
			row[2] = area
		row[0] += area
		islands[key] = row
	var bad := 0
	for key: Variant in islands:
		var row: Array = islands[key]
		if row[0] > 0.8 and WorldNav.gap(map, row[1], GOAL) > 1.5:
			bad += 1
			print("STUCK %.1f m2 round %s" % [row[0], (row[1] as Vector3).snapped(Vector3.ONE * 0.1)])
	print("STUCK: %d of %d pieces of floor do not lead to the lake" % [bad, islands.size()])
	quit()
