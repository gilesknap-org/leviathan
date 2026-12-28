class_name CoopLink extends Node
# The connection: hosting, joining, checking that both run the same build, and the shared clock.
# ENet over the home network. Nothing is accepted from a peer before its build has been checked,
# and only plain data ever is (object decoding stays off).

signal failed(text: String)
signal connected
signal lost(text: String)

const PORT := 29470
const PROTOCOL := 1
const SEAT := "user://coop_seat.txt"
const JOIN_TIME := 9.0
## The first time a level is drawn, a machine can stand still and silent for half a minute. This long while the other said it was loading.
const PATIENCE := Vector2i(45000, 60000)
## Seconds of silence, while it was playing, after which the other is taken to be gone.
const SILENCE := 18.0
## Seconds between two looks at how quick the line is.
const PROBE := 0.05
## A lost packet that is sent again within so many seconds is hardly noticed.
const QUICK := 0.3
## Questions that fit into one packet. Their answers are enough to forget most of a long wait.
const MANY := 30

enum { OFF, HOSTING, JOINING, JOINED }

var state := OFF
## Peer id of the other machine; 0 while there is none.
var other := 0
var port := PORT
## Off by default: only addresses of a home network may connect.
var allow_outside := false
var lan := CoopLan.new()
## Seconds for a message to come back.
var round_trip := 0.0

var _peer: ENetMultiplayerPeer
## The other machine, as the network knows it.
var _line: ENetPacketPeer
var _deadline := 0.0
var _verdict := ""
var _token := ""
var _seat := ""
## A computer's name being looked up.
var _sought := ""
var _asking := IP.RESOLVER_INVALID_ID
var _ahead := 0.0
var _stamp := 0.0
var _goal := 0.0
var _ping := 0.0
var _probe := 0.0
## When it was last asked many times at once, and what the network made of the line then.
var _asked := -1000
var _took := 0.0
var _silent := 0.0
var _they_load := true
var _spent := {}
var _second := 0
var _rounds: Array[float] = []

func _ready() -> void:
	process_physics_priority = -100
	add_child(lan)
	_token = _who_am_i()

## Made up once and kept, so that someone whose game crashed gets their own seat back at once.
## Says nothing about who they are.
func _who_am_i() -> String:
	var kept := FileAccess.get_file_as_string(SEAT) if FileAccess.file_exists(SEAT) else ""
	if kept.length() == 32 and kept.is_valid_hex_number():
		return kept
	var made := Crypto.new().generate_random_bytes(16).hex_encode()
	var file := FileAccess.open(SEAT, FileAccess.WRITE)
	if file:
		file.store_string(made)
	return made

func api() -> SceneMultiplayer:
	return multiplayer as SceneMultiplayer

# ---- opening and closing -----------------------------------------------

## Returns "" or what went wrong, in words for the player.
func host(on_port := PORT) -> String:
	close()
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_server(on_port, 3) != OK:
		_peer = null
		return "Could not host on port %d. Close any other copy of the game and try again." % on_port
	port = on_port
	_wire()
	state = HOSTING
	lan.answer(on_port)
	return ""

## `address` is "192.168.1.20", optionally with ":port". Answers with `connected` or `failed`.
func join(address: String) -> String:
	close()
	var spot := CoopLan.parse(address, PORT)
	if spot.is_empty():
		return "Invalid address. Enter the address shown on the host PC."
	port = spot.port
	_verdict = ""
	_deadline = JOIN_TIME
	if spot.host.is_valid_ip_address():
		return _knock_at(spot.host)
	_sought = spot.host
	_asking = IP.resolve_hostname_queue_item(_sought, IP.TYPE_IPV4)
	state = JOINING
	return ""

## A name can take the network many seconds to look up, so that is not waited for.
func _look_up() -> void:
	if IP.get_resolve_item_status(_asking) == IP.RESOLVER_STATUS_WAITING:
		return
	var ip := IP.get_resolve_item_address(_asking)
	_forget_name()
	var wrong := _knock_at(ip) if ip else "Could not find \"%s\". Try the address shown on the host PC." % _sought
	if wrong:
		_fail(wrong)

func _forget_name() -> void:
	if _asking != IP.RESOLVER_INVALID_ID:
		IP.erase_resolve_item(_asking)
	_asking = IP.RESOLVER_INVALID_ID

func _knock_at(ip: String) -> String:
	if not allow_outside and not CoopLan.is_home(ip):
		return "%s is outside your home network. Connect both PCs to the same network and try again." % ip
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_client(ip, port) != OK:
		_peer = null
		return "Could not connect to %s. Check the host address and try again." % ip
	_wire()
	state = JOINING
	return ""

func _wire() -> void:
	var a := api()
	a.server_relay = false
	a.allow_object_decoding = false
	a.auth_callback = _on_auth
	a.auth_timeout = 6.0
	a.multiplayer_peer = _peer
	if not a.peer_authenticating.is_connected(_on_knock):
		a.peer_authenticating.connect(_on_knock)
		a.peer_authentication_failed.connect(_on_auth_failed)
		a.peer_connected.connect(_on_peer)
		a.peer_disconnected.connect(_on_gone)
		a.connection_failed.connect(func() -> void: _fail("No reply. Check that the other PC is hosting and its firewall allows the game. Try again."))
		a.server_disconnected.connect(_on_gone.bind(1))

func close() -> void:
	lan.stop()
	if state == OFF:
		return
	_forget_name()
	_say_goodbye()
	state = OFF
	other = 0
	_line = null
	round_trip = 0.0
	_rounds.clear()
	var a := api()
	a.multiplayer_peer = OfflineMultiplayerPeer.new()
	a.auth_callback = Callable()
	if _peer:
		_peer.close()
		_peer = null
	Coop._end()

func _exit_tree() -> void:
	_say_goodbye()

## The network's own goodbye is one packet. Should it get lost, the other would wait for most of a minute. So several.
func _say_goodbye() -> void:
	if not other or not _peer:
		return
	for i in 6:
		_bye.rpc_id(other)
		_peer.host.flush()

@rpc("any_peer", "call_remote", "unreliable")
func _bye() -> void:
	if heard():
		_on_gone(other)

func _fail(text: String) -> void:
	# Not from inside the network's own callback. Closed before anybody hears of it: closing also ends the search
	# for games, and the join screen starts that again.
	_give_up.call_deferred(_verdict if _verdict else text)

func _give_up(text: String) -> void:
	if state == JOINING:
		close()
		failed.emit(text)

func _process(delta: float) -> void:
	if state == JOINING:
		if _asking != IP.RESOLVER_INVALID_ID:
			_look_up()
		_deadline -= delta
		if _deadline <= 0.0:
			_fail("No reply. Check that the other PC is hosting and its firewall allows the game. Try again.")
	if absf(_goal - _ahead) > 0.06:
		_ahead = _goal
	else:
		_ahead = move_toward(_ahead, _goal, delta * 0.02)
	if other:
		if Game.is_busy():
			# Both load at the same time. It must be said before the picture stands still.
			_they_load = true
			_ping = minf(_ping, 0.2)
		_probe -= delta
		# Not while either loads: the answers would come late, and tell only of that
		if _probe <= 0.0 and not _they_load and not Game.is_busy():
			_probe = PROBE
			if _is_slow():
				_teach()
			else:
				_ask_line()
		_ping -= delta
		if _ping <= 0.0 and state == JOINED:
			_ping = 0.25 if _rounds.size() < 8 else 1.0
			_tick.rpc_id(1, Time.get_ticks_usec(), Game.is_busy())
		# Counted by our own pictures: standing still here says nothing about them
		_silent += minf(delta, 0.25)
		if _silent > SILENCE and not _they_load:
			_count_out()

func _ask_line() -> void:
	if _line and _line.get_state() == ENetPacketPeer.STATE_CONNECTED:
		_line.ping()

## How long the network waits, by what it knows of the line, before it sends a lost packet again.
func resends_after() -> float:
	if not _line or _line.get_state() != ENetPacketPeer.STATE_CONNECTED:
		return 0.0
	return (_line.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) + 4.0 * _line.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE)) / 1000.0

## Longer than the line itself accounts for: `round_trip` is the best of the last answers, and standing still does not spoil it.
func _is_slow() -> bool:
	return resends_after() > QUICK + 2.0 * round_trip

## Whenever one of the two stands still, the network takes the line for a slow one. It learns an eighth from each answer, so that it
## takes some forty to forget: ask many times at once. But whatever is sent while it still believes that is missed only after that long
## wait, should it get lost, and until then nothing else that gets lost is missed either: the network only looks at the oldest packet
## that has no answer. So all go in one packet, and no more until something has come back.
func _teach() -> void:
	var now := Time.get_ticks_msec()
	var again := resends_after()
	if now - _asked > (1000 if is_equal_approx(again, _took) else 150):
		_asked = now
		_took = again
		for i in MANY:
			_ask_line()

## Wait until the network knows the line again after the loading of a level, but not for long. Whoever still draws its first pictures
## stands still again and again: the asking begins, and its time counts, only when that is over. That ends by itself and waits for
## nobody. Not until the black is gone as well: an opening begins under it.
func steady() -> void:
	var from := Time.get_ticks_msec()
	while other and Game.drawing and Time.get_ticks_msec() - from < CoopTale.LOAD_TIME * 1000.0:
		await get_tree().process_frame
	from = Time.get_ticks_msec()
	while other and Time.get_ticks_msec() - from < 3000 and _is_slow():
		_teach()
		await get_tree().process_frame

func _count_out() -> void:
	var gone := other
	_on_gone(gone)
	if state == HOSTING:
		api().disconnect_peer(gone)

func _spoke(loading: bool) -> void:
	_silent = 0.0
	_they_load = loading

# ---- checking who it is ------------------------------------------------

func _on_knock(id: int) -> void:
	if state == JOINING and id == 1:
		_say_auth(1, {protocol = PROTOCOL, build = CoopBuild.id(), token = _token})
	elif state == HOSTING and not allow_outside and not CoopLan.is_home(_peer.get_peer(id).get_remote_address()):
		api().disconnect_peer(id)

func _say_auth(id: int, what: Dictionary) -> void:
	api().send_auth(id, JSON.stringify(what).to_utf8_buffer())

func _on_auth(id: int, bytes: PackedByteArray) -> void:
	var json := JSON.new()
	var said := {}
	if bytes.size() < 1024 and json.parse(bytes.get_string_from_utf8()) == OK and json.data is Dictionary:
		said = json.data
	if state == JOINING and id == 1:
		if said.get("ok") is bool and said.ok:
			api().complete_auth(1)
		else:
			_verdict = str(said.get("why", "The host declined the connection. Check the host is ready and try again.")).left(300)
			_fail(_verdict)
		return
	if state != HOSTING:
		return
	# Refused unless found to be in order: an error on the way must not let anybody in.
	var why := "The games could not connect. Restart both games and try again."
	if said.get("protocol") is float and said.get("build") is String and said.get("token") is String:
		why = _judge(int(said.protocol), said.build, said.token)
	_say_auth(id, {ok = why.is_empty(), why = why})
	if why:
		await get_tree().create_timer(1.0).timeout
		if state == HOSTING and id in api().get_authenticating_peers():
			api().disconnect_peer(id)
		return
	var token: String = said.token
	if other and token == _seat:
		# The same person again: their old connection has not noticed yet that it is dead.
		var old := other
		_on_gone(old)
		api().disconnect_peer(old)
	_seat = token
	api().complete_auth(id)

func _judge(protocol: int, build: String, token: String) -> String:
	if protocol != PROTOCOL or build != CoopBuild.id():
		return "Versions differ. Your PC has %s and the host has %s. Install the same version on both PCs." \
			% [build.left(12), CoopBuild.id()]
	if token.length() != 32 or not token.is_valid_hex_number():
		return "The games could not connect. Restart both games and try again."
	if other and token != _seat:
		return "That game is full. Wait for a place or join another game."
	return ""

func _on_auth_failed(_id: int) -> void:
	_fail("The host stopped responding. Check the other PC is still hosting and try again.")

func _on_peer(id: int) -> void:
	if state == HOSTING:
		if other:
			api().disconnect_peer(id)
			return
		other = id
	elif state == JOINING and id == 1:
		state = JOINED
		other = 1
		Coop._begin(true)
	else:
		return
	_spoke(true)
	_line = _peer.get_peer(id)
	_line.set_timeout(0, PATIENCE.x, PATIENCE.y)
	# Never thin out our packets because the line looks uneven: they are few and small.
	_line.throttle_configure(5000, 32, 0)
	connected.emit()
	Coop.partner_joined.emit()

func _on_gone(id: int) -> void:
	if id != other or not other:
		return
	if state == JOINED:
		lost.emit.call_deferred("Lost connection to the host. Join the game again from Two players.")
	other = 0
	_line = null
	_seat = ""
	Coop.partner_left.emit()

## Whether the message being handled came from the partner.
func heard() -> bool:
	return other != 0 and multiplayer.get_remote_sender_id() == other

## A ceiling on how often the guest may do something, so that nothing it sends can swamp the host.
func allow(what: StringName, each_second: int) -> bool:
	var second := Time.get_ticks_msec() / 1000
	if second != _second:
		_second = second
		_spent.clear()
	_spent[what] = _spent.get(what, 0) + 1
	return _spent[what] <= each_second

## Numbers, text, vectors, and lists of them: all that may ever cross the network.
static func plain(value: Variant, depth := 0) -> bool:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_VECTOR2I, TYPE_VECTOR3I:
			return true
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_STRING, TYPE_STRING_NAME:
			return value.length() <= 4000
		TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4, TYPE_QUATERNION, TYPE_BASIS, TYPE_TRANSFORM3D:
			return value.is_finite()
		TYPE_COLOR:
			return is_finite(value.r + value.g + value.b + value.a)
		TYPE_ARRAY:
			return depth < 5 and value.size() <= 512 and value.all(func(v: Variant) -> bool: return plain(v, depth + 1))
		TYPE_DICTIONARY:
			return depth < 5 and value.size() <= 512 and plain(value.keys(), depth + 1) and plain(value.values(), depth + 1)
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return value.size() <= 4096
	return false

# ---- the shared clock --------------------------------------------------

@rpc("any_peer", "call_remote", "unreliable")
func _tick(sent: int, loading: bool) -> void:
	if heard() and state == HOSTING:
		_spoke(loading)
		_tock.rpc_id(other, sent, clock(), Game.is_busy())

@rpc("authority", "call_remote", "unreliable")
func _tock(sent: int, theirs: float, loading: bool) -> void:
	_spoke(loading)
	var trip := (Time.get_ticks_usec() - sent) / 1000000.0
	if trip < 0.0 or trip > 5.0 or not is_finite(theirs):
		return
	# The quickest of the last few trips is the one that tells the time best.
	var best: bool = _rounds.is_empty() or trip <= _rounds.min()
	_rounds.append(trip)
	if _rounds.size() > 12:
		_rounds.pop_front()
	round_trip = _rounds.min()
	# A slow one can be wrong by half of what it took, as when a level was loading here.
	if best or absf(theirs + trip * 0.5 - clock()) > maxf(0.25, trip * 0.5):
		_goal = theirs + trip * 0.5 - Time.get_ticks_usec() / 1000000.0
	_told_trip.rpc_id(1, round_trip)

@rpc("any_peer", "call_remote", "unreliable")
func _told_trip(trip: float) -> void:
	if heard() and is_finite(trip):
		round_trip = clampf(trip, 0.0, 5.0)

func clock() -> float:
	return Time.get_ticks_usec() / 1000000.0 + (_ahead if state == JOINED else 0.0)

## When the tick being worked out now happened. After a hitch several ticks are run in one go;
## stamped with the time of day, the steps in between would look like one leap to the other side.
func stamp() -> float:
	return _stamp

func _physics_process(delta: float) -> void:
	_stamp += delta
	var behind := clock() - _stamp
	_stamp = clock() if absf(behind) > 0.25 else _stamp + behind * minf(delta * 2.0, 1.0)
