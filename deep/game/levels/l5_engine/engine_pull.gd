class_name EnginePull extends Node3D
# The bore, by hand. Hold on: it comes in three catches, and slips back if you let go.
# Speaks the same small language as Interactable, but keeps its own progress. For two there is PairPull.

signal started
signal free

const CATCHES: Array[float] = [0.30, 0.62, 0.92]
const SLIDE := 2.4

var enabled := false
var done := 0.0
## Seconds the ring on the crosshair is told to expect; follows `done`.
var hold_time := 12.0
var _held := false
var _was := 0.0
var _began := false
var _stuck := 0.0
var _rig: EngineBore
var _groan: Node

func _ready() -> void:
	add_to_group(&"interactable")

func setup(rig: EngineBore) -> void:
	_rig = rig

func use_point() -> Vector3:
	return global_position

func can_use(_player: Player) -> bool:
	return enabled

func prompt(_player: Player) -> String:
	return "Hold {interact} to pull the bore"

func use(_player: Player) -> void:
	pass

## The last place where it bit: no further back than this.
func floor_of() -> float:
	var out := 0.0
	for c in CATCHES:
		if done >= c + 0.015:
			out = c + 0.02
	return out

func show_at(share: float) -> void:
	_rig.slide(share * SLIDE)

func _physics_process(delta: float) -> void:
	if not enabled:
		return
	var player := (Game.level as Level).player
	var progress := player.interact.progress
	_held = player.interact.target == self and progress > 0.0
	if _held:
		if not _began:
			_began = true
			started.emit()
		_pull(delta, player)
	else:
		_stuck = 0.0
		done = move_toward(done, floor_of(), delta * 0.22)
	# Never let the ring close by itself: that would count as used, and ask for a second press
	hold_time = maxf(maxf(progress, 0.05) / maxf(done, 0.02), progress + 0.2)
	show_at(done)
	if done >= 1.0:
		enabled = false
		free.emit()

func _pull(delta: float, player: Player) -> void:
	var rate := 0.13
	var strain := 0.35
	for c in CATCHES:
		if absf(done - c) < 0.012:
			# It has bitten. Nothing moves for a while, and then it does.
			_stuck += delta
			rate = 0.0 if _stuck < 1.7 else 0.9
			strain = 0.5 + _stuck * 0.35
			break
	if rate > 0.5:
		Sfx.play(&"spanner_hit_metal", global_position, 2.0, 0.55)
		Fx.burst(&"sparks", global_position, Vector3.UP, 1.4)
		Fx.shake(0.45)
		_stuck = 0.0
		done += 0.03
	done = minf(done + rate * delta, 1.0)
	Settings.rumble(strain * 0.6, strain, 0.08)
	player.view.add_trauma(strain * delta * 0.9)
	if not is_instance_valid(_groan):
		_groan = Sfx.play(&"metal_groan", global_position, -2.0 + strain * 6.0, 0.7 + done * 0.25)
