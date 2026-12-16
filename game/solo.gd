extends Node

# Local ENet peers live and die with the window. Only the off-camera peer receives automated inputs.
const Session = preload("res://session.gd")
const Passage = preload("res://passage.gd")
const LOCAL := "127.0.0.1"
var initial_role := 0
var host: Session
var robot: Session
var next_use := 0
var companion: Session

func add_peer(label: String, session: Session) -> void:
	var branch := Node.new()
	branch.name = label
	add_child(branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(),branch.get_path())
	session.name = "Session"
	session.solo = true
	branch.add_child(session)

func start(human: Session, chapter: int) -> void:
	host = Session.new()
	add_peer("Host",host)
	host.problem.connect(human.problem.emit)
	host.story = true
	if chapter > 0:
		host.enter(chapter)
	var crypto := Crypto.new()
	var path := "user://solo-%s.cfg" % crypto.generate_random_bytes(16).hex_encode()
	host.serve(path,0,false,LOCAL)
	if not host.peer or not host.peer.host:
		return
	var port := host.peer.host.get_local_port()
	robot = Session.new()
	companion = robot
	add_peer("Robot",robot)
	robot.problem.connect(human.problem.emit)
	robot.join_session(LOCAL,port,1-initial_role,crypto.generate_random_bytes(16).hex_encode())
	human.join_session(LOCAL,port,initial_role,crypto.generate_random_bytes(16).hex_encode())

func stop() -> void:
	if robot:
		robot.close_session()
	if host:
		host.close_session()
		if FileAccess.file_exists(host.save_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(host.save_path))

func swap(current: Session) -> Session:
	if not companion or companion.present != 3 or current.present != 3 or current.chapter != companion.chapter:
		return current
	if current.passage.victory and current.final_region():
		return current
	var next := companion
	companion = current
	next_use = 0
	return next

static func prompt(p: Passage, role: int, here: Vector2, key: String, normal: String) -> String:
	var other: String = ["Robot","Human"][role]
	if p.stage == 0:
		var count := p.counts[role]
		if count == 4:
			return "Your phrase is complete   ·   Waiting for " + other
		var word: String = p.NAMES[p.KEYS[role][count]]
		var reed := p.nearest_key(role,here)
		var nearby := "Find the amber reeds on the left" if role == 0 else "Find the jade reeds on the right"
		if reed >= 0:
			nearby = "[ %s ] %s" % [key,p.NAMES[reed]]
		var status := "ready" if p.counts[1-role] == 4 else "playing"
		return "Play %s   ·   %s   ·   %d / 4   ·   %s %s" % [word,nearby,count,other,status]
	if p.stage == 1:
		if not p.lifted:
			if here.distance_to(p.LIFTS[role]) < 1.32:
				return "Hold here   ·   Waiting for " + other
			return "Stand on the amber disc before the arch" if role == 0 else "Go under the arch to the jade disc"
		if p.opened % 2 == role:
			return "Your turn   ·   Stand on the glowing %s disc   ·   %d / 4" % ["left" if role == 0 else "right",p.opened]
		return "%s’s turn   ·   %d / 4" % [other,p.opened]
	if p.journey.choice() and not p.journey.lines[role] and not p.journey.lines[1-role] and not p.journey.line_at(here):
		return "%s: Choose either path and use its wheel. I'll take the other." % other
	return normal

func _physics_process(_delta: float) -> void:
	if not companion or companion.role < 0:
		return
	var role := companion.role
	var side := 2*role-1
	var other := 1-role
	var here := companion.predicted
	if companion.travel:
		var goal := companion.travel.target(here,role)
		_drive(here.direction_to(goal) if here.distance_to(goal) > .08 else Vector2.ZERO,false)
		return
	if companion.chapter > 0:
		if companion.passage.victory:
			_drive(Vector2.ZERO,not companion.final_region())
			return
		var pair := companion.positions.duplicate()
		pair[role] = here
		var step: Vector3 = companion.passage.probe(role,pair)
		_drive(Vector2(step.x,step.y).limit_length(),step.z > 0)
		return
	var p := companion.passage as Passage
	var target := here
	var use := false
	if p.journey.active:
		var j := p.journey
		if not j.choice() and j.picks[other]:
			# Follow the player's latest choice, even after switching sides.
			target = j.CUTS[j.picks[other]-1]+Vector2(side,1)
			use = here.distance_to(target) < .32 and j.picks[role] != j.picks[other]
		elif j.choice() and j.lines[other]:
			var action := j.probe(role,here)
			_drive(Vector2(action.x,action.y),action.z > 0)
			return
	elif p.stage == 0:
		if p.counts[role] < 4:
			target = p.key_position(role,p.KEYS[role][p.counts[role]]) - Vector2(side,0)
			# Step clear of a reed before travelling along the row.
			if here.x*side > 6.5:
				# Go around the outside of the nearest reed before stepping in.
				var gap := 3.5 - 3.*roundf((3.5-here.y)/3.)
				target = Vector2(side*5.5,gap) if absf(here.y-gap)<.8 else Vector2(side*7.6,gap)
			elif here.x*side > 5.7 and absf(target.y-here.y) > .7:
				target = Vector2(side*5.5,here.y)
			else:
				use = here.distance_to(target) < .25
	elif p.stage == 1:
		# Derive the waypoint from the current position, including manual detours.
		if here.y > -9.7:
			target = Vector2(side*1.5,-10)
		elif not p.lifted:
			target = p.LIFTS[role]
		elif here.y > -25.6 or here.x*side < .55:
			target = Vector2(side*1.5,-26)
		else:
			var plate := role if p.opened <= role else role+2
			target = p.PLATES[plate]
	elif p.stage == 2:
		if here.y > -58:
			target = Vector2(side*1.5,-58.4)
		elif p.health[other] == 0:
			target = companion.positions[other]
			use = here.distance_to(target) < 2.
		elif p.attacker() == role:
			target = p.NESTS[p.defeated] + Vector2(side,0)
			use = here.distance_to(target) < .6
		else:
			target = Vector2(0,-65)
	else:
		target = Vector2(side*1.5,-85)
	_drive(here.direction_to(target) if here.distance_to(target) > .15 else Vector2.ZERO,use)

func _drive(direction: Vector2, use: bool) -> void:
	companion.control(direction,companion.angles[companion.role])
	if use and companion.present == 3 and companion.sequence >= next_use:
		companion.activate.rpc_id(1,companion.chapter)
		next_use = companion.sequence + 24
