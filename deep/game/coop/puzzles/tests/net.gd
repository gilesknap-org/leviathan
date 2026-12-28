extends SceneTree
# Two real processes play the rooms of coop_test together through the game's own co-op session, over a line that can be made
# slow and lossy. Prints what both sides say.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- rooms=1+2 [delay=40] [loss=2]
#   ... -- acts=res://levels/induction/tests/course.gd rooms=all most=1200     other acts than net_acts.gd
#   run.sh render ... -- show=<folder>    both games draw, and their acts may leave pictures in $PICTURES

const PairLine := preload("res://coop/tests/pair_line.gd")

var _failed := 0

func _init() -> void:
	_run.call_deferred()

## Two next to each other, as in coop/tests/pair.gd: even numbers below those that the system hands out, one pair for each process, and free.
func _free_ports() -> int:
	var port := 0
	for turn in 50:
		port = 16000 + (OS.get_process_id() + turn * 97) % 8000 * 2
		var one := PacketPeerUDP.new()
		var two := PacketPeerUDP.new()
		var free := one.bind(port) == OK and two.bind(port + 1) == OK
		one.close()
		two.close()
		if free:
			break
	return port

func _run() -> void:
	var o := {rooms = "1", delay = "0", loss = "0", most = "240", acts = "res://coop/puzzles/tests/net_acts.gd", show = ""}
	for arg in OS.get_cmdline_user_args():
		o[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var started := Time.get_ticks_msec()
	var folder := OS.get_cache_dir().path_join("coop_puzzles_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder)
	var port := _free_ports()
	var line := PairLine.new(port + 1, port, float(o.delay) / 1000.0, 0.0, float(o.loss) / 100.0)
	OS.set_environment("PICTURES", o.show)
	OS.set_environment("LOSS", o.loss)
	var way: PackedStringArray = ["--audio-driver", "Dummy", "--windowed", "--resolution", "640x360"] if o.show else ["--headless"]
	var start := func(who: String) -> int:
		OS.set_environment("XDG_DATA_HOME", folder.path_join("data_" + who.replace("again", "guest")))
		# UNDER=<program>: the host runs under it, a debugger for instance.
		var under := OS.get_environment("UNDER") if who == "host" else ""
		return OS.create_process(under if under else OS.get_executable_path(), way + PackedStringArray(["--path", ProjectSettings.globalize_path("res://"),
			"--log-file", folder.path_join(who + ".log"), "--script", "res://coop/puzzles/tests/net_side.gd", "--", who,
			str(port if who == "host" else port + 1), o.rooms, str(int(float(o.delay) * 0.12) + 10), o.acts]))
	var sides: Array[String] = ["host", "guest"]
	var ids: Array[int] = [start.call("host"), start.call("guest")]
	while Time.get_ticks_msec() - started < float(o.most) * 1000.0 and ids.any(func(id: int) -> bool: return OS.is_process_running(id)):
		# The acts may pull the cable, and may have a guest that crashed begin again.
		line.pulled = FileAccess.file_exists(folder.path_join("cable_out"))
		line.pump()
		OS.delay_usec(500)
		if sides.size() == 2 and FileAccess.file_exists(folder.path_join("want_second")) and not OS.is_process_running(ids[1]):
			sides.append("again")
			ids.append(start.call("again"))
	for id in ids:
		if OS.is_process_running(id):
			print("FAIL net: a process did not finish")
			_failed += 1
			OS.kill(id)
	for who in sides:
		var path := folder.path_join(who + ".log")
		var text := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
		var seen := {}
		var lines := text.split("\n")
		for i in lines.size():
			var t := lines[i]
			if t.begins_with("ok") or t.begins_with("FAIL") or t.begins_with("      ") and not t.contains("at: ") and not t.contains("] "):
				print("%-6s%s" % [who, t])
				_failed += int(t.begins_with("FAIL"))
			elif t.contains("!connected_peers.has(sender)") or t.contains("packet[1] != SYS_COMMAND_AUTH"):
				# A word that came before the other side had noted who joined, the first time or again. The engine drops it and says
				# so; told once, and not a failure: what was asked in the room shows whether anything is missing.
				if not seen.has(t):
					seen[t] = true
					print("%-6snote  %s" % [who, t])
			elif (t.contains("SCRIPT ERROR") or t.begins_with("ERROR:")) and not t.contains("still in use") and not seen.has(t) \
					# A level may ask for the way on its very first tick. Harmless.
					and not t.contains("before first map synchronization"):
				seen[t] = true
				print("%-6s%s  %s" % [who, t, lines[i + 1].strip_edges() if i + 1 < lines.size() else ""])
				_failed += 1
		if not text.contains("DONE"):
			print("FAIL %s stopped early; log %s" % [who, path])
			_failed += 1
	print("net rooms %s, %s ms, %s%% lost: %s in %d s" % [o.rooms, o.delay, o.loss, "FAILED %d" % _failed if _failed else "PASSED", (Time.get_ticks_msec() - started) / 1000])
	quit(1 if _failed else 0)
