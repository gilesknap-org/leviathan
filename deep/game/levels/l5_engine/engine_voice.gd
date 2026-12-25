class_name EngineVoice
# The phrases Dr Vance learned, as steps 0 (lowest) to 4 (highest), and the two voices that sound them: iron, and her.
# A STAND-IN until branch puzzles/quiet brings the real phrases and player. Everything in this level asks here and nowhere else,
# so fitting the real ones means changing this file only.

const PHRASES := {
	hello = [0, 3, 2],
	here = [3, 3, 0],
	please = [1, 2, 4, 3],
	go = [0, 2, 3, 4],
	thank_you = [3, 4, 3, 1, 0],
}
const WORDS := {hello = "HELLO", here = "HERE", please = "PLEASE", go = "GO"}
## D F G A C, in semitones from the D the sounds are recorded at.
const PITCH: Array[float] = [0.0, 3.0, 5.0, 7.0, 10.0]
## A note is never told by pitch alone, nor by colour: each has a shape and stands at its own height.
const SHAPES: Array[String] = ["bar", "ring", "square", "triangle", "star"]
const TINT: Array[Color] = [Color("ff8a5a"), Color("ffc070"), Color("9fe8b0"), Color("7fc8ff"), Color("d0a8ff")]

static func phrase(id: String) -> Array:
	return PHRASES[id]

## Which phrase, if any, the last notes struck make up.
static func heard(notes: Array[int]) -> String:
	for id: String in PHRASES:
		var p: Array = PHRASES[id]
		if notes.size() >= p.size() and Array(notes.slice(-p.size())) == p:
			return id
	return ""

static func iron(step: int, parent: Node, at: Vector3, volume := 0.0) -> void:
	var p := EngineSound.play("lug", parent, at, volume, 14.0)
	if p:
		p.pitch_scale = pow(2.0, PITCH[step] / 12.0)

static func hers(step: int, parent: Node, at: Vector3, volume := 0.0) -> void:
	var p := EngineSound.play("hers", parent, at, volume, 40.0)
	if p:
		p.pitch_scale = pow(2.0, PITCH[step] / 12.0)

## A mark of the given note, flat, facing +Z.
static func mark(step: int, size: float, material: Material) -> Node3D:
	var n := Node3D.new()
	var parts: Array = []
	match SHAPES[step]:
		"bar":
			parts = [[Vector3(1.0, 0.3, 0.12), 0.0]]
		"square":
			parts = [[Vector3(0.74, 0.74, 0.12), 0.0]]
		"star":
			parts = [[Vector3(1.0, 0.24, 0.12), 0.0], [Vector3(1.0, 0.24, 0.12), PI / 3.0], [Vector3(1.0, 0.24, 0.12), -PI / 3.0]]
	for part: Array in parts:
		var box := BoxMesh.new()
		box.size = part[0] * size
		var piece := Build.part(n, box, material, Vector3.ZERO)
		piece.rotation.z = part[1]
	if SHAPES[step] == "ring":
		var ring := TorusMesh.new()
		ring.inner_radius = size * 0.26
		ring.outer_radius = size * 0.48
		ring.rings = 24
		ring.ring_segments = 8
		Build.part(n, ring, material, Vector3.ZERO).rotation.x = PI / 2.0
	elif SHAPES[step] == "triangle":
		var tri := PrismMesh.new()
		tri.size = Vector3(0.95, 0.84, 0.12) * size
		Build.part(n, tri, material, Vector3.ZERO)
	return n
