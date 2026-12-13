extends RefCounted

const ALPHA_REGIONS := ["passage","grove","loom","tide","horizon"]

# Insertion order is the travel order. The keys are permanent save identifiers.
const CHAPTERS := {
	"passage": ["First Breath", [1,2,3,4]],
	"grove": ["The Orchard of Light", [1,0,1,4]],
	"prism": ["The Glass Nursery", [0,1,2,4]],
	"aerie": ["The Wind Harps", [1,2,1,4]],
	"cochlea": ["Where the Sound Sleeps", [4,4,0,1]],
	"loom": ["The Patient Stars", [2,2,3,4]],
	"clock": ["The Clock That Turns Back", [1,2,3,4]],
	"tide": ["The Drowned Archive", [2,3,3,4]],
	"resonance": ["The Quiet Engine", [0,2,3,4]],
	"horizon": ["A Sea Between Us", [2,3,3,4]],
}
static var REGIONS := CHAPTERS.keys()

static func create(index: int) -> RefCounted:
	return load("res://%s.gd" % REGIONS[index]).new()

static func scenery(index: int) -> Node3D:
	return load("res://%s_view.gd" % REGIONS[index]).new()

static func title(index: int) -> String:
	return CHAPTERS[REGIONS[index]][0]

static func music(index: int, stage: int) -> int:
	return CHAPTERS[REGIONS[index]][1][stage]
