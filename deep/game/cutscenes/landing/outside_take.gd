class_name LandingTake
# The long take (_claude/opening/THE_LONG_TAKE.md): one path from the open sea ahead of the Nellie, round her, up to where the
# island shows, and down through the after door, past the side of the hood and round into it. KEYS is all there is to change: the path is one curve with
# no corner in place, speed or pull, laid through these places at these times, and what lies between follows.
# tools/setpieces/take_path.py says how fast it is, without the game.

## Seconds from the first picture; place, level with the boat's course (+X starboard, +Y up, -Z ahead); what is looked at on her;
## how much of the look goes to the island instead, 0 to 1; upright angle of view.
const KEYS: Array[Array] = [
	[0.0, Vector3(1.5, 1.3, -36.0), Vector3(0.0, 2.6, -4.0), 0.0, 34.0],
	[2.5, Vector3(3.6, 1.5, -21.0), Vector3(0.3, 2.5, -4.0), 0.0, 35.0],
	[4.3, Vector3(6.1, 2.1, -12.2), Vector3(0.6, 2.5, -2.8), 0.0, 38.0],
	[7.0, Vector3(15.0, 3.1, 0.2), Vector3(0.2, 2.4, -0.6), 0.0, 40.5],
	[9.2, Vector3(24.0, 5.2, 14.5), Vector3(0.0, 2.2, -0.5), 0.0, 41.0],
	[11.2, Vector3(24.0, 14.0, 40.0), Vector3(0.0, 2.0, -1.0), 0.35, 44.0],
	[12.8, Vector3(13.0, 29.0, 72.0), Vector3(0.0, 2.0, -4.0), 0.86, 46.0],
	[14.3, Vector3(2.4, 41.5, 95.0), Vector3(0.0, 2.0, -4.0), 1.0, 48.0],
	[15.6, Vector3(0.4, 43.5, 97.0), Vector3(0.0, 2.0, -4.0), 0.96, 48.0],
	[16.6, Vector3(0.5, 36.5, 79.0), Vector3(0.2, 2.4, -3.0), 0.62, 49.0],
	[17.5, Vector3(0.8, 24.0, 52.0), Vector3(0.4, 2.8, -3.0), 0.22, 51.0],
	[18.3, Vector3(0.9, 14.2, 32.8), Vector3(0.5, 3.0, -4.0), 0.04, 53.0],
	[19.0, Vector3(0.9, 8.4, 20.0), Vector3(0.6, 3.0, -5.0), 0.0, 55.0],
	[19.8, Vector3(0.85, 4.7, 9.4), Vector3(0.6, 3.0, -7.0), 0.0, 58.0],
	[20.6, Vector3(0.74, 3.25, 2.6), Vector3(0.55, 3.0, -10.0), 0.0, 61.0],
	[21.3, Vector3(0.67, 3.08, -0.35), Vector3(0.55, 3.0, -16.0), 0.0, 63.0],
	[21.9, Vector3(0.69, 3.09, -0.98), Vector3(0.55, 3.0, -20.0), 0.0, 63.0],
	[22.45, Vector3(0.74, 3.08, -1.62), Vector3(0.55, 3.0, -20.0), 0.0, 63.0],
	[23.0, Vector3(0.55, 3.05, -1.98), Vector3(0.55, 3.0, -20.0), 0.0, 63.0],
]
## Where to look from the top: a little to port, and so far down that sky, island and horizon have the upper third and she the lower.
## The lighthouse swings over her at 15.1 s, and every 5.24 s before and after: the hang is timed by it.
const ISLAND := Vector3(-0.07, -0.158, -1.0)
## From here to there the path stops belonging to the sea and belongs to her deck, which rolls and pitches: before the stern is crossed.
const HERS := Vector2(17.9, 19.9)
## From here to there the look becomes Marlow's.
const MARLOWS := Vector2(20.8, 22.1)
## Over how long, before and after, the keys' curve is evened out.
const EVEN := 0.35

## Degrees of bank for each metre a second a second to the side, the most there is of it, and how late it follows, in seconds.
const BANK := 1.5
const MOST := 11.0
const LAG := 0.25
const ROLLS_OUT := Vector2(10.5, 12.6)

var _when: PackedFloat64Array = []
var _what: Array[PackedFloat64Array] = []
var _pull: Array[PackedFloat64Array] = []

func _init() -> void:
	for key in KEYS:
		var p: Vector3 = key[1]
		var l: Vector3 = key[2]
		_when.append(key[0])
		_what.append(PackedFloat64Array([p.x, p.y, p.z, l.x, l.y, l.z, key[3], key[4]]))
	_solve()

static func length() -> float:
	return KEYS[-1][0]

## The pull at every key that lets place, speed and pull all run through it unbroken: free at the start, at rest at the end.
func _solve() -> void:
	var n := _when.size()
	var above: PackedFloat64Array = [0.0]
	_pull = [_none()]
	for i in range(1, n):
		var before := _when[i] - _when[i - 1]
		var last := i == n - 1
		var after := 0.0 if last else _when[i + 1] - _when[i]
		var middle := 2.0 * (before + after) - before * above[i - 1]
		above.append(after / middle)
		var row := _none()
		for c in row.size():
			var rise := 0.0 if last else (_what[i + 1][c] - _what[i][c]) / after
			row[c] = (6.0 * (rise - (_what[i][c] - _what[i - 1][c]) / before) - before * _pull[i - 1][c]) / middle
		_pull.append(row)
	for i in range(n - 2, 0, -1):
		for c in 8:
			_pull[i][c] -= above[i] * _pull[i + 1][c]

static func _none() -> PackedFloat64Array:
	return PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])

func _raw(s: float) -> PackedFloat64Array:
	var i := clampi(_when.bsearch(s, false) - 1, 0, _when.size() - 2)
	var h := _when[i + 1] - _when[i]
	var b := (s - _when[i]) / h
	var a := 1.0 - b
	var out := _none()
	for c in 8:
		out[c] = a * _what[i][c] + b * _what[i + 1][c] + ((a * a * a - a) * _pull[i][c] + (b * b * b - b) * _pull[i + 1][c]) * h * h / 6.0
	return out

## [place, what it looks at, how much of the island, angle of view]
func at(s: float) -> Array:
	s = clampf(s, 0.0, length())
	var reach := minf(EVEN, minf(s, length() - s))
	var sum := _none()
	for i in range(-4, 5):
		var part := _raw(s + reach * i / 5.0)
		for c in 8:
			sum[c] += part[c] * (1.0 - absi(i) / 5.0) / 5.0
	return [Vector3(sum[0], sum[1], sum[2]), Vector3(sum[3], sum[4], sum[5]), clampf(sum[6], 0.0, 1.0), sum[7]]

## Into the turn round her bow, as anything does that hangs from its own rotors; radians, to the right when it is pulled to the right.
## That has run out as her wake comes to the middle, and from there the horizon lies level: it is what the island is read against.
func bank(s: float, right: Vector3) -> float:
	var then := s - LAG
	const STEP := 0.3
	var pull: Vector3 = ((at(then + STEP)[0] as Vector3) + at(then - STEP)[0] - (at(then)[0] as Vector3) * 2.0) / (STEP * STEP)
	var level := smoothstep(0.0, 1.5, then - STEP) * (1.0 - smoothstep(ROLLS_OUT.x, ROLLS_OUT.y, s))
	return deg_to_rad(MOST) * tanh(pull.dot(right) * BANK / MOST) * level
