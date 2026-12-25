class_name CoopLobbyScreen extends Screen
# The host waits here for the other player, then starts or carries on a game.

var _status := Look.label("", 26, Look.AMBER, &"SemiBold")

func _build() -> void:
	var menu := CoopScreen.make_menu(self, "Your game", "Two players")
	menu.add_child(_status)
	if Coop.link.lan.failing and CoopLan.mine():
		menu.add_child(CoopScreen._note("Your game may not appear in the list. Give Moss the address below."))
	menu.add_child(CoopScreen._note("On the other PC, choose Two players, then Join a game. If this game is missing, check below for the host address.\n%s"
		% ("   or   ".join(CoopLan.mine()) if CoopLan.mine() else "No address found. Connect this PC to your home network and try again.")))
	menu.add_child(space(24))
	var save := SaveFile.read()
	if save.level:
		var where: String = Game.LEVELS[maxi(Game.level_index(StringName(save.level)), 0)].title
		menu.add_child(CoopScreen._wide(button("Continue: %s" % where, Game.continue_game, true, 30)))
	menu.add_child(CoopScreen._wide(button("New game", func() -> void: push(DifficultyScreen.new()), true, 30)))
	if save.reached.size() > 0:
		menu.add_child(CoopScreen._wide(button("Chapters", func() -> void: push(ChapterScreen.new()), true, 30)))
	menu.add_child(CoopScreen._note("Start when you like. Moss can join wherever you are."))
	menu.add_child(space(12))
	menu.add_child(CoopScreen._wide(button("Stop hosting", back, true, 26)))
	Coop.partner_joined.connect(_say)
	Coop.partner_left.connect(_say)
	_say()

func _say() -> void:
	_status.text = "Moss is here. Ready when you are." if Coop.link.other else "Waiting for the other player..."

func back() -> void:
	Coop.leave()
	close()
