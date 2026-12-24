extends RefCounted
# A pair of Pilots who know the answer play every room, start to two-handed door.

const CASES := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10"]

func run(tree: SceneTree, case: String) -> Array[String]:
	var play := RoomPlays.new()
	await play.start(tree, int(case))
	if await play.solve(int(case)):
		await play.leave()
	elif play.log_.is_empty():
		play.fail("not solved")
	await play.end()
	return play.log_
