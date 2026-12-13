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
		net.story = args.has("--story")
		var path := "user://story.cfg" if net.story else "user://calibration.cfg"
		net.serve(args.get("--save", path), port, args.has("--reset-roles"), args.get("--bind","*"))
		return
	if not args.has("--probe"):
		view = load("res://display.gd").new()
		add_child(view)
		view.start(net, args)
	if args.has("--role"):
		var choice := int(args["--role"])
		net.join_session(args.get("--host", "127.0.0.1"), port, choice, args.get("--profile", str(choice).repeat(32)))

func _problem(message: String) -> void:
	print("ERROR " if net.hosting or args.has("--probe") else "MENU ", message)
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
	if net.story:
		_probe_story()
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

var next_action := 0
var crossing := 0
var last_stage := -1

func _probe_story() -> void:
	var p := net.passage
	var side := -1 if net.role == 0 else 1
	var here := net.predicted
	var target := here
	var interact := false
	if p.stage != last_stage:
		print("REGION ",p.stage)
		last_stage = p.stage
	match p.stage:
		0:
			if p.counts[net.role] < 4:
				var k: int = p.KEYS[net.role][p.counts[net.role]]
				target = p.key_position(net.role,k) - Vector2(side*1.0,0)
				interact = here.distance_to(target)<0.25
		1:
			if crossing == 0:
				target = Vector2(side*1.5,-10)
			elif crossing == 1:
				target = Vector2(side*1.5,-26)
			elif crossing == 2:
				target = p.PLATES[net.role]
			else:
				target = p.PLATES[net.role+2]
			if here.distance_to(target)<0.35:
				crossing = mini(3,crossing+1)
		2:
			if here.y > -44:
				target = Vector2(side*1.5,-44.4)
			elif here.y > -58:
				target = Vector2(side*1.5,-58.4)
			else:
				target = p.NESTS[p.defeated]+Vector2(side,0)
				interact = p.attacker() == net.role and here.distance_to(target)<0.6
		3:
			if here.y > -76:
				target = Vector2(side*1.5,-76.4)
			else:
				target = Vector2(side*1.5,-85)
			if p.victory:
				print("FINISHED")
				get_tree().quit()
	var direction := (target-here).normalized() if here.distance_to(target)>0.15 else Vector2.ZERO
	net.control(direction, Vector2.ZERO)
	if interact and net.present == 3 and net.sequence >= next_action:
		net.activate.rpc_id(1)
		next_action = net.sequence + 24
	if net.sequence % 120 == 0:
		print("AT ",here," TARGET ",target," PROGRESS ",p.snapshot())
