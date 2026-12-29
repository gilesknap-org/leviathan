extends Node
# Where one wades and swims in the Station and the Cisterns: the place and size of every pool. Times and ways are fitted to them, so a
# sheet of water may be drawn longer, but its pool is not to grow with it.

const POOLS := {
	l1_station = {
		Pool5 = [Vector3(6.7, -4.95, -39.4), Vector3(20.6, 1.6, 24)],
		Pool6 = [Vector3(-35.5, -14.16, -78.9), Vector3(7.8, 0.5, 6.6)],
	},
	l3_cisterns = {
		LowerPool = [Vector3(0, 0, -3), Vector3(44, 3.6, 46)],
		DipPool = [Vector3(-6.5, 0, 36.25), Vector3(15, 3.6, 19.5)],		# as long as its sheet: at high water one is out of one's depth there
		MiddlePool = [Vector3(5, 16.4, -26), Vector3(24, 3.6, 16)],
		StairPool = [Vector3(-35.5, 2.2, 6), Vector3(12.2, 3.6, 12)],
		WellPool = [Vector3(-49.75, 8.3, -13.6), Vector3(20.5, 3.6, 13.6)],
		UpperPool = [Vector3(-3, 31.9, 22), Vector3(17, 3.6, 12)],
		GrottoPool = [Vector3(8.5, 0, 26), Vector3(15, 3.6, 12)],
		BlackLake = [Vector3(0, 22.7, 110), Vector3(68, 3.6, 52)],
	},
}

func run() -> Array[String]:
	var bad: Array[String] = []
	for id: String in POOLS:
		var level: Node = load("res://levels/%s/%s.tscn" % [id, id]).instantiate()
		var pools := level.find_children("*Pool*", "WaterVolume", true, false) + level.find_children("BlackLake", "WaterVolume", true, false)
		for pool: WaterVolume in pools:
			var was: Array = POOLS[id].get(String(pool.name), [])
			if not was:
				bad.append("%s: %s is new" % [id, pool.name])
			elif not pool.position.is_equal_approx(was[0]) or not pool.size.is_equal_approx(was[1]):
				bad.append("%s: %s is at %s and %s big, not at %s and %s" % [id, pool.name, pool.position, pool.size, was[0], was[1]])
		if pools.size() != POOLS[id].size():
			bad.append("%s has %d pools, not %d" % [id, pools.size(), POOLS[id].size()])
		level.free()
	return bad
