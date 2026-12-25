class_name DeathScreen extends Screen
# Says what happened and what to try, then gets out of the way.

var hit: Hit

# Killer or damage kind: [what happened, what to do about it].
const LESSONS := {
	skitter = ["A skitter opened you up.", "It crouches before it leaps. Step aside or shoot the sac as it crouches."],
	host = ["A host caught you.", "The arm goes back before the swing. Dash through it, then put rivets in the glowing sac."],
	spitter = ["A spitter found its range.", "It swells before it spits. Move sideways and shoot the throat."],
	stalker = ["Something heard you.", "It has no eyes. Crouch, stand still, or throw a flare and let it hunt the noise."],
	warden = ["A warden ran you down.", "Bait the charge into a wall. The back plates are open while it is stunned."],
	foreman = ["The Foreman put you to work.", "Listen for the saw. Pull the plates off with the grapple. Shoot the gap."],
	brood = ["The brood took you in.", "Burst the sacs first. She has to stop to grow more."],
	acid = ["The acid did it.", "It lingers. Do not fight standing in it."],
	fall = ["It was the drop.", "Your lamp reaches further than your legs do."],
	blast = ["Too close to the blast.", "Barrels burn for a breath before they go."],
	hazard = ["The machinery did not notice you.", "It does not notice them either. Lead them into it."],
}

func _build() -> void:
	can_back = false
	footer = ""
	var black := ColorRect.new()
	black.set_anchors_preset(PRESET_FULL_RECT)
	black.color = Color(0.015, 0.002, 0.002, 0.84)
	add_child(black)
	var box := column(6)
	box.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	box.offset_left = 180
	box.offset_right = 1200
	box.offset_top = 330
	add_child(box)
	var lesson := _lesson()
	var line := Look.rule(Look.RED, 3)
	line.custom_minimum_size.x = 70
	line.size_flags_horizontal = SIZE_SHRINK_BEGIN
	box.add_child(line)
	box.add_child(space(14))
	box.add_child(Look.label(lesson[0], 56, Look.BONE, &"Light"))
	var advice := Look.label(lesson[1], 32, Look.BONE)
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(advice)
	box.add_child(space(54))
	var again := button("Retry from checkpoint", _again, true, 32)
	again.size_flags_horizontal = SIZE_SHRINK_BEGIN
	again.custom_minimum_size.x = 420
	box.add_child(again)
	var leave := button("Return to title screen", func() -> void:
		close()
		Game.to_title())
	leave.size_flags_horizontal = SIZE_SHRINK_BEGIN
	leave.custom_minimum_size.x = 420
	box.add_child(leave)

func _lesson() -> Array:
	var what := "acid"
	if hit:
		what = String(hit.kind)
		if is_instance_valid(hit.source) and hit.source is Enemy:
			what = String((hit.source as Enemy).id)
		elif what == "melee":
			what = "hazard"
	return LESSONS.get(what, ["Not this time.", "Move, listen, and keep one injector back."])

func _again() -> void:
	close()
	Game.retry()
