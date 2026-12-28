class_name Handle extends Interactable
# Something held on to for as long as the button is down. Tells the CoopPiece it belongs to; see CoopPiece.held_by().
# Once gripped you can look about freely. Letting go, dying or being pulled out of reach drops it. One press holds one handle.

## The stick goes to the piece and the feet stay put, as on a crane's lever.
@export var drives := false

## The player of this machine who has it.
var holder: Player
## Shown to whoever has it, in place of the prompt.
var waiting := ""
var _piece: CoopPiece
var _sent := Vector2.INF

func _init() -> void:
	hold_time = 1e6

func _ready() -> void:
	super()
	var up := get_parent()
	while up and not up is CoopPiece:
		up = up.get_parent()
	_piece = up

func prompt(player: Player) -> String:
	return waiting if waiting and holder == player else super(player)

func _physics_process(_delta: float) -> void:
	if holder == null:
		for p in Pair.players():
			if p is Player and Pair.is_local(p) and p.interact.target == self and p.interact.progress > 0.0:
				grab(p)
				return
		return
	if not is_instance_valid(holder) or not holder.alive or not holder.motor.held(&"interact") or not enabled \
			or holder.view.aim_origin().distance_to(use_point()) > PlayerInteract.REACH + extra_reach + 0.5:
		drop()
	elif drives:
		var stick := holder.motor.input_vector().snappedf(0.1)
		if stick != _sent:
			_send(true, stick)

func grab(player: Player) -> void:
	# While its flag is missing it only says so
	if holder or not can_use(player) or not ready_to_use():
		return
	holder = player
	player.interact.spend()
	_send(true, Vector2.ZERO)
	Sfx.play(&"ui_move")
	var tool := LineTool.of(player)
	if drives and tool:
		tool.pin(self, true)

func drop() -> void:
	if is_instance_valid(holder):
		_send(false, Vector2.ZERO)
		var tool := LineTool.of(holder)
		if tool:
			tool.pin(self, false)
	holder = null
	_sent = Vector2.INF

func _send(on: bool, stick: Vector2) -> void:
	_sent = stick
	_piece.ask(&"grip", Pair.slot_of(holder), [String(name), on, stick])
