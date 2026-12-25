extends Screen

const PAGES: Array[Array] = [
	["", "Made at a kitchen table, for two people who like the dark."],
	["VOICES", "Synthetic voices by ElevenLabs, from an original script"],
	["SURFACES", "Poly Haven and ambientCG, given to everyone under CC0"],
	["LETTERS", "Aileron by Sora Sagano, CC0"],
	["ENGINE", "Godot, by its contributors, under the MIT licence"],
	["", "Everything else was made for this game."],
	["", "Nine seconds is about right."],
]

var _done := false

func _build() -> void:
	footer = "{ui_cancel} Back"
	var black := ColorRect.new()
	black.color = Color("040506")
	black.set_anchors_preset(PRESET_FULL_RECT)
	add_child(black)
	var box := column(6)
	box.set_anchors_preset(PRESET_CENTER)
	box.grow_horizontal = GROW_DIRECTION_BOTH
	box.grow_vertical = GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(box)
	Music.set_theme(&"ending")
	Music.set_state(&"calm")
	_play(box)

func _play(box: VBoxContainer) -> void:
	var pages: Array = [["", Game.title()]] + PAGES
	for page: Array in pages:
		for c in box.get_children():
			c.queue_free()
		if page[0]:
			var small := Look.label(page[0], 17, Look.AMBER, &"SemiBold", 4)
			small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(small)
		var big: bool = page == pages[0]
		var l := Look.label(page[1], 84 if big else 36, Look.BONE, &"Light", 16 if big else 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		box.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(box, "modulate:a", 1.0, 0.9)
		tween.tween_interval(2.6)
		tween.tween_property(box, "modulate:a", 0.0, 0.9)
		await tween.finished
	back()

func back() -> void:
	# Refused while the credits are still fading in, so it can be asked again.
	if not _done and not Game.is_busy():
		_done = true
		Game.to_title()
