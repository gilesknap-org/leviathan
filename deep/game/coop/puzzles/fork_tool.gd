class_name ForkTool extends Node
# One player's tuning fork. The spanner button strikes it when a listening frill is in the bracket; otherwise, and whenever
# anything hostile is close, the same button is the spanner as ever.

signal struck(ear: Ear, answered: bool)

const REACH := 7.0
const CONE := 14.0
const THREAT := 3.0
## How near two people stand to trade forks: across a narrow gap, but not a wide one.
const TRADE := 3.0
const FIFTH := {high = 440.0, low = 293.7}

static var _tones := {}

var player: Player
var slot := 0
## "high" or "low".
var note := "high"
var target: Ear
var _wait := 0.0
var _swap := 0.0
var _hud: ForkHud

class Before extends Node:
	var tool: ForkTool
	func _init(of_: ForkTool) -> void:
		tool = of_
		process_physics_priority = -1
	func _physics_process(delta: float) -> void:
		# Our own doings are heard on the partner's machine too.
		Coop.echo.mine += 1
		tool._before(delta)
		Coop.echo.mine -= 1

static func of(who: Node) -> ForkTool:
	return who.get_node_or_null(^"ForkTool") as ForkTool

func setup(who: Player) -> void:
	player = who
	slot = Pair.slot_of(who)
	note = ForkBox.note_of(slot)
	name = "ForkTool"
	add_child(Before.new(self))
	if player.controlled:
		_hud = ForkHud.new()
		add_child(_hud)
		_hud.setup(self)
		# Worked out now rather than at the first strike, which it would hold up.
		for pitch: float in FIFTH.values():
			tone(pitch)
		_ready_hands()

## The two forks, each a pair of hands of its own: tall and narrow, short and broad.
func _ready_hands() -> void:
	var hands := player.arsenal.hands
	for kind: String in FIFTH:
		var id := StringName("fork_" + kind)
		if hands.models.has(id):
			continue
		var model := FpModel.new()
		hands.add_child(model)
		model.setup(&"arms")
		model.hide()
		hands.models[id] = model
		var grip := BoneAttachment3D.new()
		model.find_children("*", "Skeleton3D", true, false)[0].add_child(grip)
		grip.bone_name = "hand_r"
		var fork := _shape(kind)
		grip.add_child(fork)
		fork.transform = Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3(0, 0.065, 0.035))
		model._dress(fork)

func _shape(kind: String) -> Node3D:
	var half := 0.014 if kind == "high" else 0.032
	var long := 0.17 if kind == "high" else 0.12
	var fork := Node3D.new()
	var parts := [[Build.tube(0.006, 0.007, 0.1, 8), Vector3.ZERO],
		[Build.block(Vector3(half * 2 + 0.01, 0.012, 0.01), 0.003), Vector3(0, 0.055, 0)]]
	for side: float in [-1.0, 1.0]:
		parts.append([Build.block(Vector3(0.01, long, 0.01), 0.002), Vector3(side * half, 0.055 + long * 0.5, 0)])
	for part: Array in parts:
		var m := MeshInstance3D.new()
		m.mesh = part[0]
		m.position = part[1]
		m.set_surface_override_material(0, Build.paint("c8d0d4", 0.45, 0.35))
		fork.add_child(m)
	return fork

## Hold the fork up and strike it.
func show_strike() -> void:
	var hands := player.arsenal.hands
	var id := StringName("fork_" + note)
	hands.borrow(id, 0.45)
	hands.models[id].play(&"use", 0.45)

func _before(delta: float) -> void:
	if not is_instance_valid(player):
		return
	_wait = maxf(_wait - delta, 0.0)
	note = ForkBox.note_of(slot)
	target = null
	if not player.alive or player.get("down") == true:
		return
	target = _aim()
	if target and player.motor.pressed(&"melee"):
		# Ours, not the spanner's.
		player.arsenal._busy = maxf(player.arsenal._busy, 0.25)
		if _wait <= 0.0:
			strike(target)
	_offer(delta)

func strike(ear: Ear) -> void:
	_wait = 0.35
	var good := ear.hears(note)
	ear.ask(&"strike", slot, [note, Coop.clock()])
	ring(note, player.global_position + Vector3.UP * 1.3, 0.0 if good else -10.0)
	if player.controlled:
		show_strike()
		# High is a light quick buzz, low a slow heavy one, so the hands can tell them apart as well.
		Settings.rumble(0.0 if note == "high" else 0.7, 0.8 if note == "high" else 0.0, 0.18 if note == "high" else 0.4)
	struck.emit(ear, good)

func _aim() -> Ear:
	for enemy: Node3D in get_tree().get_nodes_in_group(&"enemy"):
		if enemy.get("alive") and enemy.global_position.distance_to(player.global_position) < THREAT:
			return null
	var eye := player.view.aim_origin()
	var best: Ear
	var least := CONE
	for ear: Ear in get_tree().get_nodes_in_group(&"ear"):
		var to := ear.global_position - eye
		if to.length() > REACH or to.length() < 0.01:
			continue
		var angle := rad_to_deg(player.view.forward().angle_to(to))
		if to.length() < TRADE:
			angle *= 0.5
		if angle < least:
			var hit := RopePath._ray(player.get_world_3d().direct_space_state, eye, ear.global_position)
			if hit and (hit.position as Vector3).distance_to(ear.global_position) > 0.6:
				continue
			least = angle
			best = ear
	return best

## Standing close and looking at each other, both holding use, trades forks.
func _offer(delta: float) -> void:
	var partner := Pair.partner_of(player)
	var ready := false
	if partner and Pair.is_up(partner) and not is_instance_valid(player.interact.target):
		var to := CoopLine.chest(partner) - player.view.aim_origin()
		ready = to.length() < TRADE and player.view.forward().angle_to(to) < 0.7 and player.motor.held(&"interact")
	_swap = _swap + delta if ready else 0.0
	ForkBox.offer(slot, _swap > 0.5)

static func ring(kind: String, at: Variant, volume := 0.0) -> void:
	var p: Node
	if at == null:
		p = AudioStreamPlayer.new()
	else:
		p = AudioStreamPlayer3D.new()
		p.unit_size = 9.0
		p.max_distance = 60.0
	(Engine.get_main_loop() as SceneTree).root.add_child(p)
	if at != null:
		p.global_position = at
	p.stream = tone(FIFTH[kind])
	p.volume_db = volume - 4.0
	p.bus = &"Sfx"
	p.play()
	p.finished.connect(p.queue_free)

## A struck fork: a clean note, a bright edge that dies at once, and a long tail.
static func tone(pitch: float) -> AudioStreamWAV:
	if not _tones.has(pitch):
		var rate := 22050
		var bytes := PackedByteArray()
		var n := int(rate * 2.4)
		bytes.resize(n * 2)
		for i in n:
			var t := float(i) / rate
			var v := sin(TAU * pitch * t) * exp(-1.5 * t) * 0.55 + sin(TAU * pitch * 6.27 * t) * exp(-14.0 * t) * 0.18 \
				+ sin(TAU * (pitch + 0.8) * t) * exp(-1.1 * t) * 0.18
			bytes.encode_s16(i * 2, int(clampf(v * minf(t * 400.0, 1.0) * minf((n - i) / 900.0, 1.0), -1.0, 1.0) * 30000.0))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = rate
		wav.data = bytes
		_tones[pitch] = wav
	return _tones[pitch]
