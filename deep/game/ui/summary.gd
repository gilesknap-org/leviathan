class_name Summary extends Screen
# End of a level: how it went, then on.

var level: Level
var _leave: Button

func _build() -> void:
	can_back = false
	footer = "{ui_accept} Go on"
	backdrop(0.8, 4.0)
	var box := column(4)
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_left = 180
	box.offset_right = -180
	box.offset_top = 170
	add_child(box)
	box.add_child(heading(level.title, "Behind you"))
	box.add_child(space(50))
	var start: Dictionary = Game.level_starts.get(String(level.level_id), {})
	var was: Dictionary = start.get("stats", {})
	var since := func(key: String) -> float: return float(Game.stats[key]) - float(was.get(key, 0))
	var s := level.secrets()
	var rows: Array = [
		["Time", clock(Game.seconds - float(start.get("seconds", 0.0)))],
		["Enemies killed", "%d" % since.call("kills")],
		["Shots that landed", "%d %%" % roundi(100.0 * since.call("hits") / maxf(since.call("shots"), 1.0))],
		["Deaths", "%d" % since.call("deaths")],
		["Hidden places", "%d of %d" % [s.x, s.y]],
		["Red amber in hand", "%d" % Game.loadout.amber],
	]
	var delay := 0.35
	for r: Array in rows:
		var line := HBoxContainer.new()
		line.custom_minimum_size.x = 760
		line.size_flags_horizontal = SIZE_SHRINK_BEGIN
		var name_ := Look.label(r[0], 26, Look.DIM)
		name_.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(name_)
		var whole: bool = r[0] == "Hidden places" and s.y > 0 and s.x == s.y
		line.add_child(Look.label(r[1], 30, Look.AMBER if whole else Look.BONE, &"SemiBold"))
		line.modulate.a = 0.0
		box.add_child(line)
		var under := Look.rule(Color(1, 1, 1, 0.07))
		under.custom_minimum_size.x = 760
		under.size_flags_horizontal = SIZE_SHRINK_BEGIN
		box.add_child(under)
		var tween := line.create_tween()
		tween.tween_interval(delay)
		tween.tween_callback(Sfx.play.bind(&"ui_tick", null, -6.0))
		tween.tween_property(line, "modulate:a", 1.0, 0.25)
		delay += 0.22
	box.add_child(space(50))
	var on := button("Go on", _go_on, true, 32)
	on.size_flags_horizontal = SIZE_SHRINK_BEGIN
	on.custom_minimum_size.x = 420
	box.add_child(on)
	_leave = button("Return to title screen", func() -> void:
		close()
		Game.to_title())
	_leave.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_leave.custom_minimum_size.x = 420
	_leave.hide()
	box.add_child(_leave)

func _go_on() -> void:
	if Game.next_id() and not Game.has_level(Game.next_id()):
		complain("The next chapter is unavailable. Choose another from Chapters.")
		_leave.show()
		_leave.grab_focus()
		return
	if Coop.may_move_on():
		close()
		Game.next_level()

