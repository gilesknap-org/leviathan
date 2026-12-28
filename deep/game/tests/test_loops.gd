extends Node3D
# A sound that is looped somewhere still ends by itself where it is played once.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func run() -> Array[String]:
	await ends(&"grapple_return", "before anything was looped")
	# The Line's reel is the same recording as the hook coming back
	var at := Node3D.new()
	add_child(at)
	var reel := Sfx.loop(&"grapple_reel", at)
	await pause(reel.stream.get_length() + 1.0)
	check(reel.playing, "the reel stops while the Line is still being reeled in")
	at.free()
	await ends(&"grapple_return", "after the reel")
	# The Heights play their sounds in their own way
	var gulls := HeightsParts.play(self, "gulls", Vector3.ZERO, 0.0, 1.0, 60.0, true)
	check(gulls.stream.loop, "the gulls stop by themselves")
	gulls.free()
	for take: AudioStream in Sfx.variants(&"gull"):
		check(not take.loop, "after the Heights a gull heard elsewhere goes on for ever")
	return bad

func ends(sound: StringName, when: String) -> void:
	var p := Sfx.play(sound) as AudioStreamPlayer
	check(p.playing, "%s is not heard %s" % [sound, when])
	var long := p.stream.get_length() / p.pitch_scale
	await pause(long + 1.0)
	check(not p.playing, "%s, %.1f s long, is still heard a second after its end, %s" % [sound, long, when])
	p.stop()

## By the clock on the wall, as sound goes: a long first frame would end a timer early.
func pause(seconds: float) -> void:
	var till := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < till:
		await get_tree().process_frame
