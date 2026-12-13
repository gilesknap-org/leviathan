extends SceneTree

# Standalone local playtest. Run each command from the repository in its own terminal.
# godot --headless --path game -s ../tests/clock_play.gd -- --server
# godot --path game -s ../tests/clock_play.gd -- --role=0
# godot --path game -s ../tests/clock_play.gd -- --role=1
# Add --probe to either client to have it play automatically.

class ClockSession extends "res://session.gd":
	func enter(_index: int) -> void:
		chapter = 4
		passage = preload("res://clock.gd").new()
		positions = passage.checkpoint()

	func _progress() -> Array:
		return passage.progress()

	func final_region() -> bool:
		return passage.victory

class ClockDisplay extends "res://display.gd":
	func _enter_region() -> void:
		visible_region = net.chapter
		atrium = preload("res://clock_view.gd").new()
		add_child(atrium)
		echoes = atrium
		echoes.build(net.passage,net.role)

class Play extends "res://main.gd":
	func _ready() -> void:
		net.free()
		net = ClockSession.new()
		net.name = "Session"
		add_child(net)
		net.story = true
		net.enter(4)
		net.problem.connect(_problem)
		net.joined.connect(_joined)
		port = 29428
		var flags := OS.get_cmdline_user_args()
		if "--server" in flags:
			net.serve("user://clock-prototype.cfg",port,false,"127.0.0.1")
			return
		var role := 1 if "--role=1" in flags else 0
		if "--probe" in flags:
			args["--probe"] = ""
		else:
			view = ClockDisplay.new()
			add_child(view)
			view.start(net,{"--second":""} if role else {})
			get_tree().auto_accept_quit = false
			get_window().close_requested.connect(shutdown)
			view.quit_requested.connect(shutdown)
			# Finish compiling the initial scene before starting the join timeout.
			await RenderingServer.frame_post_draw
		net.join_session("127.0.0.1",port,role,str(role).repeat(32))

func _initialize() -> void:
	root.add_child.call_deferred(Play.new())
