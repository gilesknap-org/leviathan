class_name HeightsDuck extends Node3D
# One tin duck. Falls over when hit, thinks about it, gets up.

signal shot(duck: HeightsDuck)

var kind := "duck"
var worth := 10
var lane := 0
var at := 0.0
var down := 0.0
var _tip: Node3D
var _box := Hitbox.new()

func _ready() -> void:
	_tip = Node3D.new()
	add_child(_tip)
	_tip.add_child(HeightsParts.part(self, kind))
	var s := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	# Kinder than it looks, more so with a stick
	ball.radius = 0.4 if kind == "duck" else 0.36
	s.shape = ball
	s.position.y = 0.12
	_box.add_child(s)
	_box.owner_body = self
	add_child(_box)

func take_hit(hit: Hit) -> void:
	if down > 0.0 or Coop.relay(self, hit):
		return
	fall()
	Fx.burst(&"sparks", hit.position, -hit.direction, 0.6)
	Sfx.play(&"rivet_impact_metal", hit.position, 0.0, 1.5)
	shot.emit(self)
	if is_instance_valid(hit.source) and hit.source.has_method("report_hit"):
		hit.source.report_hit(hit, true)

func fall() -> void:
	down = 3.2
	_box.collision_layer = 0

func raise() -> void:
	down = 0.0
	_box.collision_layer = Layers.HITBOX

func _process(delta: float) -> void:
	if down > 0.0:
		down -= delta
		if down <= 0.0:
			raise()
	_tip.rotation.x = lerp_angle(_tip.rotation.x, -1.5 if down > 0.0 else 0.0, 1.0 - exp(-12.0 * delta))
