class_name LevelPlan extends Resource
# The map of one level, baked by deep/tools/map/map.sh into res://levels/<id>/plan.res. plan.py says what is in it.

@export var id := ""
@export var title := ""
## A printed plan of Halden's. Otherwise a page in Marlow's own pencil.
@export var printed := false
## Metres to a dot of the pictures.
@export var cell := 0.3
## {y, low, high, x, z, w, h}, highest first. x and z are the corner of the picture.
@export var storeys: Array = []
## {storey, low, high, area, at, room, zone, secret, made, plain, near, named, wide}: what the player uncovers at a time.
@export var patches: Array = []
## Between storeys. {kind (0 stairs, 1 ladder), x, z, yaw, low, high}: patches at both ends, -1 unknown.
@export var ways: Array = []
## {x, z, yaw, wide, a, b}
@export var doors: Array = []
## The patch the level starts in.
@export var start := 0
## {name, title, announce}
@export var zones: Array = []
## {title, at, wide, patches}: rooms that are no zone, from deep/tools/map/rooms.py.
@export var rooms: Array = []
## {key, title, open}. `open`: it lies on floor that is not hidden, so only its name is.
@export var secrets: Array = []
## patch, x, z, length: every patch in rows of whole metres.
@export var runs := PackedInt32Array()
## Two pictures to a storey, one after the other.
@export var pictures := PackedByteArray()

static var _known := {}

## The plan of a level, or null. The course has none.
static func of(level: StringName) -> LevelPlan:
	if not _known.has(level):
		var path := "res://levels/%s/plan.res" % level
		_known[level] = load(path) if level and ResourceLoader.exists(path) else null
	return _known[level]

## Where a storey's pictures begin.
func start_of(storey: int) -> int:
	var at := 0
	for i in storey:
		at += storeys[i].w * storeys[i].h * 8
	return at

## `which`: 0 the shape, 1 the marks.
func picture(storey: int, which: int) -> ImageTexture:
	var s: Dictionary = storeys[storey]
	var size: int = s.w * s.h * 4
	var from := start_of(storey) + which * size
	return ImageTexture.create_from_image(Image.create_from_data(s.w, s.h, false, Image.FORMAT_RGBA8, pictures.slice(from, from + size)))

## The patch at a spot of the level, or -1. `reach` is how far above its floor somebody may be.
func patch_at(at: Vector3, reach := 2.6) -> int:
	var best := -1
	var least := reach
	var from := 0
	for s: Dictionary in storeys:
		var i := floori((at.x - s.x) / cell)
		var k := floori((at.z - s.z) / cell)
		if i >= 0 and k >= 0 and i < s.w and k < s.h:
			var dot: int = (k * s.w + i) * 4
			# Over 128 is floor.
			if pictures[from + dot + 1] >= 122:
				var floor_y: float = lerpf(s.low, s.high, pictures[from + dot + 2] / 255.0)
				var off := absf(at.y - floor_y) if at.y > floor_y - 0.5 else INF
				if off < least:
					var marks: int = from + s.w * s.h * 4 + dot
					var patch := pictures[marks] + pictures[marks + 1] * 256 - 1
					if patch >= 0:
						best = patch
						least = off
		from += s.w * s.h * 8
	return best
