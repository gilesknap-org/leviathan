extends RefCounted

# Two eight-beat bars. In the first the sleeves stop wind, in the second
# they admit it. The letters on the comb follow three continuous reeds.
const WEAVE := [0,1,2,1,2,0,1,0]
const KEYS := [64,66,69,71,73]
const NAMES := ["E4","F#4","A4","B4","C#5"]
const SPAN := 27.
const END := -63.
const BEAT := 25 # Half a pulse at score 1, in 60 Hz ticks.
const LEAD := 24
const STRIDE := 1.05
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var reeds := PackedInt32Array([-1,-1,-1,-1,-1,-1])
var sleeves := PackedInt32Array([-1,-1,-1,-1,-1,-1])
var held := PackedInt32Array([-1,-1])
var cursor := PackedInt32Array([-1,-1])
var ready := 0
var playback := 0

func snapshot() -> PackedInt32Array:
	var state := PackedInt32Array([stage,int(victory),ready,playback,held[0],held[1],cursor[0],cursor[1]])
	state.append_array(reeds)
	state.append_array(sleeves)
	return state

func save_state() -> PackedInt32Array:
	var state := snapshot()
	# A loose handle springs back to its last detent. On disk, start a
	# performance from the breath before its first note.
	for i in range(4,8):
		state[i] = -1
	if playback:
		state[3] = 1
	return state

func apply(state: PackedInt32Array) -> void:
	stage = state[0]
	victory = bool(state[1])
	ready = state[2]
	playback = state[3]
	held = state.slice(4,6)
	cursor = state.slice(6,8)
	reeds = state.slice(8,14)
	sleeves = state.slice(14,20)

func progress() -> Array:
	return [stage,victory,playback > 0,ready]

func bar() -> int:
	return int(stage >= 2)

static func track(b: int, role: int, lane: int, notch: int) -> Vector2:
	var stride := STRIDE*(1.75 if role == 0 else 1.)
	return Vector2((2*role-1)*(2.8+3.*lane),-SPAN*b-6.-stride*notch)

static func bellows(b: int, role: int) -> Vector2:
	return Vector2(1.15*(role*2-1),-SPAN*b-16.5)

func checkpoint() -> PackedVector2Array:
	var points := PackedVector2Array()
	for role in 2:
		if stage%2 or ready & (1<<role) or playback:
			points.append(bellows(bar(),role))
		else:
			points.append(Vector2(-2.8 if role == 0 else 5.8,-SPAN*bar()))
	return points

static func height(_p: Vector2) -> float:
	return 0.

func valid(p: Vector2, role: int) -> bool:
	if p.y > 2 or p.y < END-2:
		return false
	for b in 2:
		var d := -p.y-SPAN*b
		if d < -2 or d > 18:
			continue
		if absf(p.x) > 10.15:
			return false
		# The low shell and the six rails are solid, including from behind.
		if d > 2.65 and d < 14.6:
			if role == 0 and p.x > 1.12:
				return false
			if absf(p.x-1.5) < .38:
				return false
			if d < 3.75 and p.x > 1.34 and absf(p.x-5.8) > 1.21:
				return false
		if d > 5.35 and d < 14.35:
			for lane in 3:
				if absf(absf(p.x)-(3.95+lane*3.)) < .52:
					return false
		return true
	if absf(p.x) > 2.08:
		return false
	return stage >= 2 if p.y > -SPAN else stage == 3 and not playback

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var steps := maxi(1,ceili(motion.length()/.14))
	var delta := motion/steps
	for i in steps:
		var across := pos+Vector2(delta.x,0)
		if valid(across,role):
			pos = across
		var along := pos+Vector2(0,delta.y)
		if valid(along,role):
			pos = along
	return pos

func lane_at(role: int, p: Vector2) -> int:
	var d := -p.y-SPAN*bar()
	if d < 5.35 or d > 14.35:
		return -1
	for lane in 3:
		var x := track(bar(),role,lane,0).x
		var offset := (p.x-x)*(role*2-1)
		if offset >= -1.58 and offset <= .68:
			return lane
	return -1

func notch_at(role: int, p: Vector2) -> int:
	var count := 4 if role == 0 else 7
	return clampi(roundi((-p.y-SPAN*bar()-6.)*count/(STRIDE*7)),0,count)

func value(b: int, role: int, lane: int) -> int:
	if bar() == b and held[role] == lane:
		return cursor[role]
	return (reeds if role == 0 else sleeves)[b*3+lane]

func sleeve_at(b: int, slot: int) -> int:
	var found := -1
	for i in 3:
		if value(b,1,i) == slot:
			if found >= 0:
				return -2 # Two sleeves shut the same hole.
			found = i
	return found

func player_note(b: int, slot: int) -> int:
	var lane := sleeve_at(b,slot)
	if b == 0:
		return value(0,0,WEAVE[slot]) if lane == -1 else -1
	return value(1,0,lane) if lane >= 0 else -1

# The reply is a line, not a loop. A reed between two birds must
# leave both neighbours distinct. A rest breaks the line.
func unison(slot: int, pitch: int) -> int:
	if pitch >= 0:
		for neighbour in [slot-1,slot+1]:
			if neighbour >= 0 and neighbour < 8 and bird_note(neighbour) == pitch:
				return neighbour
	return -1

# Both the big feathers and the small accessible score must show a sleeve
# immediately, even before the human has picked the corresponding pitch.
func mark(b: int, slot: int, answering: bool, compact := false) -> String:
	var lane := sleeve_at(b,slot)
	if lane == -2 or (b == 1 and lane >= 0 and bird_note(slot) >= 0):
		return "×"
	if (b == 1 or answering) and answer_note(b,slot) >= 0:
		return "Bird "+NAMES[answer_note(b,slot)] if b == 1 else "Bird"
	if (b == 0 and lane >= 0) or (b == 1 and lane < 0):
		return "–"
	var i: int = WEAVE[slot] if b == 0 else lane
	var note := value(b,0,i)
	if note < 0:
		return "ABC"[i]+"?"
	var sign := "=" if b == 1 and stage == 2 and unison(slot,note) >= 0 else ""
	return sign+("ABC"[i]+" " if not compact or b == 1 else "")+NAMES[note]

# The bird turns their first bar backwards, drawing breath in place of
# its first sounding note. That leaves four possible places for three replies.
func bird_note(slot: int) -> int:
	for j in slot:
		if player_note(0,7-j) >= 0:
			return player_note(0,7-slot)
	return -1

# In the first opening the chick slides from one edge pitch to the other.
func answer_note(b: int, slot: int) -> int:
	if b == 1:
		return bird_note(slot)
	if stage == 1 or stage == 3:
		var pair := gap_pair(sleeves.slice(0,3))
		if pair >= 0 and slot in [pair,pair+1]:
			return reeds[WEAVE[pair-1 if slot == pair else pair+2]]
	return -1

func gap_pair(gaps: PackedInt32Array) -> int:
	if gaps[0] == gaps[1] or gaps[0] == gaps[2] or gaps[1] == gaps[2]:
		return -1
	for i in range(1,6):
		if i in gaps and i+1 in gaps and i-1 not in gaps and i+2 not in gaps:
			if WEAVE[i-1] == WEAVE[i+2]:
				continue
			var heard := 0
			for j in 8:
				if j not in gaps:
					heard |= 1<<WEAVE[j]
			if heard == 7:
				return i
	return -1

func incomplete() -> bool:
	for i in 3:
		if value(bar(),0,i) < 0 or value(bar(),1,i) < 0:
			return true
	return false

func conflict() -> String:
	if incomplete():
		return "Some handles are still resting."
	var gaps := sleeves.slice(bar()*3,bar()*3+3)
	if gaps[0] == gaps[1] or gaps[0] == gaps[2] or gaps[1] == gaps[2]:
		return "Two sleeves share a beat."
	if bar() == 0:
		var pair := gap_pair(gaps)
		if pair < 0:
			for lane in 3:
				var heard := false
				for slot in 8:
					if WEAVE[slot] == lane and slot not in gaps:
						heard = true
				if not heard:
					return "Reed %s never sounded." % "ABC"[lane]
			for i in range(1,6):
				if i in gaps and i+1 in gaps and i-1 not in gaps and i+2 not in gaps:
					return "The same reed frames both sides of her opening."
			return "She tries to spread both wings between two notes."
		if reeds[WEAVE[pair-1]] == reeds[WEAVE[pair+2]]:
			return "The feathers on either side of the opening are level."
	else:
		for slot in gaps:
			if bird_note(slot) >= 0:
				return "Two voices land on beat %d." % (slot+1)
		if stage == 2:
			for i in 3:
				var pitch := reeds[3+i]
				var neighbour := unison(gaps[i],pitch)
				if neighbour >= 0:
					return "Reed %s on beat %d and the bird on %d both sing %s. Change pitch or move the sleeve." % [
						"ABC"[i],gaps[i]+1,neighbour+1,NAMES[pitch]]
	return ""

func interact(role: int, players: PackedVector2Array) -> bool:
	if victory or playback or stage == 1:
		return false
	var p := players[role]
	var lane := lane_at(role,p)
	if held[role] >= 0:
		if lane == held[role]:
			var values := reeds if role == 0 else sleeves
			values[bar()*3+lane] = notch_at(role,p)
		held[role] = -1
		cursor[role] = -1
		return true
	if stage != 3 and lane >= 0:
		held[role] = lane
		cursor[role] = notch_at(role,p)
		ready = 0
		return true
	if p.distance_to(bellows(bar(),role)) > 1.45 or held[1-role] >= 0:
		return false
	if stage == 3:
		# Do not close a crossing under a player during a reprise.
		if players[1-role].y < -SPAN-18:
			return false
		playback = 1
		return true
	ready ^= 1<<role
	if ready == 3:
		ready = 0
		playback = 1
		if conflict().is_empty():
			stage += 1
	return true

func beat_index() -> int:
	return floori(float(playback-LEAD)/beat_ticks()) if playback else -1

func beat_ticks() -> int:
	return 37 if stage == 3 else BEAT # Half a pulse at score 4.

func tick(players: PackedVector2Array) -> void:
	for role in 2:
		# No timing window. A listener can step off the bellows to reconsider.
		if ready & (1<<role) and players[role].distance_to(bellows(bar(),role)) > 1.45:
			ready &= ~(1<<role)
		if held[role] >= 0:
			if lane_at(role,players[role]) == held[role]:
				cursor[role] = notch_at(role,players[role])
			else:
				held[role] = -1
				cursor[role] = -1
	if playback:
		playback += 1
		if beat_index() >= (17 if stage == 3 else 9):
			playback = 0
			if stage == 1:
				stage = 2
	elif stage == 3 and players[0].y <= END and players[1].y <= END:
		victory = true

# Pick the smallest repair, keeping any other decisions the pair has made.
# Only requested hints and the accessibility probe consult this search.
func arrangement() -> PackedInt32Array:
	var start := 3*bar()
	var best := PackedInt32Array()
	var cost := 100
	var options := PackedInt32Array()
	for i in 8:
		if bar() == 0 or bird_note(i) < 0:
			options.append(i)
	for a in options:
		for b in options:
			for c in options:
				if a == b or a == c or b == c:
					continue
				var gaps := PackedInt32Array([a,b,c])
				# Break ties in favour of keeping the rhythm. Each bar has
				# at most three pitch changes, so four outweighs any tie.
				var changes := 5*(int(a != sleeves[start])+int(b != sleeves[start+1])+int(c != sleeves[start+2]))
				if changes >= cost:
					continue
				if bar() == 0:
					var pair := gap_pair(gaps)
					if pair < 0:
						continue
					if reeds[WEAVE[pair-1]] >= 0 and reeds[WEAVE[pair-1]] == reeds[WEAVE[pair+2]]:
						changes += 4
				else:
					for lane in 3:
						if unison(gaps[lane],reeds[3+lane]) >= 0:
							changes += 4
				if changes < cost:
					best = gaps
					cost = changes
	return best

func suggestion(role: int) -> Vector2i:
	var start := bar()*3
	var target := arrangement()
	if role == 0:
		for lane in 3:
			var pitch := reeds[start+lane]
			if pitch < 0 or (bar() == 1 and unison(target[lane],pitch) >= 0):
				var choice: int = [0,3,2,4,2,1][start+lane] if pitch < 0 else pitch
				while bar() == 1 and unison(target[lane],choice) >= 0:
					choice = (choice+1)%5
				return Vector2i(lane,choice)
		if bar() == 0:
			var pair := gap_pair(target)
			var lane: int = WEAVE[pair+2]
			if reeds[lane] == reeds[WEAVE[pair-1]]:
				return Vector2i(lane,(reeds[lane]+2)%5)
	else:
		for lane in 3:
			if sleeves[start+lane] != target[lane]:
				return Vector2i(lane,target[lane])
	return Vector2i(-1,-1)

func _towards(p: Vector2, target: Vector2, use := false) -> Vector3:
	var dir := p.direction_to(target)
	if p.distance_to(target) < .19:
		return Vector3(0,0,int(use))
	return Vector3(dir.x,dir.y,0)

func probe(role: int, players: PackedVector2Array) -> Vector3:
	if playback or victory:
		return Vector3.ZERO
	var p := players[role]
	var d := -p.y-SPAN*bar()
	var x := (role*2-1)*1.15
	if d < -2.1:
		return _towards(p,Vector2(x,-SPAN))
	if d < 4.28:
		var gate := -2.8 if role == 0 else 5.8
		if d < 2.65 and absf(p.x-gate) > .45:
			return _towards(p,Vector2(gate,-SPAN*bar()-1.5))
		return _towards(p,Vector2(gate,-SPAN*bar()-4.7))
	if stage == 3:
		if absf(p.x-x) > .45:
			return _towards(p,Vector2(x,p.y))
		return _towards(p,Vector2(x,END-1))
	var step := suggestion(role)
	var here := lane_at(role,p)
	if here >= 0 and here != step.x:
		return _towards(p,Vector2(p.x,-SPAN*bar()-15.45))
	if step.x < 0:
		if ready & (1<<role):
			return Vector3.ZERO
		return _towards(p,bellows(bar(),role),true)
	var target := track(bar(),role,step.x,step.y)
	if absf(p.x-target.x) > .35:
		return _towards(p,Vector2(target.x,p.y))
	return _towards(p,target,true)
