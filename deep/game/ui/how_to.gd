class_name HowTo
# How everything is done, in the words of the prompts that teach it. The one source for those prompts, for Journal, Hints and for
# Pause, Two-player tools: `test hints` fails on a prompt written anywhere else. Never what to do with it: that is for Tully.

const TEXT := {
	slide = "{crouch} Crouch. Press while sprinting to slide.",
	use = "{interact} Use what you are looking at",
	lamp = "{lamp} Turn the lamp on or off",
	sense = "{sense} Show the objective and where to go",
	map = "{map} Map",
	phrases = "{sense} Show your phrases inside any puzzle room with a yellow lamp",
	swing = "{fire} Swing the spanner",
	aim = "{fire} Shoot   {aim} Aim for the glowing parts",
	reload = "{reload} Reload",
	strike = "{melee} Strike with the spanner, whatever you are holding",
	wheel = "Tap {weapon_wheel} to switch weapons. Hold to choose.",
	flare = "Press {flare} to throw a flare. Stay close while it burns and the little ones won’t attack. Each flare burns for about 20 seconds. You can carry six.",
	flare_first = "Press {flare} to throw a flare. Stay close while it burns and the little ones won’t attack.",
	grapple = "{grapple} Fire the grapple",
	heal = "{heal} Use an injector to heal",
	point = "Tap {sense} to point. Hold for gestures.",
	door = "Take a handle each. Both hold {interact}.",
	help = "Hold {interact} to help your partner up.",
	clip = "Look at your partner and tap {grapple} to clip on.",
	ring = "Aim at a ring and tap {grapple} to clip on.",
	brace = "On solid ground, press {crouch} to brace. Press again to stand.",
	brace_held = "On solid ground, hold {crouch} to brace. Keep holding while you work the winch.",
	reel = "Pull the left stick back to haul in the Line. Push forwards to let it out.",
	reel_keys = "Hold {move_back} to haul in the Line or {move_forward} to let it out.",
	hang = "Lean to swing. Hold {grapple} to climb or {crouch} to slide down.",
	leap = "Press {jump} while hanging to leap off.",
	unclip = "Look away from rings and your partner. Tap {grapple} to unclip.",
	hanging = "Tap {grapple} twice if either of you is hanging.",
	fork = "Aim at a frill and press {melee} to strike your fork.",
	trade = "Face each other. Both hold {interact} to swap forks.",
}

const PARTS := {
	moving = ["Moving", ["sprint", "slide", "use", "lamp"]],
	way = ["Finding your way", ["sense", "map", "journal", "again", "phrases"]],
	fighting = ["Fighting", ["swing", "strike", "aim", "reload", "wheel", "flare", "grapple", "heal"]],
	together = ["Together", ["point", "door", "help"]],
	line = ["The Line", ["clip", "ring", "brace", "reel", "hang", "leap", "unclip", "hanging"]],
	forks = ["The forks", ["fork", "trade"]],
}

## Some are put differently for the buttons in use.
static func text(id: String) -> String:
	match id:
		"sprint":
			return _sprint()
		"journal":
			return "{%s} Journal" % journal_button()
		"again":
			return again()
		"brace":
			# As PlayerMotor reads the button
			var latched := Settings.on(&"toggle_crouch") or Controls.pad_active and Controls.pad_layout == Controls.HALO
			return TEXT.brace if latched else TEXT.brace_held
		"reel":
			return TEXT.reel if Controls.pad_active else TEXT.reel_keys
	return TEXT[id]

static func _sprint() -> String:
	if Controls.pad_active and Controls.same_button(&"sprint", &"dash"):
		return "{jump} Jump   {sprint} Sprint while moving forwards. Press again to dash."
	var latched := Controls.pad_active or Settings.on(&"toggle_sprint")
	return "{jump} Jump   {sprint} %s   {dash} Dash" % ("Sprint" if latched else "Hold to sprint")

## The pad has no button for the journal; there it is reached through the pause menu.
static func journal_button() -> StringName:
	return &"journal" if Controls.current_code(&"journal") != null else &"pause"

static func kept() -> String:
	return "{%s} Journal > Hints" % journal_button()

static func again() -> String:
	return "Hold {replay} to hear Tully’s last clue again" if Controls.same_button(&"replay", &"map") else "{replay} Hear Tully’s last clue again"

## The parts that this player has any use for so far.
static func parts() -> Array[String]:
	var out: Array[String] = []
	for id: String in PARTS:
		if _has(id) and lines(id):
			out.append(id)
	return out

static func _has(part: String) -> bool:
	match part:
		"together":
			return Coop.active
		"line":
			return is_instance_valid(CoopLine.current)
		"forks":
			return is_instance_valid(Game.level) and Game.level.has_node(^"ForkBox")
	return true

static func lines(part: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in PARTS[part][1]:
		if _may(id):
			out.append(text(id))
	return out

## Nobody is told of a weapon before they have it.
static func _may(id: String) -> bool:
	match id:
		"swing", "strike":
			return Game.loadout.has_weapon(&"spanner")
		"aim", "reload":
			return Game.loadout.has_weapon(&"rivet_gun")
		"wheel":
			return Game.loadout.weapons.size() > 1
		"grapple":
			return Game.loadout.has_weapon(&"grapple")
		"map":
			return Notebook.has_map()
		"again":
			return Clues.last() != ""
		"phrases":
			return not Phrases.known().is_empty()
	return true
