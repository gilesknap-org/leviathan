class_name Boss extends Charger
# Base for bosses: a name and bar, phases by health, plates that come off, and calls for help
# which the EncounterZone it stands in answers with arrivals at its entrances.

signal phase_changed(phase: int)
signal wants_help(id: StringName, count: int)

var title := ""
## Health shares at which the next phase begins.
var phase_marks: Array[float] = [0.66, 0.33]
var phase := 1
var plates: Array[StringName] = []
## Seconds left of being open: weak parts take full damage.
var open := 0.0

var _change := 0.0

func _ready_more() -> void:
	add_to_group(&"boss")

func alert(at: Vector3, tell := true) -> void:
	super(at, tell)
	if alive and Game.boss != self:
		Game.boss = self

func _physics_process(delta: float) -> void:
	open = maxf(open - delta, 0.0)
	_change = maxf(_change - delta, 0.0)
	super(delta)

## A boss is a fight until it is over, wherever it hides.
func _mind_the_fight(_delta: float) -> void:
	pass

func _next_mark() -> float:
	return phase_marks[phase - 1] if phase <= phase_marks.size() else 0.0

func take_hit(hit: Hit) -> void:
	if Coop.relay(self, hit):
		return
	if _change > 0.0:
		ping(hit)
		return
	super(hit)
	if alive and _next_mark() > 0.0 and health <= max_health * _next_mark() + 0.01:
		health = max_health * _next_mark()
		_begin_phase()

func _spare() -> float:
	return maxf(health - max_health * _next_mark(), 0.0) if _next_mark() > 0.0 else INF

func _begin_phase() -> void:
	phase += 1
	_change = 2.0
	_charging = false
	dazed = 0.0
	open = 0.0
	_attack = null
	AttackTokens.release(self)
	_cooldowns.clear()
	_rest = 2.0
	stagger_time = 2.0
	_to(State.STAGGER)
	model.play(&"roar" if model.has_clip(&"roar") else &"stagger")
	speak(&"roar")
	Fx.shake(0.6, global_position, 40.0)
	Fx.rumble_at(global_position, 0.6, 1.0, 0.6, 40.0)
	phase_changed.emit(phase)
	_phase_started()

func _phase_started() -> void:
	pass

func help(id_: StringName, count: int) -> void:
	if count > 0:
		wants_help.emit(id_, count)

func _dying(hit: Hit) -> void:
	super(hit)
	Fx.hit_stop(0.18, 0.08)
	Fx.shake(1.0, global_position, 40.0)
	# The body stays; the fight and its music are over.
	if Game.boss == self:
		Game.boss = null

func _exit_tree() -> void:
	super()
	if Game.boss == self:
		Game.boss = null

func _overkill(_hit: Hit) -> bool:
	return false

# ---- plates ------------------------------------------------------------

## The plate still on that is nearest to whoever is being fought.
func _hanging() -> StringName:
	var near := &""
	var least := INF
	var from := (senses.target as Node3D).global_position if is_instance_valid(senses.target) else global_position + forward() * 4.0
	for p in plates:
		var gap := model.part_position(p).distance_to(from)
		if not lost.has(p) and gap < least:
			near = p
			least = gap
	return near

func can_hook() -> bool:
	return alive and _hanging() != &""

func hook_point() -> Vector3:
	var p := _hanging()
	return model.part_position(p) if p else aim_point()

## The grapple tears off a plate instead of moving something this heavy.
func hooked(hit: Hit) -> void:
	var p := _hanging()
	if not p or Coop.relay(self, hit, &"hooked"):
		return
	lost[p] = true
	model.detach(p, hit.direction * 2.0)
	Fx.burst(&"sparks_big", hit.position, hit.direction, 1.2)
	Sfx.play(&"plate_tear", hit.position, 4.0)
	Fx.shake(0.35, global_position, 20.0)
	hit.damage = 45.0
	hit.stagger = 60.0
	take_hit(hit)
	_plate_torn(p)

func _plate_torn(_p: StringName) -> void:
	pass

func goes_limp(_hit: Hit) -> bool:
	return false
