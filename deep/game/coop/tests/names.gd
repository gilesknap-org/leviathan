extends SceneTree
# Things that two machines have to find on each other must have a name. One made by a script without any is counted among its
# neighbours (CoopWorld.path_to), and whoever comes back later counts differently once some are gone.
# run.sh headless --script res://coop/tests/names.gd -- [level ...]

const GROUPS: Array[StringName] = [&"interactable", &"persistent", &"coop_piece"]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var game := root.get_node("Game")
	var levels := OS.get_cmdline_user_args()
	if levels.is_empty():
		for l: Dictionary in game.LEVELS:
			if String(l.id) not in levels:
				levels.append(String(l.id))
	var bad := 0
	for id in levels:
		game.level_id = StringName(id)
		change_scene_to_file("res://levels/%s/%s.tscn" % [id, id])
		for i in 90:
			await physics_frame
		var seen := {}
		for group in GROUPS:
			for node in get_nodes_in_group(group):
				if not current_scene.is_ancestor_of(node):
					continue
				var path := String(current_scene.get_path_to(node))
				# A door has its two handles from the start and keeps them
				if "@" in path and not _is_door(node.get_parent()) and not seen.has(path):
					seen[path] = true
					var script := node.get_script() as Script
					print("BAD  %s: %s, a %s %s" % [id, path, script.get_global_name() if script else node.get_class(), "verb '%s'" % node.verb if "verb" in node else ""])
		bad += seen.size()
		print("%s %s: %d without a name" % ["ok  " if seen.is_empty() else "    ", id, seen.size()])
	print("NAMES %d bad" % bad)
	quit(1 if bad else 0)

## Not `is Door`: this script is read before the game's own singletons are there, and would drag the door's in too early.
func _is_door(node: Node) -> bool:
	var script := node.get_script() as Script
	while script:
		if script.get_global_name() == &"Door":
			return true
		script = script.get_base_script()
	return false
