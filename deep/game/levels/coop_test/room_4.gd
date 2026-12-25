extends "res://levels/coop_test/room.gd"
# Cargo: the driver owns across, the rider owns up and down, and only the rider keeps going when the rails stop.

const YARD := -7.0
var crane: Crane
var levers: Array[Handle] = []
var steam: HazardVolume
var _clock := 0.0

func _build() -> void:
	slab(Vector3(-8, -0.4, 0), Vector3(8, 0, -4), "474c50")
	slab(Vector3(-8, YARD, 0), Vector3(8, -0.4, -0.4))
	slab(Vector3(-8.4, YARD - 0.4, 0), Vector3(8.4, YARD, -31))
	for x: float in [-8.4, 8.0]:
		slab(Vector3(x, YARD, 0), Vector3(x + 0.4, 7, -31))
	slab(Vector3(-8.4, 7, 0), Vector3(8.4, 7.4, -31), "3b4044")
	CoopKit.end_wall(self, Vector3(-8, 0, 0), Vector3(8, 7, 0), 0.4, -2.2, 2.2, 0, 3.4)
	crane = Crane.new()
	crane.name = "Crane"
	crane.position = Vector3(0, 0, -6)
	crane.half_width = 6.0
	crane.length = 11.0
	crane.top = 5.0
	add_child(crane)
	for x: float in [-7.4, 7.4]:
		for z: float in [-6.0, -11.5, -17.0]:
			CoopKit.slab(self, Vector3(x - 0.65, 5.08, z - 0.1), Vector3(x + 0.65, 5.3, z + 0.1), "4a5055", false)
	levers.append(crane.add_cab("1", Vector3(-5, 0, 3.0)))
	# The court: a wall too high to climb and too far for the hook.
	slab(Vector3(-8, YARD, -20), Vector3(8, -2.4, -20.5), "6a5a3c")
	slab(Vector3(-8, -0.4, -25), Vector3(8, 0, -29), "474c50")
	slab(Vector3(-8, YARD, -28.6), Vector3(8, -0.4, -29))
	var ladder := Ladder.new()
	ladder.name = "Ladder"
	ladder.size = Vector3(0.8, 7.0, 0.9)
	ladder.position = Vector3(3, YARD, -24.8)
	add_child(ladder)
	slab(Vector3(1.8, YARD, -25), Vector3(4.2, -0.4, -25.3), "4a5055")
	levers.append(crane.add_cab("2", Vector3(-4, 0, -19.6), 180.0))
	for box: Array in [[Vector3(-6, YARD, -8), Vector3(-1, -4.4, -11)], [Vector3(1, YARD, -13), Vector3(6, -4.4, -16)], [Vector3(-7, YARD, -14), Vector3(-3, -1.8, -17)]]:
		slab(box[0], box[1], "7a4a32")
	# Steam across the high way, in breaths. Go under it, or wait.
	steam = HazardVolume.new()
	steam.name = "Steam"
	steam.size = Vector3(16, 3.6, 0.9)
	steam.position = Vector3(0, 1.4, -12)
	steam.damage = 20.0
	add_child(steam)
	for x: float in [-7.0, 0.0, 7.0]:
		lamp(Vector3(x, 6, -8), 12.0, 1.4)
		lamp(Vector3(x, 5, -24), 12.0, 1.4)
	catcher(Vector3(0, YARD + 0.9, -10), Vector3(16, 0.9, 19.8), [Vector3(1, 0, -2.4)])
	finish(Vector3(-8, 0, 0), Vector3(8, 7, 0), -29, 0)

func _physics_process(delta: float) -> void:
	_clock = fmod(_clock + delta, 6.0)
	steam.active = _clock < 2.6
	if steam.active and Engine.get_physics_frames() % 9 == 0:
		Fx.burst(&"steam", steam.to_global(Vector3(randf_range(-7, 7), randf_range(-1.5, 1.5), 0)), Vector3.UP, 1.4)
