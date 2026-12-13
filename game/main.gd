extends Node

const Session = preload("res://session.gd")
var net := Session.new()
var args := {}
var view: Node
var port: int

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() == 2 else ""
	port = int(args.get("--port", Session.PORT))
	net.name = "Session"
	add_child(net)
	net.problem.connect(_problem)
	net.joined.connect(_joined)
	if args.has("--server"):
		net.serve(args.get("--save", "user://calibration.cfg"), port, args.has("--reset-roles"), args.get("--bind","*"))
		return
	if not args.has("--probe"):
		view = load("res://display.gd").new()
		add_child(view)
		view.start(net, args)
	if args.has("--role"):
		var choice := int(args["--role"])
		net.join_session(args.get("--host", "127.0.0.1"), port, choice, args.get("--profile", str(choice).repeat(32)))

func _problem(message: String) -> void:
	print("ERROR ", message)
	if net.hosting or args.has("--probe"):
		get_tree().quit(2)
	elif view:
		view.menu(message)

func _joined() -> void:
	print("ACCEPT ", net.role, " progress=", net.tuned)
	if view:
		view.play()

func _physics_process(_delta: float) -> void:
	if not args.has("--probe") or net.role < 0:
		return
	# Drive the same input and interaction requests as a player. No state overrides.
	var pad: Vector2 = net.PADS[net.role]
	var offset := pad - net.predicted
	var move := Vector2.ZERO
	if offset.length() > 1.5:
		move = offset.normalized()
	net.control(move, Vector2.ZERO)
	if Engine.get_physics_frames() % 15 == 0:
		print("STATE ", net.present, " ", net.tuned, " ", net.positions[net.role])
		net.activate.rpc_id(1)
