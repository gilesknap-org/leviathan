class_name DartsRules
# A regulation board: where a point on it, in metres from the middle (x right, y up as the player
# sees it), scores.

const ORDER: Array[int] = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]
const BULL := 0.00635
const OUTER_BULL := 0.0159
const TREBLE := Vector2(0.099, 0.107)
const DOUBLE := Vector2(0.162, 0.170)
const EDGE := 0.2255

## [score, name], name as it is chalked: "T20", "D5", "Bull", "Miss".
static func score(at: Vector2) -> Array:
	var r := at.length()
	if r <= BULL:
		return [50, "Bull"]
	if r <= OUTER_BULL:
		return [25, "25"]
	if r > DOUBLE.y:
		return [0, "Miss"]
	var turn := fposmod(atan2(at.x, at.y) + PI / 20.0, TAU)
	var n := ORDER[int(turn / (TAU / 20.0)) % 20]
	if r >= TREBLE.x and r <= TREBLE.y:
		return [n * 3, "T%d" % n]
	if r >= DOUBLE.x:
		return [n * 2, "D%d" % n]
	return [n, str(n)]
