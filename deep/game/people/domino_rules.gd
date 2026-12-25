class_name DominoRules extends RefCounted
# Draw dominoes for two, double six. Who is 0 (the player) or 1 (Lamb).

enum { LEFT, RIGHT }

var hands: Array = [[], []]
var yard: Array = []
## Tiles as laid, left to right, each [left, right].
var chain: Array = []
## Which end each was added to, in the order they were played: [tile as [inner, outer], end].
var played: Array = []
var turn := 0
var passes := 0
## -1 while playing, else who won, or 2 for a draw.
var winner := -1
var points := 0

func deal(random: RandomNumberGenerator) -> void:
	var all: Array = []
	for a in 7:
		for b in range(a, 7):
			all.append([a, b])
	for i in range(all.size() - 1, 0, -1):
		var k := random.randi_range(0, i)
		var swap: Variant = all[i]
		all[i] = all[k]
		all[k] = swap
	hands = [all.slice(0, 7), all.slice(7, 14)]
	yard = all.slice(14)
	chain = []
	played = []
	passes = 0
	winner = -1
	points = 0
	# The highest double begins, or else the heaviest tile.
	turn = 0 if _opening(0) >= _opening(1) else 1

func _opening(who: int) -> int:
	return hands[who].reduce(func(best: int, t: Array) -> int:
		return maxi(best, (100 if t[0] == t[1] else 0) + t[0] + t[1]), 0)

func ends() -> Array:
	return [chain[0][0], chain[-1][1]] if chain else []

## The ends a tile fits: [], [LEFT], [RIGHT] or both.
func fits(tile: Array) -> Array:
	if chain.is_empty():
		return [RIGHT]
	var out := []
	if chain[0][0] in tile:
		out.append(LEFT)
	if chain[-1][1] in tile:
		out.append(RIGHT)
	return out

func can_play(who: int) -> bool:
	return hands[who].any(func(t: Array) -> bool: return not fits(t).is_empty())

func play(who: int, index: int, end: int) -> bool:
	var tile: Array = hands[who][index]
	if winner >= 0 or who != turn or end not in fits(tile):
		return false
	hands[who].remove_at(index)
	if chain.is_empty():
		chain.append(tile)
		played.append([tile, RIGHT])
	else:
		var joint: int = chain[0][0] if end == LEFT else chain[-1][1]
		var outer: int = tile[1] if tile[0] == joint else tile[0]
		if end == LEFT:
			chain.push_front([outer, joint])
		else:
			chain.push_back([joint, outer])
		played.append([[joint, outer], end])
	passes = 0
	if hands[who].is_empty():
		winner = who
		points = pips(1 - who)
	turn = 1 - who
	return true

## Take one from the yard, for someone who cannot play. False when it is empty.
func draw(who: int) -> bool:
	if who != turn or can_play(who) or yard.is_empty():
		return false
	hands[who].append(yard.pop_back())
	return true

func pass_turn(who: int) -> bool:
	if who != turn or can_play(who) or not yard.is_empty():
		return false
	passes += 1
	turn = 1 - who
	if passes >= 2:
		var a := pips(0)
		var b := pips(1)
		winner = 2 if a == b else (0 if a < b else 1)
		points = absi(a - b)
	return true

func pips(who: int) -> int:
	return hands[who].reduce(func(n: int, t: Array) -> int: return n + t[0] + t[1], 0)

## What a sensible person would play, looking only at their own tiles and the table: get rid of weight
## and doubles, and leave ends they can follow. [index, end], or [] when nothing fits.
func choose(who: int) -> Array:
	var best := []
	var most := -1.0
	for i in hands[who].size():
		var tile: Array = hands[who][i]
		for end: int in fits(tile):
			var value := float(tile[0] + tile[1]) + (4.0 if tile[0] == tile[1] else 0.0)
			var after := [tile[0], tile[1]]
			if chain:
				var joint: int = chain[0][0] if end == LEFT else chain[-1][1]
				after = [tile[1] if tile[0] == joint else tile[0], chain[-1][1] if end == LEFT else chain[0][0]]
			for k in hands[who].size():
				if k != i and (hands[who][k][0] in after or hands[who][k][1] in after):
					value += 2.5
			if value > most:
				most = value
				best = [i, end]
	return best
