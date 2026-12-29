class_name CoopEcho extends Node
# Lets each player see and hear what happens on the other's machine: the host passes on every
# sound with a place and every burst, the guest those of its own shots. Many small things, sent
# together; losing one does no harm, except for sounds, which warn of attacks and always arrive.

const KINDS: Array[StringName] = [&"burst", &"drop", &"decal", &"flash", &"tracer", &"gibs", &"shake", &"rumble_at"]
## In the player's head, but news to both.
const FLAT: Array[StringName] = [&"encounter_clear"]
const ROOM := 900
const MOST := 14
## The far end of the level can keep its noises.
const EARSHOT := 90.0

## Above 0, nothing is passed on.
var hold := 0
## Above 0, this machine's own player is acting.
var mine := 0
## A hit whose blood the guest has already seen.
var bloodless := false

var _shows: Array = []
var _sounds: Array = []

func _ready() -> void:
	Fx.made.connect(_on_made)
	Sfx.asked.connect(_on_played)

func _open() -> bool:
	return Coop.active and hold == 0 and not Coop.telling and Coop.together() and not Story.in_cutscene and (Coop.host or mine > 0)

func _on_made(what: StringName, args: Array) -> void:
	if _open() and _shows.size() < 60 and not (bloodless and what in [&"burst", &"drop", &"decal"]):
		_shows.append([what, args])

func _on_played(sound: StringName, at: Variant, volume_db: float, pitch: float, carry: float) -> void:
	if not _open() or _sounds.size() > 40 or sound.begins_with("thump_") or (bloodless and sound in [&"hit_flesh", &"hit_weak"]):
		return
	if at == null:
		if sound in FLAT and Coop.host:
			_sounds.append([sound, null, volume_db, pitch, carry])
	elif (at as Vector3).distance_to(Coop.people.partner.global_position) < EARSHOT:
		_sounds.append([sound, at, volume_db, pitch, carry])

func _physics_process(_delta: float) -> void:
	if not Coop.together() or not Coop.link.other:
		_shows.clear()
		_sounds.clear()
		return
	while _shows:
		# As many as fit in one packet.
		var many := 0
		var bytes := 0
		while many < mini(_shows.size(), MOST) and (many == 0 or bytes < ROOM):
			bytes += var_to_bytes(_shows[many]).size()
			many += 1
		_seen.rpc_id(Coop.link.other, Coop.tale.epoch, _shows.slice(0, many))
		_shows = _shows.slice(many)
	if _sounds:
		_heard.rpc_id(Coop.link.other, Coop.tale.epoch, _sounds)
		_sounds = []

@rpc("any_peer", "call_remote", "unreliable", 1)
func _seen(at: int, shows: Array) -> void:
	if not Coop.link.heard() or not Coop.tale.here(at) or not Coop.link.allow(&"seen", 240) or shows.size() > MOST or not CoopLink.plain(shows):
		return
	hold += 1
	for show: Variant in shows:
		if show is Array and show.size() == 2 and show[0] is StringName and show[0] in KINDS and show[1] is Array and _fits(show[0], show[1]):
			Fx.callv(show[0], show[1])
	hold -= 1

## The right kinds of argument, near enough, and of a sane size.
static func _fits(what: StringName, args: Array) -> bool:
	var wants: Array = {
		&"burst": [TYPE_STRING_NAME, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT],
		&"drop": [TYPE_STRING_NAME, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT],
		&"decal": [TYPE_STRING_NAME, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT, TYPE_COLOR],
		&"flash": [TYPE_VECTOR3, TYPE_COLOR, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT],
		&"tracer": [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_COLOR, TYPE_FLOAT, TYPE_FLOAT],
		&"gibs": [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_INT, TYPE_BOOL, TYPE_FLOAT],
		&"shake": [TYPE_FLOAT, TYPE_VECTOR3, TYPE_FLOAT],
		&"rumble_at": [TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT],
	}[what]
	if args.size() != wants.size():
		return false
	for i in args.size():
		if typeof(args[i]) != wants[i]:
			return false
		if wants[i] == TYPE_FLOAT and (args[i] < 0.0 or args[i] > 400.0) or wants[i] == TYPE_INT and (args[i] < 0 or args[i] > 24):
			return false
	if what == &"burst":
		return args[3] <= 6.0 and (ParticleKit.KINDS.has(args[0]) or ParticleKit.SHELL.has(args[0]) or args[0] in [&"wake", &"powder", &"amber", &"pale_amber"])
	if what == &"drop":
		return args[0] in [&"blood", &"ichor"] and args[4] <= 0.18 and args[1].distance_squared_to(args[2]) <= 10.25 and args[3].is_normalized()
	if what == &"decal":
		return args[0] in [&"blood", &"ichor", &"acid", &"scorch", &"hole_metal", &"hole_stone", &"hole_wood"] and args[3] <= 12.0
	return true

@rpc("any_peer", "call_remote", "reliable")
func _heard(at: int, sounds: Array) -> void:
	if not Coop.link.heard() or not Coop.tale.here(at) or not Coop.link.allow(&"heard", 90) or sounds.size() > 41 or not CoopLink.plain(sounds):
		return
	hold += 1
	for s: Variant in sounds:
		if s is Array and s.size() == 5 and s[0] is StringName and s[0].length() < 48 and (s[1] == null or s[1] is Vector3) \
				and s[2] is float and s[3] is float and s[4] is float:
			Sfx.play(s[0], s[1], clampf(s[2], -60.0, 8.0), clampf(s[3], 0.3, 3.0), clampf(s[4], 0.2, 3.0))
	hold -= 1
