class_name CoopLan extends Node
# Finds games on the home network. The one who looks calls out by broadcast; a hosting game
# answers that machine directly. No outside service, and nothing about the player is sent.

signal found(games: Array[Dictionary])

const PORT := 29471
const CALL := "NELLIE?"
const REPLY := "NELLIE!"
const EVERY := 1.0
const FORGET := 4.0
## How the names of network cards begin that are not cards: containers, virtual machines, private tunnels.
const NOT_CARDS: Array[String] = ["docker", "podman", "br-", "veth", "cni", "flannel", "cilium", "cali", "kube", "lxc", "lxd", "virbr", "vmnet", "vbox",
	"virtualbox", "vmware", "hyper-v", "tailscale", "zerotier", "tun", "tap", "wg"]

## For tests: call on this machine only.
var here_only := false
## For tests: run.sh gives every run its own, so that those side by side on one machine do not find each other.
static var port := int(OS.get_environment("COOP_FIND_PORT")) if OS.has_environment("COOP_FIND_PORT") else PORT
## [{address, port, build, full, seen}]
var games: Array[Dictionary] = []
## Hosting: others cannot find this game by looking. Looking: nobody outside this machine is reached.
var failing := false

var _ear: PacketPeerUDP
var _voice: PacketPeerUDP
var _game_port := 0
var _wait := 0.0
var _unsent := 0

func _ready() -> void:
	set_process(false)

## The host listens for calls.
func answer(game_port: int) -> void:
	stop()
	_game_port = game_port
	_ear = PacketPeerUDP.new()
	# Taken by another copy on this machine: they can still be reached by address.
	if _ear.bind(port) != OK:
		_ear = null
	failing = _ear == null
	set_process(_ear != null)

## Keep calling until stop().
func look() -> void:
	stop()
	_voice = PacketPeerUDP.new()
	_voice.set_broadcast_enabled(true)
	if _voice.bind(0) != OK:
		_voice = null
		failing = true
		return
	_wait = 0.0
	set_process(true)

func stop() -> void:
	for p: PacketPeerUDP in [_ear, _voice]:
		if p:
			p.close()
	_ear = null
	_voice = null
	games.clear()
	failing = false
	_unsent = 0
	set_process(false)

func _process(delta: float) -> void:
	if _ear:
		for i in 8:
			if _ear.get_available_packet_count() == 0:
				break
			var bytes := _ear.get_packet()
			if bytes.size() < 64 and bytes.get_string_from_utf8() == CALL and is_home(_ear.get_packet_ip()):
				_ear.set_dest_address(_ear.get_packet_ip(), _ear.get_packet_port())
				# Not full while the partner is silent: it may be they who are looking, after a crash.
				var full := Coop.link.other != 0 and Coop.people.present()
				_ear.put_packet(("%s %d %s %d" % [REPLY, _game_port, CoopBuild.id(), int(full)]).to_utf8_buffer())
	if not _voice:
		return
	var news := false
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		var reached := false
		for to: String in ["127.0.0.1"] if here_only else _everyone():
			_voice.set_dest_address(to, port)
			if _voice.put_packet(CALL.to_utf8_buffer()) == OK and (here_only or to != "127.0.0.1"):
				reached = true
		_unsent = 0 if reached else _unsent + 1
		news = failing != (_unsent > 1)
		failing = _unsent > 1
	for i in 16:
		if _voice.get_available_packet_count() == 0:
			break
		var bytes := _voice.get_packet()
		news = _note(bytes.get_string_from_utf8() if bytes.size() < 128 else "", _voice.get_packet_ip()) or news
	var now := Time.get_ticks_msec() / 1000.0
	var before := games.size()
	games = games.filter(func(g: Dictionary) -> bool: return now - g.seen < FORGET)
	if news or games.size() != before:
		found.emit(games)

func _note(text: String, ip: String) -> bool:
	var bits := text.split(" ")
	if bits.size() != 4 or bits[0] != REPLY or not is_home(ip) or not bits[1].is_valid_int() or not bits[3] in ["0", "1"]:
		return false
	var game := {address = ip, port = clampi(int(bits[1]), 1, 65535), build = bits[2].left(12), full = bits[3] == "1", seen = Time.get_ticks_msec() / 1000.0}
	for i in games.size():
		if games[i].port == game.port and games[i].address == ip:
			var same: bool = games[i].full == game.full
			games[i] = game
			return not same
	# This machine answers on each of its own addresses; one is enough.
	if ip in IP.get_local_addresses() and games.any(func(g: Dictionary) -> bool: return g.port == game.port and g.address in IP.get_local_addresses()):
		return false
	if games.size() < 12:
		games.append(game)
	return true

static func _everyone() -> Array[String]:
	var out: Array[String] = ["255.255.255.255", "127.0.0.1"]
	for ip in mine():
		var wide := ip.get_slice(".", 0) + "." + ip.get_slice(".", 1) + "." + ip.get_slice(".", 2) + ".255"
		if wide not in out:
			out.append(wide)
	return out

## This machine's addresses on the home network, for reading out to the other player.
static func mine() -> Array[String]:
	return likely(IP.get_local_interfaces())

## The addresses of these network cards, the one a partner most likely needs first.
static func likely(cards: Array) -> Array[String]:
	var found: Array[Array] = []
	for card: Dictionary in cards:
		var made_up := NOT_CARDS.any(func(word: String) -> bool: return card.name.to_lower().begins_with(word) or card.friendly.to_lower().begins_with(word))
		for ip: String in card.addresses:
			if ip.count(".") == 3 and is_home(ip) and not ip.begins_with("127.") and not ip.begins_with("169.254."):
				var usual := 0 if ip.begins_with("192.168.") else 1 if ip.begins_with("10.") else 2
				found.append([(int(made_up) * 3 + usual) * 100 + found.size(), ip])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array[String] = []
	for one in found:
		if one[1] not in out:
			out.append(one[1])
	return out

## Private, link-local or this machine. IPv4 may come wrapped in IPv6.
static func is_home(ip: String) -> bool:
	ip = ip.to_lower().trim_prefix("::ffff:")
	if ip.count(".") == 3:
		var a := int(ip.get_slice(".", 0))
		var b := int(ip.get_slice(".", 1))
		return ip.is_valid_ip_address() and (a in [10, 127] or a == 192 and b == 168 or a == 172 and b >= 16 and b < 32 or a == 169 and b == 254)
	return ip in ["::1", "0:0:0:0:0:0:0:1"] or ip.begins_with("fe80:") or ip.begins_with("fc") or ip.begins_with("fd")

## {} when it cannot be an address.
static func parse(text: String, usual: int) -> Dictionary:
	text = text.strip_edges()
	var host := text
	var at := usual
	if text.count(":") == 1:
		host = text.get_slice(":", 0)
		var tail := text.get_slice(":", 1)
		if not tail.is_valid_int() or int(tail) < 1 or int(tail) > 65535:
			return {}
		at = int(tail)
	if host.is_empty() or host.length() > 80:
		return {}
	for c in host:
		if not (c in ".-:_" or c >= "0" and c <= "9" or c >= "a" and c <= "z" or c >= "A" and c <= "Z"):
			return {}
	# Four numbers that are not an address are a slip of the finger, not a name.
	if host.replace(".", "").is_valid_int() and not host.is_valid_ip_address():
		return {}
	return {host = host, port = at}
