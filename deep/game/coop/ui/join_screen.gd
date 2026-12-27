class_name CoopJoinScreen extends Screen
# Games found on the home network, and a box for an address when none is found.

const LOOKING := "Looking for games on this network..."
const CANNOT := "Could not search for games. Enter the address shown on the host PC."
const LAST := "user://coop_address.txt"

var _list := column(2)
var _status := Look.label(LOOKING, 24, Look.DIM)
var _address := LineEdit.new()
var _joining := false
var _shown := ""

func _build() -> void:
	var menu := CoopScreen.make_menu(self, "Join a game", "Two players")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu.add_child(_status)
	menu.add_child(_list)
	menu.add_child(space(26))
	menu.add_child(CoopScreen._note("If the game is missing, enter the address shown on the host PC."))
	_address.placeholder_text = "Address"
	_address.max_length = 64
	_address.custom_minimum_size = Vector2(520, 56)
	_address.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_address.text = FileAccess.get_file_as_string(LAST).left(64) if FileAccess.file_exists(LAST) else ""
	_address.text_submitted.connect(_join)
	menu.add_child(_address)
	menu.add_child(CoopScreen._wide(button("Join by address", func() -> void: _join(_address.text))))
	Coop.link.lan.found.connect(_show)
	Coop.link.connected.connect(_on_connected)
	Coop.tale.offered.connect(_say_in)
	Coop.link.failed.connect(_on_failed)
	Coop.link.lost.connect(_on_failed)
	if Coop.active:
		_joining = true
		_on_connected()
		return
	Coop.link.lan.look()
	_show(Coop.link.lan.games)

func _exit_tree() -> void:
	if not _joining:
		Coop.link.lan.stop()

func _show(games: Array[Dictionary]) -> void:
	if _joining:
		return
	var key := str(Coop.link.lan.failing) + str(games.map(func(g: Dictionary) -> Array: return [g.address, g.port, g.full, g.build]))
	if key == _shown:
		return
	_shown = key
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_status.text = "Games on this network" if games else _looking()
	for g in games:
		var other: bool = g.build != CoopBuild.id()
		var b := button("%s%s" % [g.address, "   (different version: %s)" % g.build if other else ("   (full)" if g.full else "")],
			func() -> void: _join("%s:%d" % [g.address, g.port]), true, 30)
		_list.add_child(CoopScreen._wide(b))

func _looking() -> String:
	return CANNOT if Coop.link.lan.failing else LOOKING

func _join(address: String) -> void:
	if _joining:
		return
	_joining = true
	var wrong := Coop.join(address)
	if wrong:
		_on_failed(wrong)
		return
	_status.text = "Joining..."
	var file := FileAccess.open(LAST, FileAccess.WRITE)
	if file:
		file.store_string(address)

func _on_connected() -> void:
	_say_in()
	for c in _list.get_children():
		c.queue_free()

func _say_in() -> void:
	_status.text = "Waiting for the host to continue from %s or start a new game." % Coop.tale.offer if Coop.tale.offer \
		else "You are in. Waiting for the host to start..."

func _on_failed(text: String) -> void:
	_joining = false
	_shown = ""
	_status.text = _looking()
	if not _child:
		push(CoopNoteScreen.about(text))
	Coop.link.lan.look()

func back() -> void:
	Coop.leave()
	close()
