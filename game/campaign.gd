extends RefCounted

const REGIONS := ["passage","grove","loom","tide","horizon"]
const TITLES := ["First Breath","The Orchard of Light","The Patient Stars","The Drowned Archive","A Sea Between Us"]

static func create(index: int) -> RefCounted:
	return load("res://%s.gd" % REGIONS[index]).new()

static func scenery(index: int) -> Node3D:
	return load("res://%s_view.gd" % REGIONS[index]).new()

static func music(index: int, stage: int) -> int:
	return [[1,2,3,4],[1,0,1,4],[2,2,3,4],[2,3,3,4],[2,3,3,4]][index][stage]
