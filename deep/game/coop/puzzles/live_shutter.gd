class_name LiveShutter extends Mover
# Opens while something live is near it: a suit at the far end of a powered Line, or a ring the Line ends on.
# Falls slowly without. The handle inside lifts it by hand, for walking back to the start.

@export var near := 4.5
## Side of the hand crank, or 0 for none. +1 is this node's +Z.
@export var crank_side := 0
## Once this flag is set it is up for good.
@export var open_for_good := &""
## Height of a fixed steel plate above the opening. With one the shutter rolls up into a box at its foot; without, it slides up whole.
@export var head := 0.0

var _lamp: StandardMaterial3D
var _slats: Array[Node3D] = []

func _init() -> void:
	travel = Vector3(0, 2.7, 0)
	seconds = 0.8
	close_seconds = 2.6
	keeps = false
	colour = "4a5a66"

func _ready() -> void:
	super()
	_lamp = Build.paint("5ab4ff", 0.0, 0.3, 2.5).duplicate()
	if head > 0.0:
		_roller()
	else:
		_slab()
	if crank_side:
		var crank := Handle.new()
		crank.name = "Crank"
		crank.verb = "to raise the shutter"
		crank.position = Vector3(-size.x * 0.5 + 0.3, 0.1 if head else -0.2, 0.35 * crank_side)
		add_child(crank)
		Build.part(crank, Build.tube(0.16, 0.16, 0.05), Build.paint("8f9599", 0.9, 0.35), Vector3.ZERO, Vector3(90, 0, 0))
		Build.part(crank, Build.block(Vector3(0.54, 0.06, 0.05)), Build.paint("4a5055", 0.7, 0.5), Vector3(-0.27, 0, -0.04 * crank_side))

func _slab() -> void:
	# Slats, and a worn yellow foot
	for side: float in [-1.0, 1.0]:
		for y in range(1, int(size.y / 0.27)):
			Build.part(body, Build.block(Vector3(size.x - 0.04, 0.05, 0.03), 0.01), Build.paint("3a464f", 0.7, 0.5), Vector3(0, size.y * -0.5 + 0.27 * y, side * size.z * 0.5))
		Build.part(body, Build.block(Vector3(size.x - 0.02, 0.14, 0.03), 0.01), Build.paint("b98a25", 0.3, 0.7), Vector3(0, size.y * -0.5 + 0.08, side * size.z * 0.5))
	for z: float in [-0.25, 0.25]:
		Build.part(self, Build.ball(Vector3.ONE * 0.1, 8), _lamp, Vector3(size.x * 0.5 - 0.2, size.y * 0.5 + 0.25, z))
		Build.part(self, Build.tube(0.015, 0.015, 0.62), Build.paint("4a5055", 0.7, 0.5), Vector3(size.x * 0.5 + 0.11, size.y * 0.5 + 0.25, z), Vector3(0, 0, 90))
	# Along the outside of the frame, so that either of them holds the other
	Build.part(self, Build.tube(0.015, 0.015, 0.5), Build.paint("4a5055", 0.7, 0.5), Vector3(size.x * 0.5 + 0.4, size.y * 0.5 + 0.25, 0), Vector3(90, 0, 0))

## Slats that go into a box, one after another, and a plate above it that stays: what goes through the wall up there goes on
## doing so. See sleeve().
func _roller() -> void:
	(body.find_children("*", "MeshInstance3D", true, false)[0] as Node3D).hide()
	var top := size.y * 0.5
	var steel := Build.paint("4a5055", 0.7, 0.5)
	var many := roundi(size.y / 0.2)
	var tall := size.y / many
	for i in many:
		var foot := i == 0
		var slat := Build.joint(body, "Slat%d" % i, Vector3(0, tall * (i + 0.5) - top, 0))
		Build.part(slat, Build.block(Vector3(size.x - 0.04, tall - 0.02, 0.05), 0.015), Build.paint("b98a25" if foot else "5d6b74", 0.3, 0.65))
		Build.part(slat, Build.block(Vector3(size.x - 0.05, 0.03, 0.03), 0.005), Build.paint("2f383e", 0.5, 0.6), Vector3(0, tall * 0.5, 0))
		_slats.append(slat)
	for side: float in [-1.0, 1.0]:
		Build.part(self, Build.block(Vector3(0.07, size.y, 0.16), 0.01), steel, Vector3(side * (size.x * 0.5 - 0.015), 0, 0))
	Build.part(self, Build.block(Vector3(size.x, 0.24, 0.3), 0.03), Build.paint("5d6b74", 0.3, 0.65), Vector3(0, top + 0.1, 0))
	for z: float in [-0.17, 0.17]:
		Build.part(self, Build.ball(Vector3.ONE * 0.1, 8), _lamp, Vector3(size.x * 0.5 - 0.2, top + 0.1, z))
	var plate := Vector3(size.x, head, 0.06)
	var at := Vector3(0, top + head * 0.5, 0)
	Build.part(self, Build.block(plate - Vector3(0.006, 0, 0), 0.01), Build.paint("5d6b74", 0.3, 0.65), at)
	for side: float in [-1.0, 1.0]:
		# Angle iron round its edge, on both faces
		for z: float in [-0.05, 0.05]:
			Build.part(self, Build.block(Vector3(0.08, head, 0.04), 0.008), steel, Vector3(side * (size.x * 0.5 - 0.04), at.y, z))
			if side > 0.0:
				Build.part(self, Build.block(Vector3(size.x - 0.004, 0.08, 0.036), 0.008), steel, Vector3(0, top + head - 0.042, z))
	var fixed := StaticBody3D.new()
	fixed.collision_layer = Layers.WORLD
	fixed.collision_mask = 0
	fixed.set_meta(&"surface", &"metal")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = plate
	shape.shape = box
	fixed.add_child(shape)
	fixed.position = at
	add_child(fixed)

## A sleeve and its flanges where a pipe of radius `r` goes through the plate, in this node's own space.
func sleeve(at: Vector3, along: Vector3, r: float) -> void:
	var steel := Build.paint("3a4248", 0.6, 0.55)
	var axis := Build.joint(self, "Sleeve", at)
	axis.basis = Basis.looking_at(along, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
	Build.part(axis, Build.tube(r + 0.025, r + 0.025, 0.24), steel)
	for side: float in [-1.0, 1.0]:
		Build.part(axis, Build.tube(r + 0.08, r + 0.08, 0.03), steel, Vector3(0, side * 0.075, 0))

func fed() -> bool:
	var line := CoopLine.current
	if not is_instance_valid(line):
		return false
	var who := line.energised()
	return who != "" and line.where(who).distance_to(global_position) < near

func run(delta: float) -> void:
	wanted = fed() or hands("Crank") > 0 or open_for_good != &"" and bool(Game.flag(open_for_good))
	super(delta)

func follow(delta: float) -> void:
	super(delta)
	for slat in _slats:
		slat.visible = slat.position.y + body.position.y < size.y * 0.5 + 0.1
	_lamp.emission_energy_multiplier = 3.0 if wanted else 0.15
