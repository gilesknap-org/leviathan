class_name HeightsWheel extends Node3D
# The big wheel. Node stands at the hub, axle along x. Twelve cars hang from the rim and can be ridden.
# Pull the lever and stay near the booth, or ride along, to bring Mr Dobbs down; after that it runs by itself.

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
	_rotor.add_to_group(&"coop_moving")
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
	elif Coop.guest:
		Game.flag_changed.connect(func(id: StringName, _v: Variant) -> void:
			if id == &"saved_dobbs":
				_let_him_go())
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
	_lever.enabled = false
	_alone = 0.0
	Coop.tell(self, &"turn", true)
	if fight and not fight.running and not fight.done:
		fight.start()
	Game.set_objective("Stay by the lever")
	player.view.add_trauma(0.15)

## On both machines: the organ, and whether somebody holds it going. The host turns it.
func coop_told(what: StringName, value: Variant) -> void:
	if what == &"wave":
		_dobbs.wave(value if value else 6.0)
		return
	holding = value
	if holding and not _hum:
		_hum = HeightsParts.play(self, "wheel_organ", Vector3(0, -8, 0), 0.0, 1.0, 90.0, true)
	elif _hum and (_hum.stream or not holding):
		_hum.stream_paused = not holding

func _stop() -> void:
	Coop.tell(self, &"turn", false)
	_lever.enabled = true
	Sfx.play(&"metal_groan", global_position + Vector3.DOWN * 6.0, 6.0)
	Game.set_objective(HeightsLevel.goal())

func _physics_process(delta: float) -> void:
	_clock += delta
	_blink.light_energy = 3.0 * pow(0.5 + 0.5 * sin(_clock * 3.2), 4.0)
	if Coop.guest:
		# It goes round as the host says; here only the gates
		for i in CARS:
			_gate(i)
		return
	var want := 0.0
	var aboard := _aboard()
	if holding:
		_alone = 0.0 if aboard or HeightsParts.anyone(self, to_global(booth), LEASH) else _alone + delta
		if _alone > 2.5:
			_stop()
	# Nobody is left hanging: with somebody in a shut car it goes on, whether it is held or not
	if holding or aboard and not Game.flag(&"saved_dobbs"):
		want = PI / RESCUE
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

func _place() -> void:
	_rotor.rotation.x = angle
	for i in CARS:
		var a := PI * 0.5 + TAU * i / CARS - angle
		# The mesh turns by +angle about x: up goes towards +z
		var at := Vector3(0, sin(a), cos(a)) * RADIUS
		var car := _cars[i]
		car.position = at
		car.rotation.x = sin(_clock * 0.8 + i * 1.7) * 0.012 * minf(speed * 20.0, 1.0)
		_gate(i)

func _gate(i: int) -> void:
	var low := _cars[i].position.y < -RADIUS + 1.0
	for g: CollisionShape3D in _gates[i]:
		g.disabled = low

## Whether somebody sits in a car that has left the platform.
func _aboard() -> bool:
	for p in Coop.players():
		for car in _cars:
			var at := p.global_position - car.global_position
			if car.position.y >= -RADIUS + 1.0 and absf(at.x) < 0.95 and absf(at.z) < 0.9 and at.y > -HANG - 0.4 and at.y < 0.0:
				return true
	return false

func _greet() -> void:
	if not HeightsParts.anyone(self, to_global(booth), 7.0) or Story.in_cutscene or Game.in_combat():
		return
	_greeted = true
	Coop.tell(self, &"wave")
	var lines: Array = Story.script_data.get("chatter", {}).get("dobbs", {}).get("found", [[]])[0]
	for line: Dictionary in lines:
		await Story.say_line(line)

func _arrive() -> void:
	angle = PI
	holding = false
	speed = 0.0
	_place()
	Game.set_flag(&"saved_dobbs")
	HeightsParts.share(self, "coin", 0.8)
	Game.toast.emit("Mr Dobbs has gone to put the kettle on", &"")
	rescued.emit()
	await _let_him_go()
	Game.set_objective(HeightsLevel.goal())

func _let_him_go() -> void:
	await get_tree().create_timer(4.0, false).timeout
	_dobbs.hide()
	_blink.hide()
	free = true

## Somebody is looking: wave.
func telescope() -> void:
	if not free:
		Coop.tell(self, &"wave", 12.0)

func ride_height() -> float:
	return RADIUS
