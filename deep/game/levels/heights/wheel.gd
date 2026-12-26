class_name HeightsWheel extends Node3D
# The big wheel. Node stands at the hub, axle along x. Twelve cars hang from the rim and can be ridden.
# Pull the lever and stay near the booth to bring Mr Dobbs down; after that it runs by itself.

signal rescued

const RADIUS := 10.5
const HANG := 2.1
const CARS := 12
## Seconds to bring him down, and for one free turn.
const RESCUE := 62.0
const TURN := 84.0
const LEASH := 15.0

@export var booth := Vector3(6, -13, 7)
@export var fight: EncounterZone

var angle := 0.0
var speed := 0.0
var holding := false
var free := false
var boss: Node3D
var _rotor: Node3D
var _cars: Array[AnimatableBody3D] = []
var _gates: Array = []
var _lever: Interactable
var _hum: AudioStreamPlayer3D
var _alone := 0.0
var _greeted := false
var _dobbs: Node3D
var _blink: OmniLight3D
var _clock := 0.0

func _ready() -> void:
	add_to_group(&"heights_wheel")
	_rotor = HeightsParts.part(self, "wheel")
	add_child(_rotor)
	for i in CARS:
		var car := HeightsParts.body(&"wood")
		car.name = "Car%d" % i
		car.add_child(HeightsParts.part(self, "gondola_" + ["coral", "butter", "mint"][i % 3]))
		HeightsParts.block(car, Vector3(1.84, 0.12, 1.7), Vector3(0, -HANG - 0.06, 0))
		for z: float in [-0.85, 0.85]:
			HeightsParts.block(car, Vector3(1.84, 1.0, 0.1), Vector3(0, -HANG + 0.5, z))
			for x: float in [-0.92, 0.92]:
				HeightsParts.block(car, Vector3(0.08, 1.0, 0.4), Vector3(x, -HANG + 0.5, z * 0.76))
		HeightsParts.block(car, Vector3(2.4, 0.1, 2.4), Vector3(0, -0.2, 0))
		var gate: Array[CollisionShape3D] = []
		for x: float in [-0.92, 0.92]:
			gate.append(HeightsParts.block(car, Vector3(0.06, 1.1, 0.94), Vector3(x, -HANG + 0.55, 0)))
		_gates.append(gate)
		add_child(car)
		_cars.append(car)
	_lever = Interactable.new()
	_lever.name = "Lever"
	_lever.verb = "Pull the lever"
	_lever.extra_reach = 0.4
	_lever.position = booth + Vector3(0, 1.2, 0.8)
	add_child(_lever)
	_lever.used.connect(_pull)
	_dobbs = HeightsDobbs.new()
	_dobbs.position = Vector3(0, -HANG + 0.46, 0.5)
	_cars[0].add_child(_dobbs)
	_blink = OmniLight3D.new()
	_blink.light_color = Color("ffd070")
	_blink.omni_range = 9.0
	_blink.position = Vector3(0, -0.6, 0)
	_cars[0].add_child(_blink)
	if Game.flag(&"saved_dobbs"):
		_run_free()
	_place()

func _run_free() -> void:
	free = true
	speed = TAU / TURN
	_lever.enabled = false
	_dobbs.hide()
	_blink.hide()

func _pull(player: Player) -> void:
	if free or holding:
		return
	Sfx.play(&"switch", _lever.global_position, 4.0)
	holding = true
	_lever.enabled = false
	_alone = 0.0
	if not _hum:
		_hum = HeightsParts.play(self, "wheel_organ", Vector3(0, -8, 0), 0.0, 1.0, 90.0, true)
	elif _hum.stream:
		_hum.stream_paused = false
	if fight and not fight.running and not fight.done:
		fight.start()
	Game.set_objective("Stay by the lever")
	player.view.add_trauma(0.15)

func _stop() -> void:
	holding = false
	_lever.enabled = true
	Sfx.play(&"metal_groan", global_position + Vector3.DOWN * 6.0, 6.0)
	if _hum:
		_hum.stream_paused = true
	Game.set_objective("Pull the lever again")

func _physics_process(delta: float) -> void:
	_clock += delta
	var want := 0.0
	if holding:
		want = PI / RESCUE
		var p := HeightsParts.player(self)
		_alone = _alone + delta if p and p.global_position.distance_to(to_global(booth)) > LEASH else 0.0
		if _alone > 2.5:
			_stop()
		if angle >= PI:
			_arrive()
	elif free:
		want = TAU / TURN
	if not free and not _greeted:
		_greet()
	speed = move_toward(speed, want, delta * 0.05)
	if speed > 0.0:
		angle += speed * delta
		if free:
			angle = fposmod(angle, TAU)
		_place()
	_blink.light_energy = 3.0 * pow(0.5 + 0.5 * sin(_clock * 3.2), 4.0)

func _place() -> void:
	_rotor.rotation.x = angle
	for i in CARS:
		var a := PI * 0.5 + TAU * i / CARS - angle
		# The mesh turns by +angle about x: up goes towards +z
		var at := Vector3(0, sin(a), cos(a)) * RADIUS
		var car := _cars[i]
		car.position = at
		car.rotation.x = sin(_clock * 0.8 + i * 1.7) * 0.012 * minf(speed * 20.0, 1.0)
		var low := at.y < -RADIUS + 1.0
		for g: CollisionShape3D in _gates[i]:
			g.disabled = low

func _greet() -> void:
	var p := HeightsParts.player(self)
	if not p or p.global_position.distance_to(to_global(booth)) > 7.0 or Story.in_cutscene or Game.in_combat():
		return
	_greeted = true
	_dobbs.wave()
	var lines: Array = Story.script_data.get("chatter", {}).get("dobbs", {}).get("found", [[]])[0]
	for line: Dictionary in lines:
		await Story.say_line(line)

func _arrive() -> void:
	angle = PI
	holding = false
	speed = 0.0
	_place()
	Game.set_flag(&"saved_dobbs")
	HeightsParts.chirp(self, "coin", 0.8)
	Game.toast.emit("Mr Dobbs has gone to put the kettle on", &"")
	rescued.emit()
	await get_tree().create_timer(4.0, false).timeout
	_dobbs.hide()
	_blink.hide()
	free = true
	Game.set_objective(HeightsLevel.goal())

## Somebody is looking: wave.
func telescope() -> void:
	if not free:
		_dobbs.wave(12.0)

func ride_height() -> float:
	return RADIUS
