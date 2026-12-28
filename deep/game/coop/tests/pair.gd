extends SceneTree
# Plays the co-op game with two real processes joined over localhost, through a line that can be
# made slow and lossy, and checks that both agree.
#   GODOT=... deep/tools/run.sh headless --script res://coop/tests/pair.gd -- [delay=40] [loss=2] [only=move,doors]
#   ... -- level=kettle only=end  only its way out, which must wait for both, and for whoever is down
#   ... -- level=heights only=railway  its model village, played with the two sides' own hands
#   ... -- level=kettle only=car  the slot and the cable car on the second visit, down to the Workings
#   ... -- level=kettle only=pastimes  what stands about there for fun, used by the guest; heights as well
#   ... -- level=kettle only=each     a meal and a measuring for each of the two, one after the other with the guest away in between, and at once
#   ... -- level=kettle only=measure  the measuring door by the host, while the guest is at the dominoes with the same Mr Lamb
#   ... -- level=heights only=toys  golf, telescope, photograph, slide and strength tester, each by the guest while the host walks
#   ... -- level=heights only=cue  with the spanner only: the gun and the gallery, and the third token while the other stands in the parade's way
#   ... -- level=heights only=wheel  the weapon wheel of both at once, with a controller each: nothing is slowed for two
#   ... -- level=heights only=stairs  the two up the staff stairs again after it all, and down
#   ... -- level=l5_engine only=ending  the ending, skipped by the two together at one moment after another
#   ... -- level=heights only=tokens_host  its three tokens won by the host and taken by the guest; tokens_guest the other way about
#   ... -- level=l1_station only=power  its main switch, whose scene hangs on a flag
#   ... -- level=l1_station only=early  the guest's answers hang as the level begins: no breaker may be thrown before the host's side listens
#   ... -- level=l2_workings      a level of the game instead: every switch, door, lift and ladder, and some fights
#   ... -- level=l1_station only=first  what each has in the first seconds of a level: the objective, the enemies, the scene
# delay is milliseconds each way; loss is per cent of packets, each way. Which ones get lost is drawn from `dice`: the same
# number loses much the same ones, so several runs with one number are not several tries. still=<seconds>, with only=first:
# both games stand still for so long while they load, as real ones do. ways=new+saved+again, with only=first: a new game; then one
# carried on from its save; then the guest leaves and comes back. blink=0.1: the line fails for so long just as the host tells the
# guest where the game is, which is what losing a packet there does to them. draws=5: the guest is there, but its first
# three pictures take so long together, as with a card that takes its time over them.

## What `only` may be with a level, and the act it is.
const ONLY := {end = "way_out", car = "cable_down", railway = "railway", pastimes = "pastimes", measure = "measure", each = "each", toys = "toys", cue = "cue", wheel = "wheel", stairs = "stairs", ending = "ending", first = "first", power = "power", early = "early", tokens_host = "tokens_host", tokens_guest = "tokens_guest"}

const PairLine := preload("res://coop/tests/pair_line.gd")
const PLAN: Array[String] = ["join", "move", "ladder", "doors", "things", "clues", "hang", "fight", "down", "both_down", "next", "rest", "cable", "rejoin", "alone"]
## Played only when asked for: the first leaves the two at odds, the second takes two minutes, the third makes peace with the wardens.
const EXTRA: Array[String] = ["hostile", "still", "friend"]

var options := {delay = 0.0, loss = 0.0, jitter = 0.0, only = "", level = "", longest = 420.0, dice = 7.0, still = 0.0, ways = "new", blink = 0.0, draws = 0.0}
var folder := ""
var line: PairLine
var started := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var bits := arg.split("=")
		if bits.size() == 2 and options.has(bits[0]):
			options[bits[0]] = bits[1] if options[bits[0]] is String else float(bits[1])
	for only: String in options.only.split(",", false):
		if not (ONLY.has(only) if options.level else only in PLAN + EXTRA):
			print("PAIR FAILED: there is no only=%s %s" % [only, "with a level" if options.level else "without a level"])
			quit(1)
			return
	started = Time.get_ticks_msec()
	OS.set_environment("STILL", str(options.still))
	OS.set_environment("WAYS", options.ways)
	OS.set_environment("BLINK", str(options.blink))
	OS.set_environment("DRAWS", str(options.draws))
	folder = OS.get_cache_dir().path_join("coop_pair_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder)
	var port := _free_ports()
	line = PairLine.new(port + 1, port, options.delay / 1000.0, options.jitter / 1000.0, options.loss / 100.0, int(options.dice))
	var plan := (ONLY.get(options.only, "real") as String) if options.level else ",".join(_needed(options.only.split(",")) if options.only else PLAN)
	var host := _start("host", port, plan)
	var guest := _start("guest", port + 1, plan)
	var again := -1
	while Time.get_ticks_msec() - started < options.longest * 1000.0:
		line.pulled = FileAccess.file_exists(folder.path_join("cable_out"))
		line.mute = 1 if FileAccess.file_exists(folder.path_join("words_out")) else 0 if FileAccess.file_exists(folder.path_join("answers_out")) else -1
		line.pump()
		OS.delay_usec(500)
		if again < 0 and FileAccess.file_exists(folder.path_join("want_second")) and not OS.is_process_running(guest):
			again = _start("again", port + 1, plan)
		if not OS.is_process_running(host) and not OS.is_process_running(guest) and (again < 0 or not OS.is_process_running(again)):
			break
	for id: int in [host, guest, again]:
		if id > 0 and OS.is_process_running(id):
			print("FAIL pair: a process did not finish")
			OS.kill(id)
			_failed += 1
	for who: String in ["host", "guest", "again"]:
		_report(who)
	print("line: %d ms each way, %d%% lost each way; %d packets carried, %d dropped" % [options.delay, options.loss, line.carried, line.dropped])
	print("PAIR FAILED %d" % _failed if _failed else "PAIR PASSED, %d checks in %d s" % [_checks, (Time.get_ticks_msec() - started) / 1000])
	for file in DirAccess.get_files_at(folder):
		if not _failed and not OS.has_environment("KEEP"):
			DirAccess.remove_absolute(folder.path_join(file))
	if _failed:
		print("logs are in ", folder)
	quit(1 if _failed else 0)

## Everything needs the two to have joined, and what lies behind the door needs it open.
func _needed(only: PackedStringArray) -> Array[String]:
	var out: Array[String] = []
	var inside := "fight" in only or "down" in only
	for act: String in [PLAN[0]] + EXTRA + PLAN.slice(1):
		if act in only or act == "join" or act == "doors" and (inside or "both_down" in only) or act == "fight" and inside:
			out.append(act)
	return out

var _failed := 0
var _checks := 0

## Two next to each other. Even numbers below those that the system hands out, so that tests side by side do not take each other's.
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

func _start(who: String, port: int, plan: String) -> int:
	OS.set_environment("XDG_DATA_HOME", folder.path_join("data_" + who.replace("again", "guest")))
	return OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", folder.path_join(who + ".log"), "--script", "res://coop/tests/side.gd", "--", who, str(port), folder, plan] + ([options.level] if options.level else []))

## Only a side that says it is done has passed, and engine errors count against it.
func _report(who: String) -> void:
	var path := folder.path_join(who + ".log")
	if not FileAccess.file_exists(path):
		if who != "again":
			print("FAIL %s: never started" % who)
			_failed += 1
		return
	var done := false
	var expected := false
	for text in FileAccess.get_file_as_string(path).split("\n"):
		if text.begins_with("ok ") or text.begins_with("note "):
			print("%-6s%s" % [who, text])
			_checks += int(text.begins_with("ok "))
		elif text.begins_with("FAIL"):
			print("%-6s%s" % [who, text])
			_failed += 1
		elif text.contains("SCRIPT ERROR") or text.contains("USER ERROR") or (not expected and text.begins_with("ERROR:") and not text.contains("still in use at exit")
				# The first unreliable packets of someone joining, ahead of the word that they are in: dropped.
				and not text.contains("packet[1] != SYS_COMMAND_AUTH")
				# A level may ask for the way on its very first tick. Harmless.
				and not text.contains("before first map synchronization")):
			print("%-6s%s" % [who, text])
			_failed += 1
		elif text.begins_with("ERRORS "):
			expected = text.ends_with("expected")
		elif text.begins_with("DONE"):
			done = true
	if not done:
		print("FAIL %s: stopped early" % who)
		_failed += 1
