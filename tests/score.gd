extends SceneTree

# godot --headless --path game --script ../tests/score.gd
# Append -- --audition to keep the stereo renders under .tools/.
const Score = preload("res://score.gd")
const START := Vector3(0,1.6,4)
var ear := Camera3D.new()
var companion := Node3D.new()
var capture := AudioEffectCapture.new()
var score := Score.new()
var present := true
var walking := false
var step_at := 0
var peak := 0.0
var voices := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	# An assertion inside a coroutine can otherwise leave the engine running.
	create_timer(56.0).timeout.connect(quit.bind(1))
	var buses := AudioServer.bus_count
	capture.buffer_length = 10.0
	AudioServer.add_bus_effect(0,capture)
	root.add_child(ear)
	root.add_child(companion)
	var left := await space("left","grove",START)
	var right := await space("right","grove",START,PI)
	assert(left.x > 1.5*left.y and right.y > 1.5*right.x)
	# Before the first door, the source is already audible on the far side.
	var distant := await space("approach","passage",Vector3(0,1.6,-11))
	assert(distant.length() > .003)
	var open := await space("open","grove",START,0.0,true)
	var vault := await space("vault","passage",Vector3(0,1.6,-30),0.0,true)
	assert(vault.length() > .001 and vault.length() > 5*open.length())
	assert(AudioServer.bus_count == buses)

	root.add_child(score)
	score.setup()
	ear.position = START
	companion.position = START + Vector3.RIGHT*2
	process_frame.connect(context)
	score.set_stage(1)
	var discovery := await render("discovery",6.0)
	assert(not score._apart and not score._duet)
	companion.position.x = 18
	var apart := await render("apart",5.0)
	assert(score._apart and not score._duet)
	companion.position.x = 9
	await create_timer(.8).timeout
	assert(score._apart)
	companion.position.x = 3
	var duet := await render("together",7.0)
	assert(not score._apart and score._duet)
	assert(apart.length() < duet.length())
	score.set_stage(2)
	await render("warning",3.0)
	score.set_stage(3)
	walking = true
	companion.position.x = .5
	await render("danger",4.0)
	walking = false
	score.set_stage(1,true)
	companion.position.x = 18
	await render("fade",1.8)
	assert(score._apart)
	companion.position.x = 2
	var quiet := await render("quiet",2.5)
	assert(not score._apart and not score._duet and not score._rooms._source.playing)
	assert(quiet.length() < discovery.length()*.48)
	score.set_stage(4)
	await render("return",4.0)
	present = false
	companion.position.x = 80
	await create_timer(1.5).timeout
	assert(not score._apart)
	process_frame.disconnect(context)
	score.set_stage(0)
	await process_frame
	await process_frame
	assert(score._region.is_empty() and not score._rooms._source.playing)
	# Burst of stale movement updates and stage corrections. Finished
	# voices and both players' steps must retire, even under churn.
	for i in 30:
		score.set_stage(i % 5)
		score.footstep()
		score.footstep(true,companion)
		await process_frame
		voices = maxi(voices,score.get_child_count()+companion.get_child_count())
	await create_timer(1.5).timeout
	assert(companion.get_child_count() == 0 and score.get_child_count() < 15)
	print("Peak ",peak,", peak children ",voices)
	assert(peak < .7 and voices <= Score.MAX_VOICES+4)
	assert(capture.get_discarded_frames() == 0)
	AudioServer.remove_bus_effect(0,0)
	score.queue_free()
	ear.queue_free()
	companion.queue_free()
	await create_timer(.3).timeout
	assert(AudioServer.bus_count == buses)
	quit()

func context() -> void:
	score.set_context("grove",ear.position,companion.position,present)
	if walking and Time.get_ticks_msec() >= step_at:
		step_at = Time.get_ticks_msec()+250
		score.footstep()
		score.footstep(true,companion)
	voices = maxi(voices,score.get_child_count()+companion.get_child_count())

# Isolate the room return from music, using the same 3D mixer and listener.
func space(label: String, region: String, pos: Vector3, yaw := 0.0, step := false) -> Vector2:
	var scene := Score.new()
	root.add_child(scene)
	scene.setup()
	scene.set_process(false)
	ear.position = pos
	ear.rotation.y = yaw
	for i in 38:
		scene._bake_chunk()
		scene._rooms.advance(.016,false)
	scene.set_context(region,pos,pos,true)
	scene._rooms.advance(.55,false)
	await create_timer(.15).timeout
	if step:
		scene.footstep()
	else:
		scene._rooms.advance(.1,false)
	var result := await render(label,1.8,.42 if step else 0.)
	scene.queue_free()
	await process_frame
	return result

func render(label: String, seconds: float, skip := 0.) -> Vector2:
	capture.clear_buffer()
	await create_timer(seconds).timeout
	var samples := capture.get_buffer(capture.get_frames_available())
	var rate := AudioServer.get_mix_rate()
	assert(samples.size() > rate*seconds*.75)
	var energy := Vector2.ZERO
	var start := int(rate*skip)
	for i in samples.size():
		var s := samples[i]
		peak = maxf(peak,maxf(absf(s.x),absf(s.y)))
		if i >= start:
			energy += s*s
	energy /= samples.size()-start
	var rms := Vector2(sqrt(energy.x),sqrt(energy.y))
	print(label," RMS ",rms)
	if "--audition" in OS.get_cmdline_user_args():
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.stereo = true
		clip.mix_rate = int(rate)
		var bytes := PackedByteArray()
		bytes.resize(samples.size()*4)
		for i in samples.size():
			bytes.encode_s16(i*4,int(samples[i].x*32767))
			bytes.encode_s16(i*4+2,int(samples[i].y*32767))
		clip.data = bytes
		var dir := ProjectSettings.globalize_path("res://../.tools")
		DirAccess.make_dir_recursive_absolute(dir)
		assert(clip.save_to_wav(dir+"/score-"+label+".wav") == OK)
	return rms
