extends SceneTree
# Checks for the two-player pieces. Each file test_<name>.gd has run(tree, case) -> Array[String] of complaints and CASES.
#   run.sh headless --fixed-fps 60 --script res://coop/puzzles/tests/run.gd -- test=line:hang+haul,solve
#   ... -- check            only compile

const HERE := "res://coop/puzzles/tests/"

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var bad := 0
	for dir: String in ["res://coop/puzzles/", HERE, "res://levels/coop_test/"]:
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				var script: GDScript = load(dir + file)
				if not script or not script.can_instantiate():
					print("BAD  ", dir + file)
					bad += 1
	# One broken file should not waste the turn of the others.
	if args.has("check"):
		print("COMPILED, %d bad" % bad)
		quit(1 if bad else 0)
		return
	for i in 3:
		await process_frame
	# test=line,solve runs both; test=solve:1+3 only those cases.
	for part: String in args.get("test", "line").split(","):
		var id := part.get_slice(":", 0)
		var test: RefCounted = load(HERE + "test_%s.gd" % id).new()
		var cases: Array = Array(part.get_slice(":", 1).split("+")) if ":" in part else Array(test.CASES)
		for case: String in cases:
			var from := Time.get_ticks_msec()
			var said: Array = await test.run(self, case)
			print("%s %s/%s %d ms" % ["FAIL" if said else "ok  ", id, case, Time.get_ticks_msec() - from])
			for line: String in said:
				print("      ", line)
			bad += said.size()
	await load("res://tests/tidy.gd").up(self)
	print("DONE, %d bad" % bad)
	quit(1 if bad else 0)
