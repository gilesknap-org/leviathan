class_name CoopJoinScreen extends Screen
# Games found on the home network, and a box for an address when none is found.

const LAST := "user://coop_address.txt"

var _list := column(2)
var _status := Look.label("Looking for games on this network...", 24, Look.DIM)
var _address := LineEdit.new()
var _joining := false
var _shown := ""

func _build() -> void:
	var menu := CoopScreen.make_menu(self, "Join a game", "Two players")
	menu.add_child(_status)
	menu.add_child(_list)
	menu.add_child(space(26))
	menu.add_child(CoopScreen._note("Not listed? Type the address shown on the other PC, such as 192.168.1.20"))
	_address.placeholder_text = "Address"
	_address.max_length = 64
	_address.custom_minimum_size = Vector2(520, 56)
	_address.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_address.text = FileAccess.get_file_as_string(LAST).left(64) if FileAccess.file_exists(LAST) else ""
	_address.text_submitted.connect(_join)
	menu.add_child(_address)
	menu.add_child(CoopScreen._wide(button("Join this address", func() -> void: _join(_address.text))))
	Coop.link.lan.found.connect(_show)
	Coop.link.connected.connect(_on_connected)
	Coop.link.failed.connect(_on_failed)
	Coop.link.lost.connect(_on_failed)
	Coop.link.lan.look()

func _exit_tree() -> void:
	if not _joining:
		Coop.link.lan.stop()

func _show(games: Array[Dictionary]) -> void:
	if _joining:
		return
	var key := str(games.map(func(g: Dictionary) -> Array: return [g.address, g.port, g.full, g.build]))
	if key == _shown:
		return
	_shown = key
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_status.text = "Found:" if games else "Looking for games on this network..."
	for g in games:
		var other: bool = g.build != CoopBuild.id()
		var b := button("%s%s" % [g.address, "   (another version: %s)" % g.build if other else ("   (already two players)" if g.full else "")],
			func() -> void: _join("%s:%d" % [g.address, g.port]), true, 30)
		_list.add_child(CoopScreen._wide(b))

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
	_status.text = "You are in. Waiting for the host to start..."
	for c in _list.get_children():
		c.queue_free()

func _on_failed(text: String) -> void:
	_joining = false
	_shown = ""
	_status.text = "Looking for games on this network..."
	if not _child:
		push(CoopNoteScreen.about(text))
	Coop.link.lan.look()

func back() -> void:
	Coop.leave()
	close()
