extends RefCounted
# A bad network in a box: carries UDP packets between two ports on this machine, late, unevenly
# and not always.

## The cable is out: nothing arrives, and nobody is told so.
var pulled := false
## What the host (1) or the guest (0) sends for certain is lost, and only that, as if it hung behind a packet that got lost.
var mute := -1
var carried := 0
var dropped := 0

var _front := UDPServer.new()
var _to := 0
var _delay := 0.0
var _jitter := 0.0
var _loss := 0.0
var _links: Array[Array] = []
var _going: Array[Array] = []
var _dice := RandomNumberGenerator.new()

func _init(listen: int, to: int, delay: float, jitter: float, loss: float, dice := 7) -> void:
	_to = to
	_delay = delay
	_jitter = jitter
	_loss = loss
	_dice.seed = dice
	_front.listen(listen, "127.0.0.1")

func pump() -> void:
	var now := Time.get_ticks_usec() / 1000000.0
	_front.poll()
	while _front.is_connection_available():
		var near := _front.take_connection()
		var far := PacketPeerUDP.new()
		far.connect_to_host("127.0.0.1", _to)
		_links.append([near, far])
	for link in _links:
		for way in 2:
			var from: PacketPeerUDP = link[way]
			while from.get_available_packet_count() > 0:
				var packet := from.get_packet()
				if pulled or way == mute and _has_words(packet) or _dice.randf() < _loss:
					dropped += 1
					continue
				_going.append([now + _delay + _dice.randf() * _jitter, link[1 - way], packet])
	# Few enough to look through each time.
	var left: Array[Array] = []
	for g in _going:
		if g[0] <= now:
			(g[1] as PacketPeerUDP).put_packet(g[2])
			carried += 1
		else:
			left.append(g)
	_going = left

## Whether something is in a packet of ENet's that it sends again until it is answered, other than its own questions.
static func _has_words(packet: PackedByteArray) -> bool:
	var at := 4 if packet[0] & 0x80 else 2
	while at + 4 <= packet.size():
		match packet[at] & 0x0F:
			1: at += 8					# an answer
			5: at += 4					# a question
			6, 8: return true			# whole, and in pieces
			_: return false
	return false
