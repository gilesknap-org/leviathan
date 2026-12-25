class_name Holster extends Node
# Keeps the weapons down while it is in the tree: a room, or a whole level, where nobody fights.
# Nothing is taken away; free it and they come back up.

var player: Player
var on := true:
	set(value):
		on = value
		if player and not on:
			_raise()

var _crosshair: Crosshair
var _dot: ColorRect

static func attach(to: Player) -> Holster:
	var h := Holster.new()
	h.name = "Holster"
	h.player = to
	to.add_child(h)
	return h

func _physics_process(_delta: float) -> void:
	if not on or not player:
		return
	var arsenal := player.arsenal
	# Being busy is what the arsenal already understands: no firing, no strike, no flare, no aim.
	arsenal._busy = maxf(arsenal._busy, 0.4)
	arsenal._reload_buffer = 0.0
	arsenal.grapple.cooldown = maxf(arsenal.grapple.cooldown, 0.3)
	arsenal.hands.lower()
	arsenal.hands.visible = arsenal.hands._lower < 0.99
	if not _crosshair:
		var level := Game.level as Level
		if level and level.hud:
			_crosshair = level.hud.crosshair
			_make_dot()
	if _crosshair:
		# Not hidden: it also draws the ring for things that are held down, and bearings.
		_crosshair.alpha = 0.0
		_dot.visible = player.controlled

func _raise() -> void:
	player.arsenal.hands.visible = true
	player.arsenal.hands._lower_to = 0.0
	if is_instance_valid(_crosshair):
		_crosshair.alpha = 1.0
	if is_instance_valid(_dot):
		_dot.queue_free()
		_crosshair = null

func _make_dot() -> void:
	_dot = ColorRect.new()
	_dot.color = Color(Look.BONE, 0.55)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.set_anchors_preset(Control.PRESET_CENTER)
	_dot.size = Vector2.ONE * 3.0
	_dot.position -= Vector2.ONE * 1.5
	_crosshair.add_child(_dot)

func _exit_tree() -> void:
	if player and is_instance_valid(player) and player.is_inside_tree() and on:
		_raise()
