class_name LogEntry extends Interactable
# Something to read or listen to. With `recording` set, title, text and voice come from
# "recordings" in core/script.json; otherwise from `title` and `text`.

@export var recording := &""
@export var title := ""
@export_multiline var text := ""
@export var flag_on_read := &""

func _ready() -> void:
	super()
	add_to_group(&"persistent")
	if recording:
		var entry := Story.line("recordings", recording)
		title = entry.get("title", title)
		text = entry.get("text", text)
	if verb == "Use":
		verb = "Play recording" if recording else "Read"
	if get_child_count() == 0:
		_build()

func _build() -> void:
	var real := PickupModels.find(["recorder" if recording else "note"])
	if real:
		add_child(real)
	elif recording:
		Build.part(self, Build.block(Vector3(0.2, 0.06, 0.13), 0.015), Build.paint("2c3134", 0.4, 0.5), Vector3(0, 0.03, 0))
		Build.part(self, Build.ball(Vector3.ONE * 0.022, 8), Build.paint("ff4a30", 0.0, 0.3, 4.0), Vector3(0.07, 0.065, 0.04))
	else:
		Build.part(self, Build.block(Vector3(0.21, 0.006, 0.29), 0.002), Build.paint("c9c0a6", 0.0, 0.9), Vector3(0, 0.004, 0), Vector3(0, 12, 0))

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return true if spent else null

func load_state(_value: Variant) -> void:
	spent = true

func _use(_player: Player) -> void:
	Sfx.play(&"recorder_click" if recording else &"paper", global_position)
	Game.log_opened.emit(recording if recording else StringName(save_key()), title, text)
	if recording:
		Story.recording(recording)
	if flag_on_read:
		Game.set_flag(flag_on_read)
