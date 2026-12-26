extends Node
# Nobody looks through a piece of the kit: the walls from in front and from behind, and what a player walks round from all sides and above.
# A face turned away is not drawn, so where one comes first, one sees through the piece to whatever lies beyond. What hangs on a wall has
# no back and need not have one, nor have ceilings, floors and corners.

const CELLS := 40
const SIDES: Array[Vector3] = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.UP]
const WALKED_ROUND: Array[String] = ["barrel", "boulder", "cable_reel", "container", "crate", "drill_", "fridge", "gas_bottle", "generator",
	"lathe", "locker", "mine_cart", "minecart", "pallet", "pillar", "pump", "sandbags", "sign_no_flame", "table", "tank", "vending"]
# Seen into on purpose; the last stands in no level
const LEFT_OUT: Array[String] = ["drill_pipe_wound", "pump_bank"]
const MOST := 0.04
enum Drawn { FRONT, BOTH, THROUGH }

var _alpha := RegEx.create_from_string("(?m)^[^/\n]*\\bALPHA\\b\\s*[*]?=")

func run() -> Array[String]:
	var bad: Array[String] = []
	for file in DirAccess.get_files_at("res://world/kit"):
		var piece := file.trim_suffix(".res")
		var wall := piece.begins_with("wall_")
		if not wall and (piece in LEFT_OUT or not WALKED_ROUND.any(func(w: String) -> bool: return piece.begins_with(w))):
			continue
		var mesh := load("res://world/kit/" + file) as ArrayMesh if file.ends_with(".res") else null
		if not mesh:
			continue
		for side: Vector3 in (SIDES.slice(0, 2) if wall else SIDES):
			var open := _open(mesh, side)
			if open > MOST:
				bad.append("%s: one sees through %d %% of it, looking from %s" % [piece, roundi(open * 100), side])
	return bad

# The share of what is seen of the piece from that side where a face turned away comes first
func _open(mesh: ArrayMesh, side: Vector3) -> float:
	var turn := Basis.looking_at(-side, Vector3.UP if absf(side.y) < 0.5 else Vector3.FORWARD).inverse()
	var box := Transform3D(turn) * mesh.get_aabb()
	var step := Vector2(box.size.x, box.size.y) / CELLS
	var near := PackedFloat32Array()
	near.resize(CELLS * CELLS)
	near.fill(-INF)
	var away := PackedByteArray()
	away.resize(CELLS * CELLS)
	for s in mesh.get_surface_count():
		var drawn := _drawn(mesh.surface_get_material(s))
		if drawn == Drawn.THROUGH:
			continue
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = Transform3D(turn, -box.position) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var at: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, at.size(), 3):
			var p := v[at[t]]; var q := v[at[t + 1]]; var r := v[at[t + 2]]
			var n := (r - p).cross(q - p)
			if absf(n.z) < 1e-9:
				continue
			var lo := p.min(q).min(r)
			var hi := p.max(q).max(r)
			for x in range(maxi(ceili(lo.x / step.x - 0.5), 0), mini(floori(hi.x / step.x - 0.5), CELLS - 1) + 1):
				for y in range(maxi(ceili(lo.y / step.y - 0.5), 0), mini(floori(hi.y / step.y - 0.5), CELLS - 1) + 1):
					var c := Vector2((x + 0.5) * step.x, (y + 0.5) * step.y)
					var z := p.z - (n.x * (c.x - p.x) + n.y * (c.y - p.y)) / n.z
					var i := x * CELLS + y
					if z > near[i] and Geometry2D.point_is_inside_triangle(c, Vector2(p.x, p.y), Vector2(q.x, q.y), Vector2(r.x, r.y)):
						near[i] = z
						away[i] = 1 if n.z < 0.0 and drawn == Drawn.FRONT else 0
	var seen := CELLS * CELLS - near.count(-INF)
	return float(away.count(1)) / maxi(seen, 1)

# Whether a material is drawn from the front only, from both sides, or can be seen through anyway
func _drawn(mat: Material) -> Drawn:
	if mat is BaseMaterial3D:
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return Drawn.THROUGH
		return Drawn.BOTH if mat.cull_mode == BaseMaterial3D.CULL_DISABLED else Drawn.FRONT
	var code: String = mat.shader.code if mat is ShaderMaterial and mat.shader else ""
	if "blend_" in code or _alpha.search(code):
		return Drawn.THROUGH
	return Drawn.BOTH if "cull_disabled" in code else Drawn.FRONT
