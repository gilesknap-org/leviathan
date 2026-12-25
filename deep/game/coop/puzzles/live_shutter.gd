class_name LiveShutter extends Mover
# Opens while something live is near it: a suit at the far end of a powered Line, or a ring the Line ends on.
# Falls slowly without. The handle inside lifts it by hand, for walking back to the start.

@export var near := 4.5
## Side of the hand crank, or 0 for none. +1 is this node's +Z.
@export var crank_side := 0
## Once this flag is set it is up for good.
@export var open_for_good := &""

var _lamp: StandardMaterial3D

func _init() -> void:
	travel = Vector3(0, 2.7, 0)
	seconds = 0.8
	close_seconds = 2.6
	keeps = false
	colour = "4a5a66"

func _ready() -> void:
	super()
	# Slats, and a worn yellow foot
	for side: float in [-1.0, 1.0]:
		for y in range(1, int(size.y / 0.27)):
			Build.part(body, Build.block(Vector3(size.x - 0.04, 0.05, 0.03), 0.01), Build.paint("3a464f", 0.7, 0.5), Vector3(0, size.y * -0.5 + 0.27 * y, side * size.z * 0.5))
		Build.part(body, Build.block(Vector3(size.x - 0.02, 0.14, 0.03), 0.01), Build.paint("b98a25", 0.3, 0.7), Vector3(0, size.y * -0.5 + 0.08, side * size.z * 0.5))
	_lamp = Build.paint("5ab4ff", 0.0, 0.3, 2.5).duplicate()
	for z: float in [-0.25, 0.25]:
		Build.part(self, Build.ball(Vector3.ONE * 0.1, 8), _lamp, Vector3(size.x * 0.5 - 0.2, size.y * 0.5 + 0.25, z))
		Build.part(self, Build.tube(0.015, 0.015, 0.62), Build.paint("4a5055", 0.7, 0.5), Vector3(size.x * 0.5 + 0.11, size.y * 0.5 + 0.25, z), Vector3(0, 0, 90))
	# Along the outside of the frame, so that either of them holds the other
	Build.part(self, Build.tube(0.015, 0.015, 0.5), Build.paint("4a5055", 0.7, 0.5), Vector3(size.x * 0.5 + 0.4, size.y * 0.5 + 0.25, 0), Vector3(90, 0, 0))
	if crank_side:
		var crank := Handle.new()
		crank.name = "Crank"
		crank.verb = "to raise the shutter"
		crank.position = Vector3(-size.x * 0.5 + 0.3, -0.2, 0.35 * crank_side)
		add_child(crank)
		Build.part(crank, Build.tube(0.16, 0.16, 0.05), Build.paint("8f9599", 0.9, 0.35), Vector3.ZERO, Vector3(90, 0, 0))
		Build.part(crank, Build.block(Vector3(0.54, 0.06, 0.05)), Build.paint("4a5055", 0.7, 0.5), Vector3(-0.27, 0, -0.04 * crank_side))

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
	_lamp.emission_energy_multiplier = 3.0 if wanted else 0.15
