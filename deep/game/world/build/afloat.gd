class_name Afloat extends RefCounted
# Finds what hangs in the air. Takes a level that is in the tree and looks at the triangles of its visible meshes, never at
# its collision. Every thing is one item: a kit piece or scattered stone, a pickup or log with all its parts, or one
# connected piece of a mesh built to measure. Items that touch (within TOUCH) hold each other, and what does not lead back
# to the rock or a room through things that hold is a finding:
#   air     touches nothing that is held            tips    a loose thing whose weight is outside what it stands on
#   end     a rope or cable with a free end         span    a long thing with too far between its supports
#   open    a pipe or duct that stops in the open: nothing of anything else over its end or just in front of it
#   sunk    most of it is inside something else
# Rock is held by itself, but a piece of it that hangs free (loose_rock.gd) is a thing like any other, named Rock/loose.
# What nobody can see from where a player can stand is left out. A level says what is particular to it in levels/<id>/afloat.json:
#   mended      true once nothing is left: from then on the test floating holds it to that
#   rock_mended the same for loose pieces of its rock
#   shell       beginnings of names of meshes that are its floor and walls: Geo/Hall
#   whole       nodes that are one thing, however many loose meshes they are made of: Play/Wheel
#   grown       scattered pieces that grow out of a wall or roof as well as a floor: held where they are rooted, and nowhere else
#   hangs       beginnings of names of meshes that hang on a thread of their own: a hold at the very top does, however long
#   exceptions  held by nothing and right so: {name, at (or not), why}
# How to work with it: docs/FLOATING.md.

const TOUCH := 0.022
## Kit pieces that are the room itself.
const SHELL: Array[String] = ["wall", "floor", "ceil", "corner", "corridor", "flight"]
## Kit pieces that are fixed to something: one honest contact anywhere will do. The rest have to stand.
const FIXED: Array[String] = ["door", "ladder", "vent_grille", "lamp_caged", "lamp_tube", "lamp_wall", "lamp_emergency", "corridor_tube", "speaker", "clock", "sink", "breaker", "medicine",
	"sign_", "poster_", "notice", "fan_", "switchboard", "pipe_", "tarp_hanging", "growth", "stalactite", "fungus_shelf", "pillar", "roots", "set_roots", "thread_", "beam", "pale_", "rib_", "jetty", "station_block",
	"radio_mast", "lift_", "pit_cage", "drift_chart", "pressed_plants", "jars_shelf", "stall_door", "amber", "pebbles", "duct", "window", "kelp", "strut", "pump_shaft"]
## Kit pieces that go from one place to another and need holding at both ends.
const LONG: Array[String] = ["duct", "pipe_straight", "pipe_long", "catwalk", "bridge", "rope_ladder", "beam", "jetty_deck"]
## The same, but strings: held at the two ends, however long.
const STRUNG: Array[String] = ["string_lights", "washing_line", "flashcards_line"]
## Meshes that are the walls and floor of a place built by code.
const SHELLS: Array[String] = ["/Shell", "/KitSlab"]
## Ropes and cables, by the name of their node: Cable, Rope3, WashingLineCords.
const LINES := "^(Cable|Rope|[A-Za-z0-9]*Cords)[0-9]*$"

## What is no pipe, though it is round and long: its end is meant to be seen.
const NO_PIPE: Array[String] = ["Rail", "Stairs", "Deck", "Holds", "Strut", "Sign", "Bracket"]
## Kit pieces that are a pipe or duct, open at both ends of their long side.
const DUCTS: Array[String] = ["duct", "pipe_straight", "pipe_long"]

class Geom:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var edges := PackedInt32Array()
	var tris := PackedInt32Array()
	var middle := Vector3.ZERO
	var box := AABB()
	var shape: ConcavePolygonShape3D

class Item:
	var name := ""
	var node: Node3D
	var parts: Array = []           # [Geom, Transform3D]
	var rule := &"stand"            # ground, stand, fixed, line, grown
	var long := false
	var hangs := false
	var small := false              # belongs to a scatter
	var volume := 0.0               # of a piece of rock apart from the rest
	var loose := false              # nothing holds that piece, and the level is not mended yet
	var index := 0
	var body: RID
	var box := AABB()
	var middle := Vector3.ZERO
	var touching: Array = []        # [point, item index]
	var held := false
	var searched := false
	var why := ""
	var note := ""
	var shown := PackedVector3Array()   # its points that are not behind the rock, once somebody has asked

var items: Array[Item] = []
var hidden: Array[String] = []
## Findings nobody can see.
var out_of_sight := 0
var _own := {}
var _chunks: Array[MeshInstance3D] = []
## Placed by code while nothing renders: where they are cannot be asked.
var unseen: Array[String] = []
var findings: Array[Dictionary] = []
var rays := 0
var _by_body := {}
var _geoms := {}
var _split := {}
var _models := {}
var _lines := RegEx.create_from_string(LINES)
## A kit mesh that was saved with the level has no file to be named by; its node is Kit_string_lights_47.
var _node_piece := RegEx.create_from_string("^(?:Kit|Scatter)_(.+)_[0-9]+$")
## The rock alone, seen from the outside only: what is behind it is out of sight.
var _front: RID
var _front_bodies: Array[RID] = []
## A space takes ten thousand bodies and no more, so a big level has several.
const ROOM := 9000
var _spaces: Array[RID] = []
var _states: Array[PhysicsDirectSpaceState3D] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _top: Node

## A level as the player finds it, in the tree and settled. For the test and the mender.
static func open(id: StringName, tree: SceneTree, stage := &"") -> Node:
	Game.loadout = Loadout.new()
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.level_id = id
	var level: Level = (load(Game.level_path(id)) as PackedScene).instantiate()
	level.intro_cutscene = &""
	if stage:
		level.chatter_stage = stage
	tree.root.add_child(level)
	level.player.invulnerable = true
	for i in 20:
		await tree.physics_frame
	return level

static func own_rules(id: StringName) -> Dictionary:
	var file := "res://levels/%s/afloat.json" % id
	return JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else {}

## Everything under `top`. Await it: the space needs a frame or two.
func scan(top: Node) -> Array[Dictionary]:
	_top = top
	_own = own_rules(Game.level_id)
	_front = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(_front, true)
	_ray.hit_back_faces = true
	_ray.hit_from_inside = false
	var t := Time.get_ticks_msec()
	_collect(top)
	_collect_rock(true)
	for i in items.size():
		_embody(i)
	var t2 := Time.get_ticks_msec()
	for i in 3:
		await top.get_tree().physics_frame
	for space in _spaces:
		_states.append(PhysicsServer3D.space_get_direct_state(space))
	for i in items.size():
		if items[i].rule == &"ground" or _is_afloat(items[i]):
			items[i].held = true
	for i in items.size():
		if not items[i].held:
			_feel(i, false)
	_settle()
	# A few points of each do for most; the rest are felt all over
	for few: int in [60, 1500]:
		for i in items.size():
			if not items[i].held:
				_feel(i, true, few)
		_settle()
	# What is held was only felt under its feet: its corners may still carry something
	for i in items.size():
		if not items[i].held:
			_feel_round(i)
	_settle()
	if not _own.get("rock_mended", false):
		# Told of, but what lies on it is not to blame
		for it in items:
			if it.volume > 0.0 and not it.held:
				it.loose = true
				it.held = true
		_settle()
	for i in items.size():
		if (not items[i].held or items[i].loose) and not (items[i].why == "air" and _buried(i, items[i].middle)):
			findings.append(_describe(i))
	_group()
	for i in items.size():
		_free_end(i)
		_open_ends(i)
		_sunk(i)
	_leave_unseen()
	print("     %d items, %d rays, %d ms to gather, %d ms to scan, %d findings nobody can see" % [items.size(), rays, t2 - t, Time.get_ticks_msec() - t2, out_of_sight])
	return findings

func free_space() -> void:
	for it in items:
		if it.body:
			PhysicsServer3D.free_rid(it.body)
	for b in _front_bodies:
		PhysicsServer3D.free_rid(b)
	for space in _spaces:
		PhysicsServer3D.free_rid(space)
	PhysicsServer3D.free_rid(_front)
	items.clear()

# ---- What there is ------------------------------------------------------------------------

func _collect(node: Node) -> void:
	if node is Node3D and not (node as Node3D).visible:
		if node.find_children("*", "MeshInstance3D", true, false) or node is MeshInstance3D:
			hidden.append(String(_top.get_path_to(node)))
		return
	if node is CanvasLayer or node is GPUParticles3D or node is Camera3D or node is SubViewport:
		return
	if node is Enemy or node is Player or node is WorldEffect:
		return
	if _own.get("whole", []).has(String(_top.get_path_to(node))):
		_collect_whole(node)
		return
	if node is MultiMeshInstance3D:
		_collect_multi(node)
	elif _is_thing(node):
		_collect_thing(node)
		return
	elif node is MeshInstance3D:
		_collect_mesh(node)
	for c in node.get_children():
		_collect(c)

func _is_thing(node: Node) -> bool:
	return node is Pickup or node is LogEntry or node is LightFixture or node is Breakable or node is ExplosiveBarrel or node is UpgradeBench or node is Ladder or node is Switch

func _collect_thing(node: Node3D) -> void:
	var it := Item.new()
	it.node = node
	it.name = String(_top.get_path_to(node))
	it.rule = &"fixed" if node is Switch or node is Ladder else &"stand"
	if node is LightFixture:
		# The tube sits inside a housing that is part of the ceiling
		if (node as LightFixture).kind in ["strip", "corridor"]:
			return
		it.name += ":" + (node as LightFixture).kind
		it.rule = &"stand" if (node as LightFixture).kind in ["desk", "flood", "mast"] else &"fixed"
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and _solid_look(m, m.mesh):
			it.parts.append([_geom(m.mesh), m.global_transform])
	if it.parts:
		_add(it)

func _collect_whole(node: Node3D) -> void:
	var it := Item.new()
	it.node = node
	it.name = String(_top.get_path_to(node))
	it.rule = &"fixed"
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and _solid_look(m, m.mesh):
			it.parts.append([_geom(m.mesh), m.global_transform])
	if it.parts:
		_add(it)

## Light, haze and water are not things.
func _solid_look(m: GeometryInstance3D, mesh: Mesh) -> bool:
	if not mesh or mesh.get_surface_count() == 0 or m.is_in_group(&"water"):
		return false
	var mat := m.material_override
	if not mat and m is MeshInstance3D:
		mat = (m as MeshInstance3D).get_active_material(0)
	if mat is BaseMaterial3D and (mat as BaseMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
		return false
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		var code := (mat as ShaderMaterial).shader.code
		if "blend_add" in code:
			return false
	return true

func _collect_multi(node: MultiMeshInstance3D) -> void:
	var mm := node.multimesh
	if not mm or not mm.mesh or not _solid_look(node, mm.mesh):
		return
	var from_kit := mm.mesh.resource_path.get_file().get_basename()
	var piece := from_kit if from_kit else _node_piece.sub(node.name, "$1")
	var n := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	# Grass and the like: too many to look at each, and nobody would see one. A sample tells whether the lot sits right.
	var stride := maxi(1, n / 1500)
	# Without a renderer only the buffer knows where they are, and only when it came with the scene
	var buffer := mm.buffer
	var wide := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	if buffer.size() < n * wide:
		unseen.append(String(_top.get_path_to(node)))
		return
	for i in range(0, n, stride):
		var b := buffer.slice(i * wide, i * wide + 12)
		var xf := node.global_transform * Transform3D(Vector3(b[0], b[4], b[8]), Vector3(b[1], b[5], b[9]), Vector3(b[2], b[6], b[10]), Vector3(b[3], b[7], b[11]))
		if absf(xf.basis.determinant()) < 1e-9:
			continue
		var it := Item.new()
		it.node = node
		it.name = piece
		it.small = String(node.name).begins_with("Scatter") or stride > 1
		it.parts.append([_geom(mm.mesh, "grat" in piece), xf])
		_kit_rule(it, piece)
		_add(it)

func _kit_rule(it: Item, piece: String) -> void:
	var plain := piece.get_slice("-", 0)
	var starts := func(p: String) -> bool: return plain.begins_with(p)
	if SHELL.any(starts):
		it.rule = &"ground"
	elif FIXED.any(starts) or LONG.any(starts):
		it.rule = &"fixed"
	elif STRUNG.any(starts):
		it.rule = &"line"
	if _own.get("grown", []).has(plain):
		it.rule = &"grown"
	it.long = LONG.any(starts) or it.rule == &"line"

func _collect_mesh(node: MeshInstance3D) -> void:
	if not _solid_look(node, node.mesh):
		return
	var path := String(_top.get_path_to(node))
	if node.name.begins_with("Chunk_"):
		_chunks.append(node)
		return
	var file := node.mesh.resource_path
	if file.begins_with("res://world/kit/"):
		var it := Item.new()
		it.node = node
		it.name = path + ":" + file.get_file().get_basename()
		it.parts.append([_geom(node.mesh), node.global_transform])
		_kit_rule(it, file.get_file().get_basename())
		_add(it)
		return
	if node.skeleton and node.get_node_or_null(node.skeleton) is Skeleton3D or "/models/" in file:
		_collect_model(node)
		return
	var line := false
	for word in path.split("/"):
		line = line or _lines.search(word) != null
	var pieces := _islands(node.mesh)
	for i in pieces.size():
		var it := Item.new()
		it.node = node
		it.name = path + ("/%d" % i if pieces.size() > 1 else "")
		it.rule = &"line" if line else &"fixed"
		if SHELLS.any(func(s: String) -> bool: return s in path) or _own.get("shell", []).any(func(s: String) -> bool: return path.begins_with(s)):
			it.rule = &"ground"
		it.long = not String(node.name).begins_with("Holds")
		it.hangs = _own.get("hangs", []).any(func(s: String) -> bool: return path.begins_with(s))
		it.parts.append([pieces[i], node.global_transform])
		_add(it)

## apart: look for what hangs free of the rest; otherwise all of it is one with the ground.
func _collect_rock(apart: bool) -> void:
	if _chunks.is_empty():
		return
	var found := LooseRock.new(_chunks) if apart else null
	for node in _chunks:
		var rock := Item.new()
		rock.node = node
		rock.name = String(_top.get_path_to(node))
		rock.rule = &"ground"
		var g := Geom.new()
		g.shape = ConcavePolygonShape3D.new()
		g.shape.backface_collision = true
		g.shape.set_faces(found.rest[node] if found else _faces(node.mesh))
		g.box = node.mesh.get_aabb()
		rock.parts.append([g, node.global_transform])
		_add(rock)
	for piece: Dictionary in found.pieces if found else []:
		var it := Item.new()
		it.node = _chunks[0].get_parent()
		it.name = "Rock/loose"
		it.rule = &"fixed"
		it.volume = piece.volume
		it.parts.append([_make(piece.faces), Transform3D.IDENTITY])
		_add(it)

## A modelled thing or a figure is one thing, however many meshes it has.
func _collect_model(node: MeshInstance3D) -> void:
	var whole: Node = node
	while whole.get_parent() != _top and (not whole.scene_file_path or whole == node):
		whole = whole.get_parent()
	if whole.get_parent() == _top or not whole is Node3D:
		whole = node
	var it: Item = _models.get(whole)
	var fresh := it == null
	if fresh:
		it = Item.new()
		it.node = whole
		# A part of a figure that code puts together does not stand by itself: it is held where it touches the next
		if whole == node:
			it.rule = &"fixed"
		it.name = String(_top.get_path_to(whole))
		_models[whole] = it
	it.parts.append([_geom(node.mesh), node.global_transform])
	if fresh:
		_add(it)
	else:
		_measure(it)

func _add(it: Item) -> void:
	_measure(it)
	it.index = items.size()
	items.append(it)

func _measure(it: Item) -> void:
	var first := true
	var total := Vector3.ZERO
	for part: Array in it.parts:
		var g: Geom = part[0]
		var b: AABB = part[1] * g.box
		it.box = b if first else it.box.merge(b)
		total += part[1] * g.middle
		first = false
	it.middle = total / it.parts.size()

## Pebbles and grass carry nothing.
func _embody(i: int) -> void:
	var it := items[i]
	if it.small:
		return
	it.body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(it.body, PhysicsServer3D.BODY_MODE_STATIC)
	for part: Array in it.parts:
		PhysicsServer3D.body_add_shape(it.body, (part[0] as Geom).shape.get_rid(), part[1])
	PhysicsServer3D.body_set_collision_layer(it.body, 1)
	if _by_body.size() >= _spaces.size() * ROOM:
		_spaces.append(PhysicsServer3D.space_create())
		PhysicsServer3D.space_set_active(_spaces[-1], true)
	PhysicsServer3D.body_set_space(it.body, _spaces[-1])
	_by_body[it.body] = i
	if it.node.name.begins_with("Chunk_"):
		var bare := ConcavePolygonShape3D.new()
		bare.set_faces((it.parts[0][0] as Geom).shape.get_faces())
		(it.parts[0][0] as Geom).set_meta(&"front", bare)
		var b := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_add_shape(b, bare.get_rid(), it.parts[0][1])
		PhysicsServer3D.body_set_collision_layer(b, 1)
		PhysicsServer3D.body_set_space(b, _front)
		_front_bodies.append(b)

# ---- Meshes -------------------------------------------------------------------------------

## grating: feet stand on it, whatever is between its bars.
func _geom(mesh: Mesh, grating := false) -> Geom:
	if not _geoms.has(mesh):
		var g := _make(_faces(mesh))
		if grating:
			var b := g.box
			var y := b.end.y - 0.002
			var c := [Vector3(b.position.x, y, b.position.z), Vector3(b.end.x, y, b.position.z), Vector3(b.end.x, y, b.end.z), Vector3(b.position.x, y, b.end.z)]
			var faces := _faces(mesh)
			faces.append_array(PackedVector3Array([c[0], c[1], c[2], c[0], c[2], c[3]]))
			g.shape.set_faces(faces)
		_geoms[mesh] = g
	return _geoms[mesh]

## Without the shade at its foot (contact.gd), which is a box of air.
static func _faces(mesh: Mesh) -> PackedVector3Array:
	var kept := PackedVector3Array()
	var shaded := false
	if mesh is ArrayMesh:
		for s in mesh.get_surface_count():
			if (mesh as ArrayMesh).surface_get_name(s) == "contact":
				shaded = true
				continue
			var a := mesh.surface_get_arrays(s)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i: int in a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else range(points.size()):
				kept.append(points[i])
	return kept if shaded else mesh.get_faces()

static func _make(faces: PackedVector3Array) -> Geom:
	var g := Geom.new()
	var known := {}
	var seen := {}
	var weight := 0.0
	g.tris.resize(faces.size())
	for i in faces.size():
		var key := Vector3i((faces[i] * 2000.0).round())
		var at: int = known.get(key, -1)
		if at < 0:
			at = g.points.size()
			known[key] = at
			g.points.append(faces[i])
			g.normals.append(Vector3.ZERO)
		g.tris[i] = at
	for t in range(0, g.tris.size(), 3):
		var a := g.tris[t]
		var b := g.tris[t + 1]
		var c := g.tris[t + 2]
		var n := (g.points[c] - g.points[a]).cross(g.points[b] - g.points[a])
		var area := n.length()
		g.normals[a] += n
		g.normals[b] += n
		g.normals[c] += n
		g.middle += (g.points[a] + g.points[b] + g.points[c]) / 3.0 * area
		weight += area
		for e: Vector2i in [Vector2i(mini(a, b), maxi(a, b)), Vector2i(mini(b, c), maxi(b, c)), Vector2i(mini(c, a), maxi(c, a))]:
			if e.x != e.y and not seen.has(e):
				seen[e] = true
				g.edges.append(e.x)
				g.edges.append(e.y)
	if weight > 0.0:
		g.middle /= weight
	for i in g.points.size():
		g.normals[i] = g.normals[i].normalized()
		g.box = AABB(g.points[i], Vector3.ZERO) if i == 0 else g.box.expand(g.points[i])
	g.shape = ConcavePolygonShape3D.new()
	g.shape.backface_collision = true
	g.shape.set_faces(faces)
	return g

## A mesh cut into the pieces that hang together.
func _islands(mesh: Mesh) -> Array:
	if _split.has(mesh):
		return _split[mesh]
	var faces := _faces(mesh)
	var parent := PackedInt32Array()
	var known := {}
	var index := PackedInt32Array()
	index.resize(faces.size())
	for i in faces.size():
		var key := Vector3i((faces[i] * 1000.0).round())
		var at: int = known.get(key, -1)
		if at < 0:
			at = parent.size()
			known[key] = at
			parent.append(at)
		index[i] = at
	for t in range(0, index.size(), 3):
		var a := _root(parent, index[t])
		for k in [1, 2]:
			var b := _root(parent, index[t + k])
			if a != b:
				parent[b] = a
	var groups := {}
	for t in range(0, index.size(), 3):
		var r := _root(parent, index[t])
		if not groups.has(r):
			groups[r] = PackedInt32Array()
		groups[r].append(t)
	var out: Array = []
	for r: int in groups:
		var part := PackedVector3Array()
		for t: int in groups[r]:
			part.append(faces[t])
			part.append(faces[t + 1])
			part.append(faces[t + 2])
		out.append(_make(part))
	_split[mesh] = out
	return out

static func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		i = parent[i]
	return i

# ---- Touch --------------------------------------------------------------------------------

func _hit(i: int, a: Vector3, b: Vector3) -> Dictionary:
	_ray.from = a
	_ray.to = b
	_ray.exclude = [items[i].body]
	return cast()

## The first thing _ray meets, whichever space it is in.
func cast() -> Dictionary:
	rays += 1
	var first := _states[0].intersect_ray(_ray)
	for k in range(1, _states.size()):
		var hit := _states[k].intersect_ray(_ray)
		if hit and (not first or hit.position.distance_squared_to(_ray.from) < first.position.distance_squared_to(_ray.from)):
			first = hit
	return first

## Everything between the two points, up to four things: a paper on a desk is on the desk too when a log lies on it.
func _touch(i: int, a: Vector3, b: Vector3) -> void:
	var hit := _hit(i, a, b)
	var skip: Array[RID] = [items[i].body]
	for turn in 4:
		if not hit:
			return
		var other: int = _by_body[hit.rid]
		items[i].touching.append([hit.position, other])
		if items[other].rule == &"ground":
			return
		items[other].touching.append([hit.position, i])
		skip.append(hit.rid)
		_ray.exclude = skip
		hit = cast()

## First what is under it, which settles most things. `all`: every corner and edge as well.
func _feel(i: int, all: bool, few := 0) -> void:
	var it := items[i]
	if not all:
		var low := it.box.position.y + clampf(it.box.size.y * 0.12, 0.015, 0.25)
		var up := Vector3.UP * clampf(it.box.size.y * 0.8, 0.03, 0.4)
		var feet: Array[Vector3] = []
		for part: Array in it.parts:
			var xf: Transform3D = part[1]
			for p in (part[0] as Geom).points:
				var w := xf * p
				if w.y < low:
					feet.append(w)
		var step := maxi(1, feet.size() / 40)
		for k in range(0, feet.size(), step):
			_touch(i, feet[k] + up, feet[k] + Vector3.DOWN * TOUCH)
		return
	it.searched = true
	for part: Array in it.parts:
		var xf: Transform3D = part[1]
		var g: Geom = part[0]
		var step := maxi(1, g.points.size() / few)
		for k in range(0, g.points.size(), step):
			var w := xf * g.points[k]
			var n := (xf.basis * g.normals[k]).normalized() * TOUCH
			_touch(i, w - n * 0.5, w + n)
		step = maxi(1, g.edges.size() / 2 / (few * 3))
		for k in range(0, g.edges.size(), step * 2):
			var a := xf * g.points[g.edges[k]]
			var b := xf * g.points[g.edges[k + 1]]
			var more := (b - a).normalized() * TOUCH
			_touch(i, a - more, b + more)
			if a.distance_to(b) > 0.8:
				_touch(i, b + more, a - more)

func _feel_round(i: int) -> void:
	var it := items[i]
	var form := BoxShape3D.new()
	form.size = it.box.size + Vector3.ONE * TOUCH * 2.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = form
	q.transform.origin = it.box.get_center()
	q.exclude = [it.body]
	for state in _states:
		for hit: Dictionary in state.intersect_shape(q, 24):
			var j: int = _by_body[hit.rid]
			if items[j].rule != &"ground" and not items[j].searched:
				_feel(j, true, 300)

func _settle() -> void:
	var again := true
	while again:
		again = false
		for i in items.size():
			if not items[i].held and _holds(items[i]):
				items[i].held = true
				again = true

func _holds(it: Item) -> bool:
	var at := PackedVector3Array()
	for t: Array in it.touching:
		if items[t[1]].held:
			at.append(t[0])
	if at.is_empty():
		it.why = "air"
		return false
	if it.rule == &"stand" and not _stands(it, at):
		it.why = "tips"
		return false
	if it.rule == &"grown" and not _is_rooted(it, at):
		it.why = "air"
		it.note = "touches something, but not where it is rooted"
		return false
	if it.long and not (it.hangs and _hangs(it, at)) and not _spans(it, at):
		return false
	return true

## A plant is held at its foot, which is where its own origin is; a leaf against a wall holds nothing.
func _is_rooted(it: Item, at: PackedVector3Array) -> bool:
	var foot: Vector3 = (it.parts[0][1] as Transform3D).origin
	var near := maxf(0.12, 0.2 * it.box.size.length())
	for p in at:
		if p.distance_to(foot) < near:
			return true
	return false

## Held in the top tenth of it, or its top is gone into the rock.
func _hangs(it: Item, at: PackedVector3Array) -> bool:
	for p in at:
		if p.y > it.box.end.y - maxf(0.1, it.box.size.y * 0.1):
			return true
	var top := Vector3(0, -INF, 0)
	for p in (it.parts[0][0] as Geom).points:
		var w: Vector3 = it.parts[0][1] * p
		top = w if w.y > top.y else top
	return _buried(it.index, top)

## Its weight is over what it stands on, give or take a little.
func _stands(it: Item, at: PackedVector3Array) -> bool:
	var slack := maxf(0.02, 0.15 * maxf(it.box.size.x, it.box.size.z))
	for k in 16:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 16.0)
		var most := -INF
		for p in at:
			most = maxf(most, d.dot(p - it.middle))
		if most < -slack:
			return false
	return true

## Longest way along the thing itself to where it is held.
func _spans(it: Item, at: PackedVector3Array) -> bool:
	var length := it.box.size.length()
	if length < 1.5:
		return true
	var g: Geom = it.parts[0][0]
	var xf: Transform3D = it.parts[0][1]
	var size := it.box.size
	if it.rule == &"line":
		# One end will do for now; both are looked at when everything is settled
		for end: Vector3 in ends_of(it):
			var near := INF
			for p in at:
				near = minf(near, p.distance_to(end))
			if near < (0.12 if it.node is MeshInstance3D else 0.3) or _buried(it.index, end):
				return true
		it.why = "end"
		return false
	var thick := thickness(g, xf, length)
	# A pole that stands, or hangs, straight carries itself twice as far as one that lies
	var limit := carries(thick) * (2.0 if size.y > length * 0.97 else 1.0)
	var far := _reach(_points(g, xf), at)
	if far.dist > limit:
		# What has gone into the rock needs no holding
		if it.shown.is_empty():
			for p in _points(g, xf):
				if not _buried(it.index, p):
					it.shown.append(p)
		far = _reach(it.shown, at)
	if far.dist > limit:
		it.why = "span"
		it.note = "%s is %.1f m from its nearest hold, about %.2f m thick" % [(far.at as Vector3).snapped(Vector3.ONE * 0.1), far.dist, thick]
		return false
	return true

static func thickness(g: Geom, xf: Transform3D, length: float) -> float:
	return _area(g, xf) / maxf(length * PI, 0.01)

## How thick a thing is says how far it may go from what holds it.
static func carries(thick: float) -> float:
	return clampf(1.0 + thick * 12.0 + thick * thick * 10.0, 1.3, 20.0)

static func _area(g: Geom, xf: Transform3D) -> float:
	var sum := 0.0
	for t in range(0, g.tris.size(), 3):
		var a := xf * g.points[g.tris[t]]
		sum += ((xf * g.points[g.tris[t + 1]]) - a).cross((xf * g.points[g.tris[t + 2]]) - a).length() * 0.5
	return sum

## Where a line is tied: the two ends of a cable, or the top corners of a washing line.
static func ends_of(it: Item) -> Array[Vector3]:
	var g: Geom = it.parts[0][0]
	var xf: Transform3D = it.parts[0][1]
	if it.node is MeshInstance3D and not (it.node as MeshInstance3D).mesh.resource_path.begins_with("res://world/kit/"):
		return _ends(g, xf)
	var out: Array[Vector3] = []
	var axis := g.box.get_longest_axis_index()
	for side: float in [-1.0, 1.0]:
		var most := -INF
		for p in g.points:
			most = maxf(most, p[axis] * side)
		var best := Vector3(0, -INF, 0)
		for p in g.points:
			if p[axis] * side > most - 0.03 and p.y > best.y:
				best = p
		out.append(xf * best)
	return out

## The two points furthest apart.
static func _ends(g: Geom, xf: Transform3D) -> Array[Vector3]:
	var a := xf * g.points[0]
	var b := a
	for turn in 2:
		var best := -1.0
		b = a
		for p in g.points:
			var w := xf * p
			if w.distance_squared_to(b) > best:
				best = w.distance_squared_to(b)
				a = w
	return [a, b]

static func _points(g: Geom, xf: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in range(0, g.points.size(), maxi(1, g.points.size() / 300)):
		out.append(xf * g.points[k])
	return out

static func _reach(points: PackedVector3Array, at: PackedVector3Array) -> Dictionary:
	# Straight distances do: pipes turn few corners, and a bend is held near it or it is too long anyway
	var worst := 0.0
	var where := Vector3.ZERO
	var few := PackedVector3Array()
	for k in range(0, at.size(), maxi(1, at.size() / 200)):
		few.append(at[k])
	for w in points:
		var near := INF
		for p in few:
			near = minf(near, w.distance_to(p))
		if near > worst:
			worst = near
			where = w
	return {dist = worst, at = where}

## Things that hang in the air together are one finding: `lead` is the biggest of them, and the others name it.
func _group() -> void:
	var parent := PackedInt32Array()
	parent.resize(items.size())
	for i in items.size():
		parent[i] = i
	for f in findings:
		for t: Array in items[f.index].touching:
			if not items[t[1]].held:
				parent[_root(parent, t[1])] = _root(parent, f.index)
	var lead := {}
	for f in findings:
		var r := _root(parent, f.index)
		if not lead.has(r) or f.size.length() > lead[r].size.length():
			lead[r] = f
	for f in findings:
		f.lead = lead[_root(parent, f.index)]
		f.lead.count = f.lead.get("count", 0) + 1
		if f.lead != f and f.lead.count < 6:
			f.lead.note += " + " + String(f.name).right(40)

## A rope or cable that is held, but not at both ends.
func _free_end(i: int) -> void:
	var it := items[i]
	if it.rule != &"line" or not it.held or it.box.size.length() < 0.3:
		return
	# One that stood on the ground was only felt under its feet
	if not it.searched:
		_feel(i, true, 1500)
	for end: Vector3 in ends_of(it):
		var near := INF
		for t: Array in it.touching:
			if items[t[1]].held:
				near = minf(near, end.distance_to(t[0]))
		if near > (0.12 if it.node is MeshInstance3D else 0.3) and not _buried(i, end):
			it.why = "end"
			it.note = "free end at %s" % end.snapped(Vector3.ONE * 0.01)
			var f := _describe(i)
			f.lead = f
			f.count = 1
			findings.append(f)
			return

func _is_afloat(it: Item) -> bool:
	for e: Dictionary in _own.get("exceptions", []):
		if it.name.begins_with(e.name) and (not e.has("at") or it.middle.distance_to(Vector3(e.at[0], e.at[1], e.at[2])) < 1.0):
			return true
	return false

## Something to be seen of which next to nothing shows.
func _sunk(i: int) -> void:
	var it := items[i]
	if it.small or it.rule != &"stand" or not it.held or it.touching.is_empty() or _is_afloat(it):
		return
	var over := 0
	var all := 0
	for part: Array in it.parts:
		var points := (part[0] as Geom).points
		for k in range(0, points.size(), maxi(1, points.size() / 24)):
			var w: Vector3 = part[1] * points[k]
			all += 1
			if w.y < it.box.end.y - 0.004 and _hit(i, Vector3(w.x, it.box.end.y + 0.004, w.z), w + Vector3.UP * 0.003):
				over += 1
	if over > all * 0.8:
		it.why = "sunk"
		var f := _describe(i)
		f.lead = f
		f.count = 1
		findings.append(f)

# ---- What can be seen ---------------------------------------------------------------------

## Where eyes can be: over the walkable ground, one place for every metre and a half.
func _eyes() -> PackedVector3Array:
	var cells := {}
	for region: NavigationRegion3D in _top.find_children("*", "NavigationRegion3D", true, false):
		for v in region.navigation_mesh.get_vertices() if region.navigation_mesh else PackedVector3Array():
			var at := region.global_transform * v + Vector3.UP * 1.6
			cells[Vector3i((at / 1.5).floor())] = at
	return PackedVector3Array(cells.values())

## The place to stand that is nearest to it.
func nearest(at: Vector3) -> Vector3:
	var best := Vector3.INF
	for eye in _eyes():
		if eye.distance_squared_to(at) < best.distance_squared_to(at):
			best = eye
	return best + Vector3.DOWN * 1.6

func _leave_unseen() -> void:
	var eyes := _eyes()
	if eyes.is_empty():
		return
	var seen := {}
	var looked := {}
	for f in findings:
		if seen.has(f.lead.index) or looked.get(f.lead.index, 0) > 12:
			continue
		looked[f.lead.index] = looked.get(f.lead.index, 0) + 1
		if _is_seen(f, eyes):
			seen[f.lead.index] = true
	var kept: Array[Dictionary] = []
	for f in findings:
		if seen.has(f.lead.index):
			kept.append(f)
		else:
			out_of_sight += int(f.lead == f)
	findings = kept

func _is_seen(f: Dictionary, eyes: PackedVector3Array) -> bool:
	var it := items[f.index]
	var spots: Array[Vector3] = [f.at]
	for part: Array in it.parts.slice(0, 0 if f.why in ["open", "end"] else 4):
		var points := (part[0] as Geom).points
		for k in 4:
			spots.append(part[1] * points[points.size() * k / 4])
	var near: Array = []
	for eye in eyes:
		var far := eye.distance_to(f.at)
		# Smaller than two pixels from there: the gap under it, or the thing itself
		if far - it.box.size.length() < 60.0 and (f.why not in ["air", "tips"] or f.gap > far * 0.0025) and it.box.size.length() > far * 0.004:
			near.append([far, eye])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in range(0, near.size(), maxi(1, near.size() / 60)):
		for spot in spots:
			if _clear(near[k][1], spot, f.index):
				return true
	return false

func _clear(eye: Vector3, spot: Vector3, i: int) -> bool:
	_ray.from = eye
	_ray.to = spot + (eye - spot).normalized() * 0.03
	var skip: Array[RID] = [items[i].body]
	for turn in 4:
		_ray.exclude = skip
		var hit := cast()
		if not hit or not items[_by_body[hit.rid]].held:
			return true
		if not _glass(items[_by_body[hit.rid]].node):
			return false
		skip.append(hit.rid)
	return false

func _glass(node: Node) -> bool:
	var m := node as MeshInstance3D
	var mat := (m.material_override if m.material_override else m.get_active_material(0)) if m and m.mesh and m.mesh.get_surface_count() else null
	return mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED

# ---- Ends of pipes ------------------------------------------------------------------------

func _open_ends(i: int) -> void:
	var it := items[i]
	if it.rule == &"ground" or it.rule == &"line" or it.box.size.length() < 0.5 or _is_afloat(it):
		return
	for e: Dictionary in pipe_ends(it):
		if _closed(i, e) or _buried(i, e.at) or _lies(i, e):
			continue
		var f := {name = it.name, why = "open", at = e.at, low = e.at, size = it.box.size, gap = 0.0, over = "", note = "r %.2f towards %s" % [e.r, (e.out as Vector3).snapped(Vector3.ONE * 0.01)],
			volume = 0.0, rule = it.rule, small = false, index = i, touching = [], end = e, count = 1}
		f.lead = f
		findings.append(f)

## The round flat ends of a tube, or the two ends of a duct: {at, out, r}.
func pipe_ends(it: Item) -> Array:
	var g: Geom = it.parts[0][0]
	var xf: Transform3D = it.parts[0][1]
	var kit := it.node is MultiMeshInstance3D or it.node is MeshInstance3D and (it.node as MeshInstance3D).mesh.resource_path.begins_with("res://world/kit/")
	if kit:
		var piece := it.name.get_slice(":", it.name.get_slice_count(":") - 1)
		if it.rule == &"stand" or not DUCTS.any(func(n: String) -> bool: return piece.begins_with(n)):
			return []
		var axis := g.box.get_longest_axis_index()
		var way := Vector3.ZERO
		way[axis] = 1.0
		var c := g.box.get_center()
		var half := g.box.size[axis] * 0.5
		var r := minf(g.box.size[(axis + 1) % 3], g.box.size[(axis + 2) % 3]) * 0.5
		var pair: Array = []
		for s: float in [-1.0, 1.0]:
			pair.append({at = xf * (c + way * half * s), out = (xf.basis * way * s).normalized(), r = r})
		return pair
	if not it.long or not it.node is MeshInstance3D or NO_PIPE.any(func(n: String) -> bool: return String(it.node.name).begins_with(n)):
		return []
	# Fans of triangles in one plane about one point
	var fans := {}
	for t in range(0, g.tris.size(), 3):
		for k in 3:
			var v := g.tris[t + k]
			if not fans.has(v):
				fans[v] = PackedInt32Array()
			fans[v].append(t)
	var discs: Array = []
	for v: int in fans:
		var list: PackedInt32Array = fans[v]
		if list.size() < 6 or list.size() > 24:
			continue
		var c := g.points[v]
		var way := Vector3.ZERO
		var r := 0.0
		var flat := true
		for t in list:
			var n := (g.points[g.tris[t + 2]] - g.points[g.tris[t]]).cross(g.points[g.tris[t + 1]] - g.points[g.tris[t]]).normalized()
			if not way:
				way = n
			if absf(n.dot(way)) < 0.999:
				flat = false
				break
			for k in 3:
				r = maxf(r, c.distance_to(g.points[g.tris[t + k]]))
		if flat and r >= 0.02:
			discs.append([c, way, r])
	# A sheet of many small squares, like the sea, is nothing but flat fans; asking each would take minutes
	if discs.size() > 64:
		return []
	var out: Array = []
	for disc: Array in discs:
		var c: Vector3 = disc[0]
		var way: Vector3 = disc[1]
		var r: float = disc[2]
		# The pipe goes on behind it, as wide as it is here, and nothing is in front
		var ahead := -INF
		var behind := INF
		var side := 0.0
		for p in g.points:
			if p.distance_to(c) < maxf(r * 5.0, 0.5):
				var d := way.dot(p - c)
				ahead = maxf(ahead, d)
				behind = minf(behind, d)
				side = maxf(side, (p - c - way * d).length() if absf(d) < r * 0.5 else 0.0)
		if ahead == -behind:
			for v2 in range(0, g.edges.size(), 2):
				for turn in 2:
					var p := g.points[g.edges[v2 + turn]]
					if absf(way.dot(p - c)) < 0.001 and p.distance_to(c) < r * 1.05:
						var d := way.dot(g.points[g.edges[v2 + 1 - turn]] - c)
						ahead = maxf(ahead, d)
						behind = minf(behind, d)
		if minf(ahead, -behind) > r * 0.4 or side > r * 1.25 or g.box.size.length() < r * 8.0:
			continue
		out.append({at = xf * c, out = (xf.basis * (way if ahead <= -behind else -way)).normalized(), r = r * xf.basis.x.length()})
	# A rod that is no pipe: too short to be one, and nobody calls it that
	if not _called_pipe(it):
		return out.filter(func(e: Dictionary) -> bool: return it.box.size.length() > 2.5 and absf(e.out.y) < 0.7 and e.r > 0.035)
	return out

## Something else covers the end, or stands just in front of it, or the pipe has just gone into it.
func _closed(i: int, e: Dictionary) -> bool:
	var side: Vector3 = (e.out as Vector3).cross(Vector3.UP if absf(e.out.y) < 0.9 else Vector3.RIGHT).normalized()
	var hits := 0
	for k in 9:
		var p: Vector3 = e.at + (side.rotated(e.out, TAU * k / 8.0) * e.r * 0.85 if k < 8 else Vector3.ZERO)
		if _hit(i, p - e.out * 0.35, p + e.out * 0.08):
			hits += 1
	return hits >= 5

func _called_pipe(it: Item) -> bool:
	return ["Pipe", "Mains", "Duct", "Hose", "Conduit"].any(func(n: String) -> bool: return n in it.name)

## A length of pipe left lying on the ground or on others like it: open ends are what it has. So does a log or a kerb.
func _lies(i: int, e: Dictionary) -> bool:
	if items[i].node is MeshInstance3D and not _called_pipe(items[i]) and absf(e.out.y) < 0.4:
		return not _hit(i, e.at, e.at + Vector3.DOWN * (e.r * 1.6)).is_empty()
	if not items[i].node is MultiMeshInstance3D or not items[i].name.begins_with("pipe_") or absf(e.out.y) > 0.4:
		return false
	return not _hit(i, e.at, e.at + Vector3.DOWN * (e.r * 3.5)).is_empty()

## Behind the rock, where nobody sees it.
func _buried(i: int, at: Vector3) -> bool:
	var back := 0
	var outside := PhysicsServer3D.space_get_direct_state(_front)
	for d: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]:
		var to := at + d.normalized() * 60.0
		var first := _hit(i, at, to)
		if not first:
			back += 1
			continue
		if not items[_by_body[first.rid]].name.contains("Chunk_"):
			continue
		var q := PhysicsRayQueryParameters3D.create(at, to)
		q.hit_back_faces = false
		var front := outside.intersect_ray(q)
		if not front or front.position.distance_to(at) > first.position.distance_to(at) + 0.002:
			back += 1
	return back >= 7

## For whoever wants to know why: what the things of that name touch.
func ask(name: String) -> void:
	for it in items:
		if name in it.name:
			var to := {}
			for t: Array in it.touching:
				to["%s%s" % [items[t[1]].name, "" if items[t[1]].held else " (loose)"]] = (t[0] as Vector3).snapped(Vector3.ONE * 0.01)
			print("  ASK %s %s from %s size %s held %s %s: %s" % [it.name, it.rule, it.box.position.snapped(Vector3.ONE * 0.01), it.box.size.snapped(Vector3.ONE * 0.01), it.held, it.why, to])

# ---- Report -------------------------------------------------------------------------------

func _describe(i: int) -> Dictionary:
	var it := items[i]
	var low := Vector3(it.middle.x, it.box.position.y, it.middle.z)
	var under := _hit(i, low + Vector3.UP * 0.02, low + Vector3.DOWN * 12.0)
	return {name = it.name, why = it.why, at = it.middle, low = low, size = it.box.size, gap = low.y - under.position.y if under else INF, over = items[_by_body[under.rid]].name if under else "nothing",
		volume = it.volume, note = it.note, rule = it.rule, small = it.small, index = i, touching = it.touching.map(func(t: Array) -> int: return t[1])}
