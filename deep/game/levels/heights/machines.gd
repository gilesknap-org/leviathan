class_name HeightsMachine extends Interactable
# Fairground machinery with a lever: the galloping ponies, and the dodgem floor. Fun, and useful against a mascot.

@export_enum("ponies", "rink") var what := "ponies"
## Middle of the machine, in level space, and how far it reaches (half sizes for the rink).
@export var centre := Vector3.ZERO
@export var reach := Vector3(4.6, 3, 4.6)
@export var run_time := 7.0
@export var rest_time := 16.0

var going := 0.0
var _rest := 0.0
var _deck: AnimatableBody3D
var _ponies: Array[Node3D] = []
var _turn := 0.0
var _speed := 0.0
var _clock := 0.0
var _hurt := {}
var _music: AudioStreamPlayer3D
var _light := OmniLight3D.new()

func _ready() -> void:
	super()
	add_to_group(&"heights_machine")
	extra_reach = 0.4
	verb = "Start the ponies" if what == "ponies" else "Switch on the dodgem floor"
	if what == "ponies":
		_deck = HeightsParts.body(&"wood")
		_deck.name = "Deck"
		add_child(_deck)
		_deck.global_position = centre
		_deck.add_child(HeightsParts.part(self, "carousel"))
		var s := CollisionShape3D.new()
		var c := CylinderShape3D.new()
		c.radius = 4.5
		c.height = 0.3
		s.shape = c
		s.position.y = 0.15
		_deck.add_child(s)
		s = CollisionShape3D.new()
		c = CylinderShape3D.new()
		c.radius = 1.25
		c.height = 3.6
		s.shape = c
		s.position.y = 1.8
		_deck.add_child(s)
		HeightsParts.block(_deck, Vector3(5, 0.3, 5), Vector3(0, 4.4, 0))
		for i in 12:
			var p := HeightsParts.part(self, "pony_" + ["white", "butter", "sky", "rose"][i % 4])
			var a := TAU * i / 12.0
			var r := 3.6 if i % 2 == 0 else 2.3
			p.position = Vector3(cos(a) * r, 1.45, sin(a) * r)
			p.rotation.y = -a
			p.set_meta(&"phase", i * 1.9)
			_deck.add_child(p)
			_ponies.append(p)
	else:
		_light.light_color = Color("8fd8ff")
		_light.omni_range = 14.0
		_light.light_energy = 0.0
		add_child(_light)
		_light.global_position = centre + Vector3.UP * 2.5

func can_use(p: Player) -> bool:
	return super(p) and going <= 0.0 and _rest <= 0.0

func _use(_player: Player) -> void:
	Coop.tell(self, &"go")

## On both machines: each minds its own player, the host everything else.
func coop_told(_what: StringName, _value: Variant) -> void:
	going = run_time
	_hurt.clear()
	Sfx.play(&"switch", global_position, 3.0)
	if what == "ponies":
		_music = HeightsParts.play(self, "carousel", Vector3.ZERO, 2.0, 1.25, 60.0)
	else:
		Sfx.play(&"arc_start", centre, 4.0)

func _physics_process(delta: float) -> void:
	_clock += delta
	if going > 0.0:
		going -= delta
		_bite(delta)
		if going <= 0.0:
			_rest = rest_time
	else:
		_rest = maxf(_rest - delta, 0.0)
	if what == "ponies":
		_speed = move_toward(_speed, 2.6 if going > 0.0 else 0.16, delta * 1.4)
		if Coop.guest:
			_turn = fposmod(_deck.global_rotation.y, TAU)
		else:
			_turn = fposmod(_turn + _speed * delta, TAU)
			_deck.global_rotation = Vector3(0, _turn, 0)
		for p in _ponies:
			p.position.y = 1.45 + sin(_turn * 6.0 + float(p.get_meta(&"phase"))) * 0.24

func _process(_delta: float) -> void:
	if what == "rink":
		_light.light_energy = 1.5 + 3.5 * LightFixture._noise(_clock * 3.0) if going > 0.0 else 0.0
		if going > 0.0 and randf() < 0.35:
			var at := centre + Vector3(randf_range(-reach.x, reach.x), 0.1, randf_range(-reach.z, reach.z))
			Fx.burst(&"sparks", at, Vector3.UP, 0.8)

func _inside(at: Vector3) -> bool:
	var d := at - centre
	if absf(d.y) > reach.y:
		return false
	return Vector2(d.x, d.z).length() < reach.x + 0.5 if what == "ponies" else absf(d.x) < reach.x and absf(d.z) < reach.z

func _bite(_delta: float) -> void:
	if what == "ponies" and _speed < 1.6:
		return
	for body: Node3D in get_tree().get_nodes_in_group(&"combatant"):
		if not is_instance_valid(body) or not body.targetable() or not _inside(body.global_position) or _hurt.get(body, -9.0) > _clock - 1.0:
			continue
		if Coop.guest and not Coop.mine(body):
			continue
		_hurt[body] = _clock
		var out := ((body.global_position - centre) * Vector3(1, 0, 1)).normalized()
		if body is HeightsHaldie:
			(body as HeightsHaldie).machine(110.0, centre)
			Sfx.play(&"charge_crash", body.global_position, 4.0)
		elif body is Player:
			if what == "ponies":
				body.velocity += out * 9.0 + Vector3.UP * 3.0
			else:
				body.take_hit(Hit.make(7.0, &"arc", self, body.global_position, Vector3.UP, 2.0))
		else:
			body.take_hit(Hit.make(70.0, &"blast" if what == "ponies" else &"arc", self, body.aim_point(), out + Vector3.UP * 0.4, 12.0))
