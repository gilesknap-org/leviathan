extends Node
# Sound effects by name. res://audio/sfx/<name>_<n>.ogg are random variants of <name>.
# A missing sound is silent.

## Every sound asked for with play(), whether or not there is a recording of it.
signal asked(sound: StringName, at: Variant, volume_db: float, pitch: float, carry: float)
signal played(sound: StringName, at: Variant)

const DIR := "res://audio/sfx/"
const VOICES := 40
const FLAT_VOICES := 14
const SAME_LIMIT := 5
const MANIFEST := "res://audio/sfx/manifest.json"

## Events that share a recording. An own file of the event's name always wins.
const ALIAS := {
	arc_lance_fire = "arc_start", arc_lance_loop = "arc_loop", arc_lance_vent = "arc_overheat",
	breacher_reload_out = "breacher_reload", rivet_gun_reload_out = "rivet_reload",
	dry_fire = "rivet_empty", equip = "weapon_switch", grapple_miss = "spanner_hit_metal",
	flare_burn = "flare_loop", flare_land = "step_metal",
	elevator_loop = "lift_loop", elevator_start = "switch", elevator_stop = "lift_stop",
	door_locked = "switch", lamp_click = "switch", barrel_fuse = "barrel_hiss",
	spit_fly = "acid_sizzle", grapple_return = "grapple_reel",
	acid_burst = "acid_splash", player_burn = "acid_splash", splash = "step_water_run",
	armour_ping = "rivet_impact_metal", plate_tear = "pipe_burst", plate_drop = "spanner_hit_metal", charge_crash = "rockfall",
	gib_burst = "gib", limb_off = "bone_crack", hit_weak = "bone_crack", host_release = "bone_crack",
	hit_flesh = "rivet_impact_flesh",
	impact_grass = "step_grass_run", impact_sand = "step_sand_run", spanner_hit_grass = "step_grass_run", spanner_hit_sand = "step_sand_run",
	foreman_slam = "foreman_step", foreman_throw = "foreman_attack", foreman_rev = "foreman_alert",
	brood_slam = "brood_footstep", brood_lay = "brood_birth",
	skitter_leap_tell = "skitter_leap", spitter_swell = "spitter_charge", spawn_scrape = "skitter_idle",
	stalker_hiss = "stalker_alert", stalker_retreat = "stalker_hurt", warden_roar = "warden_charge",
	mantle = "jump", player_jump = "jump", player_dash = "dash", player_slide = "dash",
	recorder_click = "log_open", paper = "ui_move", upgrade = "bench_upgrade", encounter_clear = "objective",
	ui_tick = "ui_move", ui_deny = "ui_back", ui_hit = "hit_marker", ui_hit_dull = "hit_marker",
	ui_hit_weak = "crit_marker", ui_kill = "crit_marker", sense = "stalker_idle", casing = "ui_move",
	cave = "amb_mine", amb_cave = "amb_mine", amb_hub = "amb_mine", amb_pumps = "amb_shaft", amb_flooded = "amb_cistern",
	body = "amb_body", heart = "amb_heart", station = "amb_station",
}
## The same for families of names: [prefix, suffix, new prefix, new suffix].
const FAMILIES := [
	["", "_slag_tell", "", "_attack"], ["", "_slam_tell", "", "_attack"], ["", "_saw_tell", "", "_attack"],
	["", "_sweep_tell", "", "_attack"], ["", "_strike_tell", "", "_attack"], ["", "_spew_tell", "", "_attack"], ["", "_lunge_tell", "", "_attack"],
	["", "_tell", "", "_attack"], ["", "_step", "", "_footstep"], ["", "_hit", "blood_splat", "-"],
	["", "_stagger", "", "_hurt"], ["", "_hunt", "", "_idle"], ["", "_notice", "", "_idle"],
	["step_", "", "step_", ""], ["land_", "", "land", "-"], ["pickup_", "", "pickup", "-"],
	["impact_", "", "rivet_impact_", ""], ["break_", "", "rivet_impact_", ""], ["spanner_hit_", "", "spanner_hit_", ""],
]
## Sounds with a note in them: always played at the pitch they were recorded at. One of a set
## can be asked for by number: &"garden_note_3".
const TUNED: Array[String] = ["phrase_", "garden_note", "sunbeam"]
## Recordings by surface, best first.
const GROUNDS := {
	stone = ["rock", "concrete"], dirt = ["rock"], grass = ["grass", "rock"], sand = ["sand", "rock"], glass = ["rock", "metal"], wood = ["concrete", "rock"],
	grate = ["grating", "metal"], metal = ["metal"], water = ["water", "flesh"], flesh = ["flesh"],
}

## Sounds with a place are not heard while this is set.
var muted := false
var _facts := {}
var _names := {}
var _variants := {}
var _last := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if FileAccess.file_exists(MANIFEST):
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		_facts = read if read is Dictionary else {}
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Sfx"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		_pool.append(p)
	for i in FLAT_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"Sfx"
		add_child(p)
		_flat.append(p)

## The recording that stands for an event, or the event's own name when there is none.
func recording(sound: StringName) -> StringName:
	if _names.has(sound):
		return _names[sound]
	var found := sound
	if not _exists(sound):
		if ALIAS.has(String(sound)):
			found = ALIAS[String(sound)]
		else:
			found = _family(String(sound))
	_names[sound] = found
	return found

func _family(sound: String) -> StringName:
	for f: Array in FAMILIES:
		if not (sound.begins_with(f[0]) and sound.ends_with(f[1])):
			continue
		if f[3] == "-":
			return f[2]
		var middle := sound.trim_prefix(f[0]).trim_suffix(f[1])
		if not f[1].is_empty():
			return StringName(f[2] + middle + f[3])
		var tail := "_run" if middle.ends_with("_run") else ""
		for ground: String in GROUNDS.get(middle.trim_suffix("_run"), []):
			if _exists(f[2] + ground + tail):
				return StringName(f[2] + ground + tail)
	return StringName(sound)

func _exists(sound: String) -> bool:
	return _facts.has(sound) or ResourceLoader.exists("%s%s_1.ogg" % [DIR, sound]) or ResourceLoader.exists("%s%s.ogg" % [DIR, sound])

## How far below full a recording is meant to sit, in dB. The world sets the thump itself.
func level(sound: StringName) -> float:
	return 0.0 if sound.begins_with("thump_") else float(_fact(sound, "volume_db", 0.0))

func _fact(sound: StringName, key: String, otherwise: float) -> Variant:
	var name_ := String(recording(sound))
	if not _facts.has(name_) and name_.get_slice("_", name_.get_slice_count("_") - 1).is_valid_int():
		name_ = name_.substr(0, name_.rfind("_"))
	return _facts.get(name_, {}).get(key, otherwise)

func reach(sound: StringName) -> float:
	var distance: Variant = _fact(sound, "distance", 0.0)
	return float(distance) if distance else 40.0

func variants(sound: StringName) -> Array:
	if _variants.has(sound):
		return _variants[sound]
	var event := sound
	sound = recording(sound)
	var found := []
	for extension: String in ["ogg", "wav"]:
		if ResourceLoader.exists("%s%s.%s" % [DIR, sound, extension]):
			found.append(load("%s%s.%s" % [DIR, sound, extension]))
		var misses := 0
		for n in 20:
			var path := "%s%s_%d.%s" % [DIR, sound, n, extension]
			if ResourceLoader.exists(path):
				found.append(load(path))
				misses = 0
			else:
				misses += 1
				if misses > 2:
					break
	_variants[event] = found
	return found

func has(sound: StringName) -> bool:
	return not variants(sound).is_empty()

func pick(sound: StringName) -> AudioStream:
	var list := variants(sound)
	if list.is_empty():
		return null
	var index := randi() % list.size()
	if list.size() > 1 and index == _last.get(sound, -1):
		index = (index + 1) % list.size()
	_last[sound] = index
	return list[index]

## Play once. `at` is a world position (Vector3) or null for sounds in the player's head.
## `carry` stretches the distance a positioned sound is heard over.
## Returns the player node, or null when the sound does not exist.
func play(sound: StringName, at: Variant = null, volume_db := 0.0, pitch := 1.0, carry := 1.0) -> Node:
	asked.emit(sound, at, volume_db, pitch, carry)
	var stream := pick(sound) if at == null or not muted else null
	if not stream:
		return null
	if not TUNED.any(func(start: String) -> bool: return sound.begins_with(start)):
		pitch *= randf_range(0.95, 1.05)
	volume_db += level(sound)
	played.emit(sound, at)
	if at == null:
		var flat := _free_flat()
		flat.stream = stream
		flat.volume_db = volume_db
		flat.pitch_scale = pitch
		flat.bus = &"UI" if sound.begins_with("ui_") else &"Sfx"
		flat.play()
		return flat
	var p := _free_3d(stream)
	if not p:
		return null
	p.stream = stream
	p.global_position = at
	p.max_distance = reach(sound) * 1.4 * carry
	p.unit_size = reach(sound) / 6.0 * carry
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.attenuation_filter_cutoff_hz = 2200.0 if _blocked(at) else 9000.0
	p.play()
	return p

## A looping sound attached to a node. Free the returned player to stop it. Null when missing.
func loop(sound: StringName, parent: Node3D, volume_db := 0.0, bus := &"Sfx") -> AudioStreamPlayer3D:
	var stream := pick(sound)
	if not stream:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = looped(stream)
	p.volume_db = volume_db + level(sound)
	p.bus = bus
	p.max_distance = reach(sound) * 1.4
	p.unit_size = reach(sound) / 6.0
	parent.add_child(p)
	p.play(randf() * stream.get_length())
	return p

## The same recording without an end. A copy of its own: elsewhere the recording is played once and has to stop.
static func looped(stream: AudioStream) -> AudioStream:
	if stream:
		stream = stream.duplicate()
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return stream

func _free_flat() -> AudioStreamPlayer:
	var best := _flat[0]
	for p in _flat:
		if not p.playing:
			return p
		if p.get_playback_position() > best.get_playback_position():
			best = p
	return best

func _free_3d(stream: AudioStream) -> AudioStreamPlayer3D:
	var best: AudioStreamPlayer3D
	var same := 0
	for p in _pool:
		if not p.playing:
			if not best or best.playing:
				best = p
		else:
			if p.stream == stream:
				same += 1
			if not best or (best.playing and p.get_playback_position() > best.get_playback_position()):
				best = p
	return null if same >= SAME_LIMIT else best

func _blocked(at: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if not camera or not camera.is_inside_tree():
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, at, Layers.WORLD)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit and hit.position.distance_to(at) > 0.6
