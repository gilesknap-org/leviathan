extends SceneTree
# Gives what stands on floors a shade round its foot (shaders/contact.gdshader), as a surface of its own named "contact".
# Runs last of the kit's builders (build.sh kit, adopt, scans).

## How dark. Boxes that stand flat are darkest; under tables and chairs light gets in.
const DARK := {
	"crate_wood": 0.85, "crate_wood_small": 0.8, "crate_stack": 0.85, "crate_steel": 0.8, "crate_wood_broken": 0.7, "reception_desk": 0.85, "counter": 0.8, "stove": 0.8,
	"shelf": 0.55, "desk": 0.55, "cabinet": 0.85, "vending": 0.85, "locker": 0.85, "locker_open": 0.8, "fridge": 0.85, "workbench": 0.6, "generator": 0.7, "pillar": 0.75,
	"table_mess": 0.40, "table_long": 0.35, "bench": 0.45, "chair": 0.75, "chair_fallen": 0.4, "bunk": 0.5, "barrel": 0.75, "sandbags": 0.8, "tarp_covered": 0.7, "rubble": 0.55, "rubble_rock": 0.55, "rock_c": 0.6,
	"radio_transmitter": 0.6, "gas_bottles": 0.6, "gas_bottle": 0.55, "body_bag": 0.6, "shroud": 0.55, "toolbox": 0.5, "ammo_box": 0.5, "boots": 0.4, "vent_duct": 0.5,
	"cable_reel": 0.6, "console": 0.8, "breaker": 0.7, "switchboard": 0.7, "drill_press": 0.6, "lathe_machine": 0.7, "sink": 0.4, "toilet": 0.6, "crate_fish": 0.7,
}
## Round feet, and how much of the piece's width they take
const ROUND := {"rubble": 0.72, "rubble_rock": 0.72, "rock_c": 0.8, "barrel": 0.95, "chair_fallen": 0.7, "body_bag": 0.9, "cable_reel": 0.95, "tarp_covered": 0.95}
## Stands on four thin legs: each foot has a shade of its own, and the seat a wide faint one between them
const LEGS := ["chair"]
const Outline := preload("res://world/build/outline.gd")
const REACH := 0.42
const HEIGHT := 0.34

func _init() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/kit/kit.json"))
	var done := 0
	var shade := WorldMaterials.find("contact")
	assert(shade)
	for piece: String in DARK:
		var path := "res://world/kit/%s.res" % piece
		if not table.has(piece) or not ResourceLoader.exists(path):
			continue
		var mesh := load(path) as ArrayMesh
		for s in range(mesh.get_surface_count() - 1, -1, -1):
			if mesh.surface_get_name(s) == "contact":
				mesh.surface_remove(s)
		var lo := Vector2(table[piece].lo[0], table[piece].lo[2])
		var hi := Vector2(table[piece].hi[0], table[piece].hi[2])
		if table[piece].get("boxes"):
			lo = Vector2.INF
			hi = -Vector2.INF
			for b: Array in table[piece].boxes:
				if b[0][1] < 0.3:
					lo = lo.min(Vector2(b[0][0], b[0][2]))
					hi = hi.max(Vector2(b[1][0], b[1][2]))
			if not lo.is_finite():  # Nothing solid near the floor: the piece's own outline
				lo = Vector2(table[piece].lo[0], table[piece].lo[2])
				hi = Vector2(table[piece].hi[0], table[piece].hi[2])
		var half := (hi - lo) * 0.5 - Vector2.ONE * 0.02
		var is_round := ROUND.has(piece)
		half *= ROUND.get(piece, 1.0)
		if piece in LEGS:
			lo = Vector2.INF
			hi = -Vector2.INF
			for s in mesh.get_surface_count():
				for p: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					if p.y < 0.02:
						lo = lo.min(Vector2(p.x, p.z))
						hi = hi.max(Vector2(p.x, p.z))
			half = (hi - lo) * 0.5 - Vector2.ONE * 0.012
		var box := BoxMesh.new()
		box.size = Vector3(half.x + REACH, (HEIGHT + 0.16) * 0.5, half.y + REACH) * 2.0
		var a := box.get_mesh_arrays()
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var mid := (lo + hi) * 0.5
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var paint := PackedColorArray()
		for i in points.size():
			points[i] += Vector3(mid.x, (HEIGHT - 0.16) * 0.5, mid.y)
			uv.append(mid)
			uv2.append(half)
			paint.append(Color(DARK[piece], float(is_round), 0.75 * float(piece in LEGS)))
		a[Mesh.ARRAY_VERTEX] = points
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_COLOR] = paint
		a[Mesh.ARRAY_TANGENT] = null
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "contact")
		mesh.surface_set_material(mesh.get_surface_count() - 1, shade)
		ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		done += 1
	print("contact: %d pieces" % done)
	# The last of the kit's builders: what cannot be drawn stops here
	var bad := 0
	for file in DirAccess.get_files_at("res://world/kit"):
		var mesh := load("res://world/kit/" + file) as Mesh if file.ends_with(".res") else null
		if mesh and Outline.fault(mesh):
			printerr("FAULT %s %s" % [file, Outline.fault(mesh)])
			bad += 1
	quit(1 if bad else 0)
