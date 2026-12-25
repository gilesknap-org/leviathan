class_name MapHand
# Marlow's lettering: capitals of single pencil strokes, drawn as lines so that they stay sharp at any size.

# On a grid four wide and six high, y down. A stroke is a run of points.
const GLYPHS := {
	"A": ["0,6 2,0 4,6", "0.8,4 3.3,4"], "B": ["0,0 0,6 3,5.8 3.9,4.6 3,3.1 0,3", "0,0 2.8,0.2 3.4,1.5 2.7,2.9 0.4,3"],
	"C": ["3.8,1 2.6,0 1,0.4 0,2.2 0,4 1,5.7 2.6,6 3.9,5"], "D": ["0,0 0,6 2.2,5.8 3.8,4.2 3.8,1.9 2.2,0.2 0,0"],
	"E": ["3.6,0 0,0 0,6 3.8,6", "0,3 2.8,2.9"], "F": ["3.7,0 0,0 0,6", "0,2.9 2.8,2.8"],
	"G": ["3.8,1 2.6,0 1,0.4 0,2.2 0,4 1,5.7 2.6,6 3.9,5 3.9,3.3 2.3,3.3"], "H": ["0,0 0,6", "4,0 4,6", "0,3.1 4,2.9"],
	"I": ["0,0 0,6"], "J": ["3,0 3,4.6 2.2,5.9 0.9,5.9 0,4.8"], "K": ["0,0 0,6", "3.8,0 0.1,3.5", "1.3,2.5 4,6"],
	"L": ["0,0 0,6 3.6,5.9"], "M": ["0,6 0.4,0 2.4,4 4.4,0 4.8,6"], "N": ["0,6 0,0 3.9,6 3.9,0"],
	"O": ["2.1,0 0.5,1 0,3 0.5,5 2,6 3.6,5 4.1,3 3.6,1 2.1,0"], "P": ["0,6 0,0 2.8,0.2 3.6,1.6 2.8,3.1 0,3.3"],
	"Q": ["2.1,0 0.5,1 0,3 0.5,5 2,6 3.6,5 4.1,3 3.6,1 2.1,0", "2.6,4.4 4.3,6.5"], "R": ["0,6 0,0 2.8,0.2 3.6,1.6 2.8,3 0,3.2", "1.8,3.1 3.9,6"],
	"S": ["3.6,0.9 2.4,0 0.8,0.3 0.2,1.6 1.1,2.7 2.9,3.3 3.8,4.6 2.9,5.8 1.2,6 0,5.1"], "T": ["0,0 4,0", "2,0 2,6"],
	"U": ["0,0 0,4.4 0.9,5.8 2.4,6 3.6,5.2 3.9,3.8 3.9,0"], "V": ["0,0 2,6 4,0"], "W": ["0,0 1.1,6 2.6,1.6 4,6 5.2,0"],
	"X": ["0,0 4,6", "3.9,0 0,6"], "Y": ["0,0 2,3", "4,0 2,3 1.9,6"], "Z": ["0.1,0 3.9,0 0,6 4,6"],
	"0": ["2,0 0.4,1 0,3 0.4,5 2,6 3.5,5 3.9,3 3.5,1 2,0"], "1": ["0,1.2 1.2,0 1.2,6"], "2": ["0.2,1.3 1.4,0 3,0.3 3.4,1.8 2.4,3.6 0,6 3.8,6"],
	"3": ["0.2,0.4 2.6,0 3.4,1.4 2.4,2.8 1.2,2.9", "2.4,2.8 3.8,4.3 2.8,5.8 0.1,5.8"], "4": ["2.9,6 2.9,0 0,4.2 4,4.2"],
	"5": ["3.6,0 0.5,0 0.3,2.6 2.6,2.4 3.7,4 2.8,5.7 0,5.9"], "6": ["3.1,0 0.8,2 0,4.2 1.2,5.9 3,5.7 3.7,4.2 2.7,3 0.6,3.4"],
	"7": ["0,0 3.9,0 1.4,6"], "8": ["2,2.9 0.4,1.6 1.9,0 3.5,1.4 2,2.9 0,4.6 1.9,6 3.9,4.6 2,2.9"], "9": ["3.6,2.2 2.2,3.2 0.4,2.6 0.3,0.9 1.8,0 3.5,0.8 3.6,2.4 2.4,6"],
	"'": ["0.3,-0.2 0,1.3"], "’": ["0.4,-0.2 0.4,0.5 0,1.4"], "-": ["0,3.2 2,3.1"], ".": ["0,5.8 0.25,6"], ",": ["0.3,5.6 0,6.8"],
	"&": ["4,6 0.8,1.6 1.4,0.1 2.6,0.6 2.3,2 0.3,4 0.8,5.8 2.4,5.8 4,3.6"], "!": ["0,0 0,4", "0,5.8 0.1,6"], "?": ["0,1.2 1.2,0 2.8,0.5 2.9,2 1.4,3.2 1.4,4.2", "1.4,5.8 1.5,6"],
	":": ["0,2.4 0.1,2.6", "0,5.4 0.1,5.6"], "(": ["1,-0.3 0,1.6 0,4.4 1,6.4"], ")": ["0,-0.3 1,1.6 1,4.4 0,6.4"], "/": ["0,6.4 2.8,-0.4"],
}
const BETWEEN := 1.55
const SPACE := 2.4

static var _strokes := {}

static func _of(letter: String) -> Dictionary:
	if not _strokes.has(letter):
		var out := {wide = 0.0, runs = []}
		for run: String in GLYPHS.get(letter, []):
			var points := PackedVector2Array()
			for pair in run.split(" "):
				var xy := pair.split(",")
				points.append(Vector2(float(xy[0]), float(xy[1])))
				out.wide = maxf(out.wide, points[-1].x)
			out.runs.append(_round(points))
		_strokes[letter] = out
	return _strokes[letter]

## A hand does not turn corners as sharply as a table of points. Closed and curved runs are eased; straight ones stay.
static func _round(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 5:
		return points
	var out := PackedVector2Array()
	for i in points.size() - 1:
		var a := points[maxi(i - 1, 0)]
		var d := points[mini(i + 2, points.size() - 1)]
		for k in 4:
			out.append(points[i].cubic_interpolate(points[i + 1], a, d, k / 4.0))
	out.append(points[-1])
	return out

## `high`: height of a capital.
static func width(text: String, high: float) -> float:
	var x := 0.0
	for letter in text.to_upper():
		x += (SPACE if letter == " " else _of(letter).wide + BETWEEN)
	return maxf(x - BETWEEN, 0.0) * high / 6.0

## `at` is the left end of the line the letters stand on.
static func write(on: CanvasItem, at: Vector2, text: String, high: float, color: Color) -> void:
	var unit := high / 6.0
	var pen := maxf(high * 0.085, 1.1)
	var x := 0.0
	var i := 0
	for letter in text.to_upper():
		i += 1
		if letter == " ":
			x += SPACE
			continue
		var g := _of(letter)
		# No two letters quite alike, but the same ones each time.
		var luck := absi(hash(text.substr(0, i)))
		var lift := ((luck % 17) / 16.0 - 0.5) * 0.5
		var lean := ((luck / 17 % 13) / 12.0 - 0.5) * 0.09 - 0.05
		for run: PackedVector2Array in g.runs:
			var line := PackedVector2Array()
			for p in run:
				line.append(at + Vector2(x + p.x + (p.y - 6.0) * lean, p.y - 6.0 + lift) * unit)
			on.draw_polyline(line, color, pen, true)
		x += g.wide + BETWEEN
