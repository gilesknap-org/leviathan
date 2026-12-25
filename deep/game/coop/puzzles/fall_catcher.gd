class_name FallCatcher extends Area3D
# Falling is a joke, not a sentence: a splash, a breath, and back on the last safe ledge this player stood on.
# Each machine catches its own player, so nothing here needs sharing.

signal caught(player: Player)

@export var size := Vector3(10, 1, 10)
@export var wait := 0.8
@export var sound := &"splash"
@export var hurts := 0.0
## Leave whoever hangs from the Line alone: they are held already, and may dip a foot.
@export var spares_hanging := false

## Where people are put back: the last of these (world positions) they stood within `ledge` metres of.
var spots: Array[Vector3] = []
@export var ledge := 2.6
var _last := {}
var _out := {}
## Where each was when caught.
var _where := {}

func _init() -> void:
	collision_layer = Layers.TRIGGER
	collision_mask = Layers.PLAYER

func _ready() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = -size.y * 0.5
	add_child(shape)

## Where this player would be put.
func home(player: Node3D) -> Vector3:
	if _last.has(player.get_instance_id()):
		return _last[player.get_instance_id()]
	var best := player.global_position
	var least := INF
	for spot in spots:
		var far := spot.distance_to(player.global_position)
		if far < least:
			least = far
			best = spot
	return best

func _physics_process(delta: float) -> void:
	for p in Pair.players():
		if p is Player and Pair.is_local(p):
			if p.is_on_floor():
				for spot in spots:
					if absf(spot.y - p.global_position.y) < 0.8 and Vector2(spot.x - p.global_position.x, spot.z - p.global_position.z).length() < ledge:
						_last[p.get_instance_id()] = spot
			var id := p.get_instance_id()
			if _out.has(id) and p.global_position.distance_to(_where[id]) > size.y + 4.0:
				# Somebody else has moved them meanwhile, such as a checkpoint: not ours to put back any more.
				_out.erase(id)
			elif _out.has(id):
				_out[id] -= delta
				p.velocity = Vector3(0, minf(p.velocity.y, 0.0), 0) * 0.5
				if _out[id] <= 0.0:
					_out.erase(id)
					_return(p)
			elif p.alive and overlaps_body(p) and not (spares_hanging and LineTool.of(p) and LineTool.of(p).hanging):
				_catch(p)

func _catch(p: Player) -> void:
	_out[p.get_instance_id()] = wait
	_where[p.get_instance_id()] = p.global_position
	var at := Vector3(p.global_position.x, global_position.y, p.global_position.z)
	Fx.burst(&"splash", at, Vector3.UP, 2.0)
	Sfx.play(sound, at)
	Settings.rumble(0.7, 0.4, 0.3)
	if is_instance_valid(CoopLine.current) and CoopLine.current.holds(Pair.slot_of(p)):
		CoopLine.current.ask(&"stow", Pair.slot_of(p))
	if hurts > 0.0:
		p.take_hit(Hit.make(minf(hurts, p.health - 1.0), &"acid", null, p.global_position, Vector3.UP))
	caught.emit(p)

func _return(p: Player) -> void:
	var to := home(p)
	# Two people on one ledge should not land in each other.
	p.place(Transform3D(Basis(Vector3.UP, p.view.yaw), to + Vector3(0.45 * (Pair.slot_of(p) * 2 - 1), 0.05, 0)))
	Sfx.play(&"mantle", to)
