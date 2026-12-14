extends RefCounted

# Two tributaries feed the heart. Each partner can sense only what the
# opposite bank needs. A collected cell stays with its carrier until planted.
const CALLS := [[2,0],[0,3],[3,1],[1,2]]
const NAMES := [["Fan","Cup","Fork","Spire"],["One","Two","Three","Four"]]
const BEDS := [Vector2(-5,-8),Vector2(-16,-11),Vector2(-16,-30),Vector2(-5,-33)]
const RELIC := Vector2(0,-23)
const SEED := 0b000010101
const GOALS := [0b100001010,0b000001011]
const STATIONS := ["A","B","C","1","2","3"]
const CENTER := Vector2(0,-101)
const NESTS := [Vector2(-11,-11),Vector2(11,-11),Vector2(11,11),Vector2(-11,11)]
const FLOWERS := ["Iris","Lily","Bell","Rose"]
const THREATS := [[0,2],[3,0],[1,3],[2,1]]
const WOUNDS := [1,2,0,3]
const LIMIT := [-39,-79,-118,-139]
const RANGE := 2.0
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var pair := 0
var carrying := 0
var planted := 0
var memory := 0
var board := SEED
var circuit := 0
var healed := 0
var shield := -1
var lure := -1
var recovery := 0
var misses := 0
var farewell := 0
var routes := [{},{}]

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),pair,carrying,planted,memory,board,circuit,
		healed,shield,lure,recovery,misses,farewell])

func apply(data: PackedInt32Array) -> void:
	stage = data[0]
	victory = data[1] != 0
	pair = data[2]
	carrying = data[3]
	planted = data[4]
	memory = data[5]
	board = data[6]
	circuit = data[7]
	healed = data[8]
	shield = data[9]
	lure = data[10]
	recovery = data[11]
	misses = data[12]
	farewell = data[13]

func checkpoint() -> PackedVector2Array:
	var z: float = [2,-43,-84,-120][stage]
	return PackedVector2Array([Vector2(-3,z),Vector2(3,z)])

func height(_pos: Vector2) -> float:
	return 0.0

func move(pos: Vector2, motion: Vector2, _role: int) -> Vector2:
	return (pos+motion).clamp(Vector2(-18,LIMIT[stage]),Vector2(18,5))

static func bed(role: int, id: int) -> Vector2:
	return BEDS[id]*Vector2(1-2*role,1)

static func root(role: int) -> Vector2:
	return Vector2(-3+6*role,-20)

static func valve(id: int) -> Vector2:
	return Vector2(-13,-68+8*id) if id < 3 else Vector2((id-4)*8,-47)

static func nest(id: int) -> Vector2:
	return CENTER+NESTS[id]

static func end(role: int) -> Vector2:
	return Vector2(-2.5+5*role,-135)

static func near(p: Vector2, target: Vector2) -> bool:
	return p.distance_squared_to(target) <= RANGE*RANGE

static func flower(p: Vector2) -> int:
	for i in 4:
		if near(p,nest(i)):
			return i
	return -1

# Human pushes a row east. Robot draws a column south. Flow wraps at the rim.
static func shift(mask: int, id: int, stride := 1) -> int:
	var first := 3*id if id < 3 else id-3
	var step := 1 if id < 3 else 3
	var result := mask
	for n in 3:
		var src := first+step*n
		var dest := first+step*((n+stride)%3)
		result = (result & ~(1<<dest)) | (((mask>>src)&1)<<dest)
	return result

# Reverse search gives a shortest suggestion from every placement of three cells.
func suggestion() -> int:
	var table: Dictionary = routes[circuit]
	if table.is_empty():
		var queue := [GOALS[circuit]]
		table[GOALS[circuit]] = -1
		while not queue.is_empty():
			var goal: int = queue.pop_front()
			for id in 6:
				var prev := shift(goal,id,2)
				if not table.has(prev):
					table[prev] = id
					queue.append(prev)
	return table[board]

# Keep the old call and wound indices until the active round is complete.
# Earlier saves may already have a cell in hand or a ward in place.
func _open_current() -> void:
	if stage == 0 and planted == 3 and memory == 3:
		pair = CALLS.size()
		carrying = 0
		planted = 0
		stage = 1

func warder() -> int:
	return 1 if healed == 0 else 0

func opposite_wound() -> int:
	return (WOUNDS[healed]+2)%4

func interact(role: int, players: PackedVector2Array) -> bool:
	var p := players[role]
	var bit := 1<<role
	if victory:
		return false
	if near(p,RELIC) and not memory & bit:
		memory |= bit
		_open_current()
		return true
	match stage:
		0:
			if planted & bit:
				return false
			if not carrying & bit:
				if not near(p,bed(role,CALLS[pair][role])):
					return false
				carrying |= bit
			elif near(p,root(role)):
				planted |= bit
				_open_current()
			else:
				return false
		1:
			for id in range(3*role,3*role+3):
				if near(p,valve(id)):
					var moved := shift(board,id)
					if moved == board:
						return false
					board = moved
					if board == GOALS[circuit]:
						circuit += 1
						if circuit == GOALS.size():
							stage = 2
					return true
			return false
		2:
			if recovery:
				if not near(p,CENTER) or not recovery & bit:
					return false
				recovery &= ~bit
				return true
			var id := flower(p)
			if id < 0:
				return false
			if role == warder():
				if lure >= 0 or shield == id:
					return false
				shield = id
			elif lure == -1:
				if shield == -1 or shield == id:
					return false
				if id in THREATS[healed] and shield in THREATS[healed]:
					lure = id
				else:
					shield = -1
					recovery = 3
					misses += 1
			elif id == WOUNDS[healed] and near(players[warder()],nest(opposite_wound())):
				healed = 2 if healed == 0 else WOUNDS.size()
				shield = -1
				lure = -1
				if healed == WOUNDS.size():
					stage = 3
			else:
				return false
		3:
			if farewell & bit or not near(p,end(role)):
				return false
			farewell |= bit
			victory = farewell == 3
	return true

func tick(_players: PackedVector2Array) -> void:
	pass

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var p := players[role]
	var target := end(role)
	var use := true
	var bit := 1<<role
	match stage:
		0:
			if planted & bit:
				if memory & bit:
					return Vector3.ZERO
				target = RELIC
			else:
				target = root(role) if carrying & bit else bed(role,CALLS[pair][role])
		1:
			var id := suggestion()
			if (id < 3) != (role == 0):
				return Vector3.ZERO
			target = valve(id)
		2:
			var threats: Array = THREATS[healed]
			if recovery:
				if not recovery & bit:
					return Vector3.ZERO
				target = CENTER
			elif role == warder():
				use = shield not in threats
				target = nest(opposite_wound() if lure >= 0 else (threats[1] if use else shield))
			elif lure >= 0:
				target = nest(WOUNDS[healed])
				use = near(players[warder()],nest(opposite_wound()))
			else:
				target = nest(threats[1] if threats[0] == shield else threats[0])
				use = shield in threats
		3:
			if farewell & bit:
				return Vector3.ZERO
	if p.distance_to(target) < 0.55:
		return Vector3(0,0,int(use))
	var direction := p.direction_to(target)
	return Vector3(direction.x,direction.y,0)
