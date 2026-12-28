extends SceneTree
# Assembles res://levels/<id>/ from the data written by deep/tools/world/build.py:
#   rock.scn   chunk meshes, collision, occluders        geo.scn  kit, props, scatter, custom meshes and their collision
#   nav.res, nav_walls.res   walkable and wall-crawler navigation; nav_two.res the first for two players, where a way is there for one only
#   <id>.tscn  the level: everything above plus lights, water, decals, effects and gameplay nodes

const FAR_KIT := 95.0
const WALK_ROUND := ["table_mess"]

var id: String
var dir: String
var raw: RawMesh
var data: Dictionary
var kit: Dictionary
var folder: String
var source := NavigationMeshSourceGeometryData3D.new()
var only_one := NavigationMeshSourceGeometryData3D.new()	# what one player walks on and two do not have
var only_two := NavigationMeshSourceGeometryData3D.new()	# and the other way about
var shapes := {}
var skinned := {}
const Outline := preload("res://world/build/outline.gd")
var faulty := false                # something that cannot be drawn: that file is not written, and the build fails

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	id = args[0]
	dir = args[1]
	folder = "res://levels/%s/" % id
	# Without the rock's raw data the walking map comes out with no rock in it
	if not FileAccess.file_exists(dir + "/rock/data.bin"):
		printerr("Error: %s/rock/data.bin is missing. Build the whole level once: build.sh level %s" % [dir, id])
		quit(1)
		return
	data = JSON.parse_string(FileAccess.get_file_as_string(dir + "/level.json"))
	kit = JSON.parse_string(FileAccess.get_file_as_string("res://world/kit/kit.json"))
	raw = RawMesh.new(dir + "/data.bin")
	var started := Time.get_ticks_msec()
	if data.rock == "new" or not FileAccess.file_exists(folder + "rock.scn"):
		_save(_rock(), folder + "rock.scn")
	_save(_geo(), folder + "geo.scn")
	print("geometry %d ms" % (Time.get_ticks_msec() - started))
	_rock_source()
	_navigation()
	await _level()
	print("level %s built in %d ms" % [id, Time.get_ticks_msec() - started])
	quit(1 if faulty else 0)

func _xf(a: Array) -> Transform3D:
	return Transform3D(Vector3(a[0], a[4], a[8]), Vector3(a[1], a[5], a[9]), Vector3(a[2], a[6], a[10]), Vector3(a[3], a[7], a[11]))

func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _own(node: Node, top: Node) -> void:
	for c in node.get_children():
		if c.owner == null:
			c.owner = top
		# Children of an instanced scene belong to that scene
		if c.scene_file_path.is_empty():
			_own(c, top)

func _save(top: Node, path: String) -> void:
	_own(top, top)
	var bad := Outline.faults(top)
	if bad:
		for one in bad:
			printerr("FAULT %s: %s" % [path, one])
		faulty = true
		top.free()
		return
	var packed := PackedScene.new()
	packed.pack(top)
	var err := ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
	if err:
		push_error("Could not save %s: %d" % [path, err])
	top.free()

func _material(over: Dictionary, name: String) -> String:
	return over.get(name, name)

# ---- Rock ----------------------------------------------------------------------------------

func _rock() -> Node3D:
	var top := Node3D.new()
	top.name = "Rock"
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/rock/level.json"))
	var file := RawMesh.new(dir + "/rock/data.bin")
	var swap: Dictionary = {"rock": data.settings.get("rock", "rock")}
	var body := _body("stone", top)
	for c: Dictionary in table.chunks:
		var label := "_".join(PackedStringArray(c.key.map(func(k: float) -> String: return str(int(k)))))
		var at := _v(c.org)
		var m := MeshInstance3D.new()
		m.name = "Chunk_" + label
		m.mesh = file.mesh([c.surface], false, swap)
		m.position = at
		top.add_child(m)
		var hull := file.faces(c.surface.v, c.hull_i)
		if hull.size() >= 3:
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(hull)
			var s := CollisionShape3D.new()
			s.name = "Shape_" + label
			s.shape = shape
			s.position = at
			body.add_child(s)
		if c.has("occ"):
			var o := OccluderInstance3D.new()
			var occ := ArrayOccluder3D.new()
			occ.set_arrays(file.points(c.occ[0]), file.ints(c.occ[1]))
			o.name = "Occluder_" + label
			o.occluder = occ
			o.position = at
			top.add_child(o)
	return top

func _rock_source() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/rock/level.json"))
	var file := RawMesh.new(dir + "/rock/data.bin")
	for c: Dictionary in table.chunks:
		var hull := file.faces(c.surface.v, c.hull_i)
		if hull.size() >= 3:
			source.add_faces(hull, Transform3D(Basis.IDENTITY, _v(c.org)))

func _body(surface: String, top: Node) -> StaticBody3D:
	var found := top.get_node_or_null("Body_" + surface)
	if found:
		return found
	var b := StaticBody3D.new()
	b.name = "Body_" + surface
	b.collision_layer = 1
	b.collision_mask = 0
	b.set_meta(&"surface", StringName(surface))
	top.add_child(b)
	return b

# ---- Kit, props, scatter -------------------------------------------------------------------

func _multi(list: Array, mesh_name: String, far: float, label: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load("res://world/kit/%s.res" % mesh_name.replace("@", "-"))
	mm.instance_count = list.size()
	var middle := Vector3.ZERO
	for a: Array in list:
		middle += Vector3(a[3], a[7], a[11])
	middle = (middle / list.size()).snapped(Vector3.ONE * 0.5)
	# All in one, not one by one: this way it is also kept when nothing renders
	var rows := PackedFloat32Array()
	for a: Array in list:
		var t := _xf(a)
		t.origin -= middle
		var b := t.basis
		rows.append_array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z])
	mm.buffer = rows
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	node.position = middle
	# A level may put its own material on the stones of the kit: L.settings["kit"] = {"scan_boulder_e": "<material>"}
	var skin := mm.mesh.surface_get_material(0)
	var own: String = data.settings.get("kit", {}).get(skin.resource_path.get_file().get_basename(), "") if skin else ""
	if own and mm.mesh.get_surface_count() == 1:
		node.material_override = load("res://world/materials/%s.tres" % own)
	elif own:
		mm.mesh = _in_own_skin(mm.mesh, load("res://world/materials/%s.tres" % own))
	# Too small for anyone to miss their shadows, and there are hundreds: up to 0.5 ms at 4K
	if mesh_name in ["pebbles", "rock_b"] or mesh_name.get_slice("@", 0) in data.settings.get("no_shadow", []):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if far > 0.0:
		node.visibility_range_end = far
		node.visibility_range_end_margin = 4.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return node

## A piece with a shadow on the ground under it keeps that: the level gets a mesh of its own, with only the stone in the level's material
func _in_own_skin(mesh: Mesh, skin: Material) -> Mesh:
	var path := folder + "kit/" + mesh.resource_path.get_file()
	if not skinned.has(path):
		var copy: ArrayMesh = mesh.duplicate()
		copy.surface_set_material(0, skin)
		DirAccess.make_dir_recursive_absolute(folder + "kit")
		ResourceSaver.save(copy, path, ResourceSaver.FLAG_COMPRESS)
		copy.take_over_path(path)
		skinned[path] = copy
	return skinned[path]

func _shape(piece: String) -> Shape3D:
	if not shapes.has(piece):
		shapes[piece] = load("res://world/kit/%s.shape.res" % piece.replace("@", "-"))
	return shapes[piece]

func _add_shape(top: Node, surface: String, shape: Shape3D, xf: Transform3D, label: String) -> void:
	var s := CollisionShape3D.new()
	s.name = label
	s.shape = shape
	s.transform = xf
	_body(surface, top).add_child(s)
	if shape is BoxShape3D:
		var box := BoxMesh.new()
		box.size = (shape as BoxShape3D).size
		source.add_faces(box.get_faces(), xf)
	else:
		source.add_faces(shape.get_debug_mesh().get_faces() if shape is ConvexPolygonShape3D else (shape as ConcavePolygonShape3D).get_faces(), xf)

## A piece that is there for two players only, or for one only: a node of its own, for Coop.prepare() to take out. Navigation
## counts it either way.
func _layered(p: Dictionary, top: Node3D) -> void:
	var piece := Node3D.new()
	piece.name = "%s_%s" % [p.layer.to_pascal_case(), p.mesh.replace("@", "_") if p.mesh else "ramp"]
	piece.add_to_group(p.layer, true)
	top.add_child(piece, true)
	if p.mesh:
		var m := MeshInstance3D.new()
		m.name = "Model"
		m.mesh = load("res://world/kit/%s.res" % p.mesh.replace("@", "-"))
		m.transform = _xf(p.xf)
		piece.add_child(m)
	for b: Dictionary in p.boxes:
		var box := BoxShape3D.new()
		box.size = _v(b.size)
		_add_shape(piece, p.surface, box, _xf(b.xf), "Box")
	if p.shape:
		_add_shape(piece, p.surface, _shape(p.mesh), _xf(p.xf), "Shape")

func _geo() -> Node3D:
	var top := Node3D.new()
	top.name = "Geo"
	var n := 0
	for batch: Dictionary in data.kit:
		var far: float = kit[batch.mesh].far
		top.add_child(_multi(batch.xf, batch.mesh, far, "Kit_%s_%d" % [batch.mesh.replace("@", "_"), n]), true)
		n += 1
	for batch: Dictionary in data.scatter:
		var node := _multi(batch.xf, batch.mesh, batch.far, "Scatter_%s_%d" % [batch.mesh, n])
		if batch.far < 35.0:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		top.add_child(node, true)
		n += 1
		if batch.solid:
			for a: Array in batch.xf:
				_add_shape(top, "stone", _shape(batch.mesh), _xf(a), "Rock")
	var boxes := {}
	for b: Dictionary in data.boxes:
		var size := _v(b.size)
		var key := str(size.snapped(Vector3.ONE * 0.001))
		if not boxes.has(key):
			var s := BoxShape3D.new()
			s.size = size
			boxes[key] = s
		_add_shape(top, b.surface, boxes[key], _xf(b.xf), "Box")
	for b: Dictionary in data.shapes:
		_add_shape(top, b.surface, _shape(b.mesh), _xf(b.xf), "Shape")
	for p: Dictionary in data.get("layered", []):
		_layered(p, top)
	for c: Dictionary in data.custom:
		var m := MeshInstance3D.new()
		m.name = c.name if c.name else "Custom"
		m.mesh = raw.mesh(c.surfaces, true)
		m.position = _v(c.pos)
		if c.far > 0.0:
			m.visibility_range_end = c.far
		if c.name in data.settings.get("no_shadow", []):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if c.group:
			m.add_to_group(c.group, true)
		top.add_child(m, true)
		if c.solid:
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(m.mesh.get_faces())
			if c.group in ["solo_only", "coop_only"]:
				# There for one or for two only, so not among the colliders that everybody has
				var body := StaticBody3D.new()
				body.name = c.name + "_body"
				body.collision_layer = 1
				body.collision_mask = 0
				body.position = m.position
				body.set_meta(&"surface", "metal")
				body.add_to_group(c.group, true)
				top.add_child(body, true)
				var on := CollisionShape3D.new()
				on.shape = shape
				body.add_child(on)
				(only_one if c.group == "solo_only" else only_two).add_faces(shape.get_faces(), Transform3D(Basis.IDENTITY, m.position))
			else:
				_add_shape(top, "metal", shape, Transform3D(Basis.IDENTITY, m.position), "Custom")
	if data.has("occluders") and data.occluders:
		var occ := ArrayOccluder3D.new()
		var points := PackedVector3Array()
		var index := PackedInt32Array()
		for q: Array in data.occluders:
			var base := points.size()
			for p: Array in q:
				points.append(_v(p))
			index.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
		occ.set_arrays(points, index)
		var o := OccluderInstance3D.new()
		o.name = "Walls"
		o.occluder = occ
		top.add_child(o)
	return top

# ---- Navigation ----------------------------------------------------------------------------

func _navigation() -> void:
	var nav := NavigationMesh.new()
	nav.cell_size = 0.2
	nav.cell_height = 0.1
	nav.agent_radius = 0.4
	nav.agent_height = 1.8
	nav.agent_max_climb = 0.4
	nav.agent_max_slope = 46.0
	nav.region_min_size = 6.0
	nav.region_merge_size = 16.0
	nav.edge_max_error = 1.1
	nav.detail_sample_distance = 4.0
	nav.detail_sample_max_error = 0.3
	# Quiet places: no enemy finds a way in
	for q: Dictionary in data.get("puzzles", []):
		var corners := PackedVector3Array()
		for c: Array in q.corners:
			corners.append(Vector3(c[0], 0, c[1]))
		source.add_projected_obstruction(corners, q.y - 1.0, q.height + 1.0, true)
	# Everyone walks round these: a path over the top gets a person caught between bench and table
	for batch: Dictionary in data.kit:
		if batch.mesh in WALK_ROUND:
			# From the table of pieces: the mesh also has the shade round its feet (contact.gd)
			var piece: Dictionary = kit[batch.mesh]
			var size := AABB(_v(piece.lo), _v(piece.hi) - _v(piece.lo))
			for a: Array in batch.xf:
				var foot := PackedVector3Array()
				for c: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]:
					foot.append(_xf(a) * (size.position + Vector3(size.size.x * c.x, 0, size.size.z * c.y)))
				source.add_projected_obstruction(foot, _xf(a).origin.y - 0.2, size.size.y + 0.6, false)
	var two := nav.duplicate() as NavigationMesh
	var path := folder + "nav_two.res"
	if only_one.has_data() or only_two.has_data():
		var theirs := NavigationMeshSourceGeometryData3D.new()
		theirs.merge(source)
		theirs.set_projected_obstructions(source.get_projected_obstructions())
		theirs.merge(only_two)
		NavigationServer3D.bake_from_source_geometry_data(two, theirs)
		ResourceSaver.save(two, path, ResourceSaver.FLAG_COMPRESS)
		print("navigation for two: %d polygons" % two.get_polygon_count())
		source.merge(only_one)
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	NavigationServer3D.bake_from_source_geometry_data(nav, source)
	ResourceSaver.save(nav, folder + "nav.res", ResourceSaver.FLAG_COMPRESS)
	print("navigation: %d polygons" % nav.get_polygon_count())

# ---- The level scene -----------------------------------------------------------------------

func _level() -> void:
	var settings: Dictionary = data.settings
	var script: Script
	for path: String in [folder + id + ".gd", "res://core/level/level.gd"]:
		if ResourceLoader.exists(path):
			script = load(path)
			if script and script.can_instantiate():
				break
	var top := Node3D.new()
	if script and script.can_instantiate():
		top.set_script(script)
	top.name = id.to_pascal_case()
	if "level_id" in top:
		top.set("level_id", StringName(id))
	if "title" in top:
		top.set("title", data.title)
	# Outside the tree until packed: gameplay scripts must not run here
	var stage := Node3D.new()
	root.add_child(stage)
	for part: String in ["rock", "geo"]:
		top.add_child((load(folder + part + ".scn") as PackedScene).instantiate())
	var region := NavigationRegion3D.new()
	region.name = "Navigation"
	region.navigation_mesh = load(folder + "nav.res")
	top.add_child(region)

	var env := WorldEnvironment.new()
	env.name = "Environment"
	env.environment = WorldLook.make(settings.environment)
	if settings.get("sky", false) and not env.environment.sky:
		WorldLook.add_sky(env.environment)
	top.add_child(env)
	var fx := WorldFx.new()
	fx.name = "World"
	fx.environment = env
	fx.preset = settings.environment
	for key: String in settings.get("fx", {}):
		fx.set(key, settings.fx[key])
	var places: Array[Dictionary] = []
	for l: Dictionary in data.looks:
		places.append({preset = l.preset, lo = _v(l.lo), hi = _v(l.hi), fade = l.fade})
	fx.places = places
	top.add_child(fx)
	if settings.has("moon"):
		var moon := DirectionalLight3D.new()
		moon.name = "Moon"
		moon.rotation_degrees = _v(settings.moon.angle)
		moon.light_color = Color(settings.moon.color)
		moon.light_energy = settings.moon.energy
		moon.shadow_enabled = true
		moon.directional_shadow_max_distance = 90.0
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		moon.light_volumetric_fog_energy = 0.5
		moon.light_angular_distance = 0.6
		fx.add_child(moon)

	var lights := _folder(top, "Lights")
	for l: Dictionary in data.lights:
		var f := LightFixture.new()
		f.kind = l.kind
		f.name = "Light_" + l.kind
		f.position = _v(l.pos)
		f.rotation_degrees = Vector3(l.pitch, l.yaw, 0)
		f.group = l.group
		f.powered = l.group == ""
		_fill(f, l.set)
		lights.add_child(f, true)
	var water := _folder(top, "Water")
	for w: Dictionary in data.waters:
		water.add_child(_water(w), true)
	var decals := _folder(top, "Decals")
	for d: Dictionary in data.decals:
		decals.add_child(_decal(d), true)
	var effects := _folder(top, "Effects")
	var singles := _folder(top, "Props")
	for s: Dictionary in data.singles:
		var m := MeshInstance3D.new()
		m.name = s.group
		m.mesh = load("res://world/kit/%s.res" % s.mesh.replace("@", "-"))
		m.transform = _xf(s.xf)
		m.add_to_group(s.group, true)
		singles.add_child(m, true)
	if data.get("crags"):
		var crags := _folder(top, "Crags")
		for c: Dictionary in data.crags:
			crags.add_child(_crag(c))
	var play := _folder(top, "Play")
	var LevelNodes: GDScript = load("res://world/build/level_nodes.gd")
	for n: Dictionary in data.nodes:
		if n.type == "effect":
			var e := WorldEffect.new()
			e.name = "Effect_" + n.kind
			e.kind = n.kind
			e.position = _v(n.pos)
			e.rotation_degrees = Vector3(n.get("pitch", 0.0), n.yaw, 0)
			e.size = _v(n.get("size", [1, 1, 1]))
			e.amount = n.get("amount", 1.0)
			e.circuit = n.get("circuit", "")
			if n.has("color"):
				e.color = Color(n.color)
			effects.add_child(e, true)
		else:
			LevelNodes.make(n, play, top)
	LevelNodes.connect_names(top)
	for key: String in settings.get("level", {}):
		LevelNodes._put(top, key, settings.level[key])
	await _links(top, stage)
	_own(top, top)
	var packed := PackedScene.new()
	packed.pack(top)
	ResourceSaver.save(packed, folder + id + ".tscn")

func _folder(top: Node, label: String) -> Node3D:
	var n := Node3D.new()
	n.name = label
	top.add_child(n)
	return n

func _fill(node: Object, values: Dictionary) -> void:
	for key: String in values:
		var now: Variant = node.get(key)
		var v: Variant = values[key]
		if now is Color:
			v = Color(v)
		elif now is Vector3:
			v = _v(v)
		elif now == null:
			push_error("%s has no property %s" % [node, key])
		node.set(key, v)

## Scanned rock over the level's own, with a shape of its own so that nothing goes through it.
func _crag(c: Dictionary) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = c.name
	m.mesh = load(folder + c.name + ".res")
	m.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	if c.far > 0.0:
		m.visibility_range_end = c.far
		m.visibility_range_end_margin = c.far * 0.1
	if c.solid:
		var body := StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		body.set_meta(&"surface", &"rock")
		var shape := CollisionShape3D.new()
		shape.name = "Shape"
		shape.shape = load(folder + c.name + "_shape.res")
		body.add_child(shape)
		m.add_child(body)
	return m

func _water(w: Dictionary) -> MeshInstance3D:
	var size := Vector2(w.hi[0] - w.lo[0], w.hi[1] - w.lo[1])
	var mesh := PlaneMesh.new()
	mesh.size = size
	var fine := (1.5 if size.x < 300.0 else 8.0) if w.kind == "sea" else 4.0
	mesh.subdivide_width = clampi(int(size.x / fine), 0, 160)
	mesh.subdivide_depth = clampi(int(size.y / fine), 0, 160)
	var m := MeshInstance3D.new()
	m.name = "Water_" + w.kind
	m.mesh = mesh
	m.position = Vector3((w.lo[0] + w.hi[0]) * 0.5, w.y, (w.lo[1] + w.hi[1]) * 0.5)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.extra_cull_margin = 2.0
	var mat := WorldMaterials.find(w.kind)
	if w.set:
		mat = mat.duplicate()
		for key: String in w.set:
			(mat as ShaderMaterial).set_shader_parameter(key, Color(w.set[key]) if w.set[key] is String else w.set[key])
	m.material_override = mat
	m.add_to_group(&"water", true)
	if w.kind == "tidal":
		m.add_to_group(&"tidal", true)
	m.set_meta(&"depth", w.depth)
	m.set_meta(&"kind", StringName(w.kind))
	return m

func _decal(d: Dictionary) -> Decal:
	var node := Decal.new()
	node.name = "Decal_" + d.kind
	node.texture_albedo = load("res://world/textures/decals/%s.webp" % d.kind)
	if not node.texture_albedo:
		push_error("No picture %s: run.sh import first" % d.kind)
		faulty = true
	if d.kind.begins_with("blood") or d.kind == "puddle":
		node.texture_orm = load("res://world/textures/decals/wet_orm.png")
	node.size = Vector3(d.size[0], d.depth * 2.0, d.size[1])
	var dirs := {"down": Vector3.DOWN, "up": Vector3.UP, "n": Vector3.FORWARD, "s": Vector3.BACK, "e": Vector3.RIGHT, "w": Vector3.LEFT}
	var along: Vector3 = dirs[d.facing]
	var up := Vector3.FORWARD if absf(along.y) > 0.5 else Vector3.UP
	node.basis = Basis((-along).cross(-up), -along, -up).rotated(-along, deg_to_rad(d.roll))
	node.position = _v(d.pos)
	node.upper_fade = 0.15
	node.lower_fade = 0.15
	node.normal_fade = 0.35
	node.distance_fade_enabled = true
	node.distance_fade_begin = 26.0
	node.distance_fade_length = 6.0
	for key: String in d.set:
		node.set(key, Color(d.set[key]) if d.set[key] is String else d.set[key])
	return node

## Authored links, then drops found along the edges of the walkable mesh.
func _links(top: Node, stage: Node3D) -> void:
	var holder := _folder(top, "Links")
	for l: Dictionary in data.links:
		var made_link := _link(holder, _v(l.a), _v(l.b), l.both, l.kind)
		if not l.get("enemies", true):
			made_link.navigation_layers = 4
	for part: String in ["rock", "geo"]:
		stage.add_child((load(folder + part + ".scn") as PackedScene).instantiate())
	var nav: NavigationMesh = load(folder + "nav.res")
	var map := WorldNav.add(stage, nav)
	await WorldNav.ready(map, nav, self)
	var space := root.get_world_3d().direct_space_state
	var points := nav.get_vertices()
	var edges := {}
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		var centre := Vector3.ZERO
		for v in poly:
			centre += points[v]
		centre /= poly.size()
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			var key := Vector2i(mini(a, b), maxi(a, b))
			edges[key] = null if edges.has(key) else [points[a], points[b], centre]
	var made: Array[Vector3] = []
	var one_way: Array[NavigationLink3D] = []
	for key: Vector2i in edges:
		# settings.drops = False: indoors, where the only drop is over a rail
		if edges[key] == null or not data.settings.get("drops", true):
			continue
		var a: Vector3 = edges[key][0]
		var b: Vector3 = edges[key][1]
		if a.distance_to(b) < 0.8:
			continue
		var mid := (a + b) * 0.5
		var out := (b - a).cross(Vector3.UP).normalized()
		if out.dot(mid - edges[key][2]) < 0.0:
			out = -out
		var over := mid + out * 1.15 + Vector3.UP * 0.9
		# Low as well as high: the mesh floats up to 0.2 m over the deck, enough for one ray to clear a handrail
		if [0.4, 0.9].any(func(h: float) -> bool: return not space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + Vector3.UP * h, mid + out * 1.15 + Vector3.UP * h, 1)).is_empty()):
			continue
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over - Vector3.UP * 6.4, 1))
		if not down or mid.y - down.position.y < 0.7:
			continue
		var land := NavigationServer3D.map_get_closest_point(map, down.position)
		if land.distance_to(down.position) > 0.6:
			continue
		if made.any(func(m: Vector3) -> bool: return m.distance_to(mid) < 3.0):
			continue
		made.append(mid)
		var link := _link(holder, mid, land, mid.y - land.y < 1.3, "drop")
		if not link.bidirectional:
			one_way.append(link)
	print("links: %d authored, %d found, %d of them for the player only" % [data.links.size(), made.size(), await _no_return(holder, one_way, stage, map)])

## A drop into a place with no way back up would strand whatever chases the player down it: ladders are for hands. Those
## links go on layer 3 (value 4), which enemies do not use.
func _no_return(holder: Node, one_way: Array[NavigationLink3D], stage: Node3D, map: RID) -> int:
	# Nothing new on the map, and it would never say that it has it
	if one_way.is_empty():
		return 0
	var copy := holder.duplicate()
	stage.add_child(copy)
	var before := NavigationServer3D.map_get_iteration_id(map)
	while NavigationServer3D.map_get_iteration_id(map) == before:
		await physics_frame
	for i in 4:
		await physics_frame
	var count := 0
	for link in one_way:
		if WorldNav.gap(map, link.position + link.end_position, link.position, 1) > 1.3:
			link.navigation_layers = 4
			count += 1
	copy.queue_free()
	return count

func _link(holder: Node, a: Vector3, b: Vector3, both: bool, what: String) -> NavigationLink3D:
	var l := NavigationLink3D.new()
	l.name = "Link_" + what
	l.position = a
	l.end_position = b - a
	l.bidirectional = both
	l.travel_cost = 1.6
	l.enter_cost = 2.0
	l.set_meta(&"kind", StringName(what))
	if what == "crawl":
		l.navigation_layers = 2
	holder.add_child(l, true)
	return l
