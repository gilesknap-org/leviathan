extends SceneTree
# Brings the artist's models (res://models/kit, docs/KIT.md) into the world kit under the names layouts use.
# Runs after bake_kit.gd and replaces its stand-ins of the same name. A new model is one line in TABLE.
#   from    model file          place   how its origin becomes ours (see _place)
#   themes  also bake each repaint, as name@theme          parts   nodes saved as pieces of their own: {node: piece}
#   boxes   simple collision instead of the model's own    far     draw distance

const WALL := [[[-2.0, 0.0, -0.4], [2.0, 4.0, 0.0]]]
const TABLE := {
	"wall_panel": {from = "wall_solid", place = "wall", themes = true, boxes = WALL},
	"wall_pipe": {from = "wall_pipes", place = "wall", themes = true, boxes = WALL},
	"wall_concrete": {from = "wall_concrete", place = "wall", boxes = WALL},
	"wall_upper": {from = "wall_upper", place = "wall", themes = true, boxes = WALL}, "wall_upper_window": {from = "wall_upper_window", place = "wall", themes = true},
	"wall_tile": {from = "wall_tiled", place = "wall", boxes = WALL}, "wall_tile_door": {from = "wall_tiled_doorway", place = "wall"}, "floor_white": {from = "floor_tiled"},
	"wall_door": {from = "wall_doorway", place = "wall", themes = true},
	"wall_big": {from = "wall_doorway_big", place = "wall", themes = true},
	"wall_open": {from = "wall_corridor", place = "wall", themes = true},
	"wall_window": {from = "wall_window", place = "wall", themes = true},
	"wall_broken": {from = "wall_breached", place = "wall", themes = true},
	"wall_crawl": {from = "wall_vent", place = "wall", themes = true, parts = {"grille": ""}},
	"corner": {from = "wall_corner", place = "corner"}, "corner_upper": {from = "wall_corner_upper", place = "corner"},
	"floor_plate": {from = "floor_plate"}, "floor_concrete": {from = "floor_concrete"}, "floor_grate": {from = "floor_grating"}, "floor_edge": {from = "floor_edge"},
	"ceil_panel": {from = "ceiling_plain", place = "ceiling"}, "ceil_beam": {from = "ceiling_plain", place = "ceiling"}, "ceil_pipe": {from = "ceiling_open", place = "ceiling"},
	"ceil_light": {from = "ceiling_light", place = "ceiling", parts = {"tube": "ceil_light_tube"}},
	"corridor_straight": {from = "corridor_straight", themes = true, parts = {"tube": "corridor_tube"}},
	"corridor_pipes": {from = "corridor_straight_pipes", themes = true},
	"corridor_corner": {from = "corridor_corner", themes = true}, "corridor_t": {from = "corridor_t", themes = true}, "corridor_cross": {from = "corridor_cross", themes = true},
	"corridor_end": {from = "corridor_end", themes = true}, "corridor_bulkhead": {from = "corridor_bulkhead"},
	"corridor_stairs": {from = "corridor_stairs", themes = true}, "corridor_ramp": {from = "corridor_ramp", themes = true},
	"door_bulkhead": {from = "door_bulkhead", parts = {"leaf_l": "door_bulkhead_l", "leaf_r": "door_bulkhead_r", "lamp_locked": "door_bulkhead_red", "lamp_open": "door_bulkhead_green"}},
	"door_blast": {from = "door_blast", parts = {"leaf_l": "door_blast_l", "leaf_r": "door_blast_r"}},
	"ladder": {from = "ladder"}, "ladder_head": {from = "ladder_head"},
	"duct": {from = "vent_duct_straight"}, "duct_corner": {from = "vent_duct_corner"}, "vent_grille": {from = "vent_grille"},
	"pit_cage": {from = "lift_cage"}, "lift_gate": {from = "lift_gate", parts = {"gate": "lift_gate_bars"}},
	"medicine_cabinet": {from = "medicine_cabinet", parts = {"door": "medicine_door"}},
	# Props that stand in for older pieces of the same use. Everything else in models/props and models/kit comes in under its own name.
	"barrel": {from = "barrel_rusty"}, "bunk": {from = "bunk", place = "turn"}, "locker": {from = "locker_closed"}, "vending": {from = "vending_machine"},
	"mine_cart": {from = "minecart"}, "growth": {from = "growth_medium"}, "egg_sacs": {from = "eggs_small"}, "lamp_flood": {from = "floodlight"},
	"lamp_emergency": {from = "lamp_cage_red"}, "lamp_tube": {from = "lamp_strip", place = "turn"},
	"body_bag": {from = "body_bag"},
	"fan_large": {from = "fan_large", parts = {"blades": "fan_blades"}},
	"pump": {from = "pump", parts = {"shaft": "pump_shaft"}}, "pump_2": {from = "pump_2", parts = {"shaft": "pump_shaft"}}, "pump_3": {from = "pump_3", parts = {"shaft": "pump_shaft"}},
	"switchboard": {from = "switchboard", parts = {"main_switch": "switchboard_lever", "lamps_off": "switchboard_off", "lamps_on": "switchboard_on"}},
}
const FOLDERS := ["res://models/kit/", "res://models/props/"]
# Built by the rock pipeline instead, or already taken above under another name
const SKIP := ["mine_tunnel_", "lift_cage", "minecart.", "lamp_strip", "lamp_cage_red", "barrel_rusty", "locker_closed", "vending_machine", "floodlight", "wall_", "ceiling_", "corridor_", "vent_duct", "floor_tiled", "floor_grating", "body_bag."]
# Parts that turn keep their own origin; the layout puts them back at the place in kit.json ("at")
const TURNING := ["leaf_l", "leaf_r", "blades", "shaft", "main_switch", "door"]
# What each theme paints over the teal wainscot and the cream panels. "" keeps the artist's colour.
const THEMES := {
	"teal": ["", ""], "green": ["mat_lower-green", "mat_upper-mint"], "mustard": ["mat_lower-mustard", ""], "red": ["mat_steel_painted_red", "mat_steel_painted_grey"],
	"orange": ["mat_lower-orange", "mat_steel_painted_grey"], "raw": ["mat_steel_bare", "mat_steel_painted_grey"], "white": ["tile_green", "tile_white"],
}
const LAMPS := {"mat_emissive_warm": "lamp_glass", "mat_emissive_cold": "lamp_glass", "mat_emissive_red": "lamp_red", "mat_emissive_green": "lamp_green", "mat_glass": "glass"}

var table: Dictionary
var _own := {}

func _init() -> void:
	table = JSON.parse_string(FileAccess.get_file_as_string("res://world/kit/kit.json"))
	var count := 0
	var rows := TABLE.duplicate()
	for folder: String in FOLDERS:
		for file in ResourceLoader.list_directory(folder):
			var id := file.get_basename()
			if file.ends_with(".glb") and not rows.has(id) and not SKIP.any(func(s: String) -> bool: return file.begins_with(s)):
				rows[id] = {from = id}
	for id: String in rows:
		var row: Dictionary = rows[id]
		var path: String = FOLDERS[0] + row.from + ".glb"
		if not ResourceLoader.exists(path):
			path = FOLDERS[1] + row.from + ".glb"
		if not ResourceLoader.exists(path):
			push_warning("no model " + path)
			continue
		var scene := load(path) as PackedScene
		if scene == null:
			push_error("%s is not imported yet: run.sh import first" % path)
			continue
		var top := scene.instantiate()
		var parts: Dictionary = row.get("parts", {})
		for node: String in parts:
			if parts[node]:
				var part := top.find_child(node, true, false) as Node3D
				# Leaves turn about their own origin; lamps stay where the model has them
				var home := _place(row.get("place", "")) * _to_top(part, top)
				_bake(part, Transform3D.IDENTITY if node in TURNING else home, [], parts[node], "", row)
				table[parts[node]].at = _list(home.origin)
				count += 1
		for theme: String in ([""] + THEMES.keys() if row.get("themes", false) else [""]):
			_bake(top, _place(row.get("place", "")), parts.keys(), id, theme, row)
			count += 1
		top.free()
	var f := FileAccess.open("res://world/kit/kit.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(table, "", true))
	print("adopted: %d pieces" % count)
	quit()

## Theirs: the cell's centre, walls on its -Z edge. Ours: a wall stands at its own foot on the grid line and faces -Z, a corner stands on
## the corner, a ceiling hangs from the storey line.
func _place(kind: String) -> Transform3D:
	match kind:
		"wall":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -2))
		"corner":
			return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-2, 0, -2))
		"ceiling":
			return Transform3D(Basis.IDENTITY, Vector3(0, -4, 0))
		"turn":
			return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO)
	return Transform3D.IDENTITY

func _to_top(node: Node3D, top: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != top and n is Node3D:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf

func _bake(top: Node3D, place: Transform3D, skip: Array, id: String, theme: String, row: Dictionary) -> void:
	var groups := {}
	_own.clear()
	var solid := PackedVector3Array()
	_walk(top, place, skip, groups, solid)
	var maker := ImporterMesh.new()
	var tris := 0
	for key: String in groups:
		var mat := _material(key, theme)
		var a: Array = groups[key]
		if key in row.get("flip", []):
			_turn_out(a)
		tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, _own[key] if _own.has(key) else WorldMaterials.find(mat), mat)
	maker.generate_lods(40.0, 60.0, [])
	var mesh := maker.get_mesh()
	var file := "res://world/kit/" + id + ("-" + theme if theme else "")
	ResourceSaver.save(mesh, file + ".res", ResourceSaver.FLAG_COMPRESS)
	if FileAccess.file_exists(file + ".shape.res"):
		DirAccess.remove_absolute(file + ".shape.res")
	var box := mesh.get_aabb()
	var entry := {lo = _list(box.position), hi = _list(box.end), far = row.get("far", 0.0), tris = tris}
	if row.has("boxes"):
		entry.boxes = row.boxes
	else:
		_solids(solid, entry, file)
	table[id + ("@" + theme if theme else "")] = entry

## For a surface modelled inside out.
func _turn_out(a: Array) -> void:
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, index.size(), 3):
		var swap := index[i + 1]
		index[i + 1] = index[i + 2]
		index[i + 2] = swap
	a[Mesh.ARRAY_INDEX] = index
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in n.size():
		n[i] = -n[i]
	a[Mesh.ARRAY_NORMAL] = n

func _list(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

func _walk(node: Node, xf: Transform3D, skip: Array, groups: Dictionary, solid: PackedVector3Array) -> void:
	if node is MeshInstance3D:
		_collect((node as MeshInstance3D).mesh, xf, groups)
	elif node is CollisionShape3D and (node as CollisionShape3D).shape is ConcavePolygonShape3D:
		solid.append_array(xf * ((node as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces())
	for c in node.get_children():
		if c is Node3D and not String(c.name) in skip:
			_walk(c, xf * (c as Node3D).transform, skip, groups, solid)

func _collect(mesh: Mesh, xf: Transform3D, groups: Dictionary) -> void:
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var name := String((mesh as ArrayMesh).surface_get_name(s))
		var mat := mesh.surface_get_material(s)
		if mat and mat.resource_name:
			name = mat.resource_name
		if name.begins_with("own_"):
			_own[name] = _drawn(name, mat)
		a[Mesh.ARRAY_VERTEX] = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		a[Mesh.ARRAY_NORMAL] = Transform3D(xf.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		for i in range(0, t.size(), 4):
			var v := xf.basis * Vector3(t[i], t[i + 1], t[i + 2])
			t[i] = v.x
			t[i + 1] = v.y
			t[i + 2] = v.z
		a[Mesh.ARRAY_TANGENT] = t if t.size() else null
		if not groups.has(name):
			groups[name] = a
			continue
		var into: Array = groups[name]
		var base := (into[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
			if into[k] != null and a[k] != null:
				into[k].append_array(a[k])
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in index.size():
			index[i] += base
		into[Mesh.ARRAY_INDEX].append_array(index)

## Posters, signs, dials and screens bring their own picture.
func _drawn(name: String, from: Material) -> Material:
	var m := (from as BaseMaterial3D).duplicate() as BaseMaterial3D
	m.vertex_color_use_as_albedo = false
	m.resource_name = name
	if m.emission_enabled:
		m.emission_energy_multiplier = 1.2
	return m

func _material(key: String, theme: String) -> String:
	if theme and key == "mat_steel_painted_teal" and THEMES[theme][0]:
		return THEMES[theme][0]
	if theme and key == "mat_steel_painted_cream" and THEMES[theme][1]:
		return THEMES[theme][1]
	return LAMPS.get(key, key)

## Their collision is one mesh of separate boxes and hulls: boxes become box shapes, the rest stays a mesh.
func _solids(faces: PackedVector3Array, entry: Dictionary, file: String) -> void:
	var owner_of := {}
	var parent: Array[int] = []
	var ids := PackedInt32Array()
	for v in faces:
		var key := v.snapped(Vector3.ONE * 0.0005)
		if not owner_of.has(key):
			owner_of[key] = parent.size()
			parent.append(parent.size())
		ids.append(owner_of[key])
	var root_of := func(i: int) -> int:
		while parent[i] != i:
			i = parent[i]
		return i
	for i in range(0, ids.size(), 3):
		var r: int = root_of.call(ids[i])
		parent[root_of.call(ids[i + 1])] = r
		parent[root_of.call(ids[i + 2])] = r
	var bodies := {}
	for i in range(0, ids.size(), 3):
		var r: int = root_of.call(ids[i])
		if not bodies.has(r):
			bodies[r] = PackedVector3Array()
		bodies[r].append_array(faces.slice(i, i + 3))
	var boxes := []
	var rest := PackedVector3Array()
	for r: int in bodies:
		var points: PackedVector3Array = bodies[r]
		var box := AABB(points[0], Vector3.ZERO)
		for p in points:
			box = box.expand(p)
		var square := true
		for p in points:
			var q := (p - box.position) / box.size.max(Vector3.ONE * 0.0001)
			for k in 3:
				square = square and (q[k] < 0.01 or q[k] > 0.99)
		if square:
			boxes.append([_list(box.position), _list(box.end)])
		else:
			rest.append_array(points)
	if boxes:
		entry.boxes = boxes
	if rest:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(rest)
		ResourceSaver.save(shape, file + ".shape.res", ResourceSaver.FLAG_COMPRESS)
		entry.shape = true
