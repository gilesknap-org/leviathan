extends SceneTree

const W = preload("res://whistle.gd")
const View = preload("res://whistle_view.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		if failures < 8:
			push_error(detail)

func run() -> void:
	physical()
	phrases()
	interruptions()
	for slow in [-1,0,1]:
		play(slow)
	await scenery()
	print("Whistle failures ",failures)
	quit(1 if failures else 0)

func physical() -> void:
	var g := W.new()
	var start := Vector2(5.8,0)
	check(g.move(start,Vector2.UP*8,0).y > -3,"Human walked through low mouth")
	check(is_equal_approx(g.move(start,Vector2.UP*8,1).y,-8.),"Robot cannot enter")
	check(g.move(Vector2(5.8,-8),Vector2.RIGHT*5,1).x < 6.6,"Sleeve is not solid")
	check(g.move(Vector2.ZERO,Vector2.UP*60,0).y > -19,"Closed sail")
	for role in 2:
		var p := g.checkpoint()
		for lane in 3:
			p[role] = W.track(0,role,lane,0)
			check(not g.interact(1-role,PackedVector2Array([p[role],p[role]])),"Wrong hand")
			check(g.interact(role,p),"Take handle")
			for i in (5 if role == 0 else 8):
				var target := W.track(0,role,lane,i)
				p[role] = g.move(p[role],target-p[role],role)
				g.tick(p)
				check(g.cursor[role] == i and g.value(0,role,lane) == i,"Notch %d" % i)
				var live := W.new()
				live.apply(g.snapshot())
				check(live.snapshot() == g.snapshot(),"Live cursor roundtrip")
				live.apply(g.save_state())
				check(live.held[role] == -1 and live.value(0,role,lane) == -1,"No loose handle on disk")
			check(g.interact(role,p),"Park")
			var parked := g.snapshot()
			check(g.interact(role,p),"Take again")
			p[role] = g.move(p[role],Vector2.DOWN*10,role)
			g.tick(p)
			check(g.snapshot() == parked,"Stepping away restores prior detent")

func phrases() -> void:
	var g := W.new()
	g.reeds = PackedInt32Array([0,2,4,4,0,1])
	var songs := {}
	for i in 512:
		g.sleeves = PackedInt32Array([i%8,(i/8)%8,i/64,-1,-1,-1])
		if g.conflict():
			continue
		var bar := PackedInt32Array()
		var bird := PackedInt32Array()
		for j in 8:
			bar.append(g.player_note(0,j))
			bird.append(g.bird_note(j))
		check(bar.count(-1) == 3 and bird.count(-1) == 4,"Three rests and a breath")
		if songs.has(bar):
			continue
		songs[bar] = true
		g.stage = 2
		var free := bird.find(-1)
		g.sleeves[3] = free
		g.reeds[3] = -1
		check(g.mark(1,free,false) == "A?","Sleeve must show before pitch")
		g.reeds[3] = 4
		check(g.mark(1,free,false,true) == "C#5","Pitch did not reach the sleeve")
		var replies := {}
		for k in 512:
			g.sleeves[3] = k%8
			g.sleeves[4] = (k/8)%8
			g.sleeves[5] = k/64
			if g.conflict():
				continue
			var reply := PackedInt32Array()
			for j in 8:
				reply.append(g.player_note(1,j))
				check(reply[j] < 0 or bird[j] < 0,"Reply overlaps bird")
			replies[reply] = true
		check(replies.size() == 24,"Expected 4 choices of rest × 6 assignments")
		g.stage = 0
	check(songs.size() == 15,"Unexpected number of distinct rhythms")
	print("Distinct first rhythms ",songs.size(),", each with 24 replies for three distinct pitches")

func offer(g: W) -> void:
	var p := PackedVector2Array([W.bellows(g.bar(),0),W.bellows(g.bar(),1)])
	check(g.interact(0,p),"First listener")
	var state := g.snapshot()
	for i in 480:
		g.tick(p)
	check(state == g.snapshot(),"No timing window")
	check(g.interact(1,p),"Second listener")
	check(not g.interact(1,p),"No edits in mid-song")

func finish_bar(g: W) -> void:
	var p := g.checkpoint()
	for i in 800:
		if not g.playback:
			return
		g.tick(p)
	check(false,"Playback stalled")

func interruptions() -> void:
	var g := W.new()
	g.reeds = PackedInt32Array([0,0,0,0,3,4])
	g.sleeves = PackedInt32Array([0,2,3,0,4,5])
	for attempt in 4:
		offer(g)
		finish_bar(g)
		check(g.stage == 0 and g.conflict() != "","Repeated unison")
	var fix := g.suggestion(0)
	check(fix.x >= 0 and fix.y != 0,"Hint missed unison")
	g.reeds[1] = 3
	offer(g)
	check(g.stage == 1,"Corrected unison")
	check(g.answer_note(0,2) == 3 and g.answer_note(0,3) == 0,"The bird lost the edge pitches")
	var song := g.reeds.duplicate()
	g.playback = 91
	g.apply(g.save_state())
	check(g.playback == 1,"Restart whole bar")
	finish_bar(g)
	check(g.stage == 2,"Return breath")
	g.sleeves[3] = 1
	check(g.mark(1,1,false) == "×","Bird collision")
	offer(g)
	finish_bar(g)
	check(g.stage == 2,"Recoverable overlap")
	g.sleeves[3] = 0
	offer(g)
	check(g.stage == 3,"Reply accepted")
	check(g.player_note(0,1) == 3 and g.player_note(1,4) == 3,"Song changed during reprise")
	finish_bar(g)
	check(g.interact(1,g.checkpoint()),"Reprise")
	finish_bar(g)
	check(g.reeds == song,"Saved composition is immutable")
	var p := g.checkpoint()
	p[0] = Vector2(0,W.END)
	g.tick(p)
	check(not g.victory and not g.interact(1,p),"No solo exit or re-closing the bridge")

# The two choices come from the same frame, like two clients. Reload at
# every park, partial vote and the middle of both performances.
func play(slow: int) -> void:
	var g := W.new()
	var p := g.checkpoint()
	var next := [0,0]
	var resumed := {}
	for i in 13200:
		var actions := [g.probe(0,p),g.probe(1,p)]
		var restore := false
		for role in 2:
			var action: Vector3 = actions[role]
			var speed := 2.2 if role == slow else 4.4
			p[role] = g.move(p[role],Vector2(action.x,action.y)*speed/60.,role)
			check(g.valid(p[role],role),"Left the floor")
			if action.z and i >= next[role]:
				next[role] = i+24
				if g.interact(role,p) and g.held[role] < 0 and slow >= 0:
					restore = true
		g.tick(p)
		if g.playback == 80 and not resumed.has(g.stage):
			resumed[g.stage] = true
			restore = true
		if restore:
			var saved := g.save_state()
			g = W.new()
			g.apply(saved)
			p = g.checkpoint()
			check(g.snapshot() == saved,"Resume did not settle")
		if g.victory:
			print("Probe slow role ",slow," in ",i/60.," s")
			return
	check(false,"Stalled %s %s" % [p,g.snapshot()])

func scenery() -> void:
	var g := W.new()
	var p := g.checkpoint()
	for role in 2:
		var view := View.new()
		root.add_child(view)
		view.build(g,role)
		p[role] = W.track(0,role,0,0)
		view.update(.1,p)
		check(view.prompt(p,"Pad").contains("[ Pad ]"),"Bound control")
		for level in 3:
			view.request_hint()
			check(view.caption().begins_with("HINT"),"Missing hint")
		g.interact(role,p)
		view.update(.1,p)
		check(not view.caption().begins_with("HINT"),"Stale hint")
		g.interact(role,p)
		g.reeds = PackedInt32Array([0,3,2,4,2,1])
		g.sleeves = PackedInt32Array([0,2,3,0,4,5])
		g.stage = 3
		g.playback = W.LEAD+13*g.beat_ticks()
		view.update(.1,p)
		view.request_hint()
		check(view.caption().contains("laughter"),"Coda hidden")
		check(view.song.last == 13 and view.song.get_child_count() > 0,"No sound")
		check(view.art.words[13].text == g.mark(1,5,true),"Flock sang another tune")
		view.queue_free()
		g = W.new()
		p = g.checkpoint()
		await process_frame
	await create_timer(.5).timeout
