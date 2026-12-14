extends SceneTree

const Wing = preload("res://wing.gd")
const View = preload("res://wing_view.gd")
const STEP := 4.4/60
var failed := false

func _initialize() -> void:
	run.call_deferred()

# Return nonzero even when a failing check is inside a helper.
func check(ok: bool, detail: String) -> void:
	if not ok and not failed:
		failed = true
		push_error(detail)

func run() -> void:
	controls()
	branches()
	for role in 2:
		check(solve(Wing.new(),role,true),"probe stalled")
		views(role)
	await create_timer(.2).timeout
	if not failed:
		print("Borrowed Wing passed")
	quit(int(failed))

func shelf(i: int) -> Wing:
	var w := Wing.new()
	w.stage = i
	w.camp = i
	for k in i:
		w.route[k] = [Wing.CHANNEL,Wing.CLEFT,Wing.CROWN][k]
	return w

func controls() -> void:
	for i in 3:
		var w := shelf(i)
		var q := Wing.cleat(i,1)
		for direction in [Vector2.UP,Vector2.RIGHT]:
			var a: Vector2 = q-direction*4
			check(w.move(a,direction*8,0).distance_to(q)>1.65,"human through the quill")
			check(w.move(a,direction*4,1).distance_to(q)<.001,"robot blocked")
		for role in 2:
			w = shelf(i)
			var pair := w.checkpoint()
			# Even a perfect fit cannot launch without both lines attached.
			var ready := shelf(i)
			ready.caught = 1<<role
			ready.tips[2*i] = -Wing.GOAL[i].x
			ready.tips[2*i+1] = Wing.GOAL[i].y
			var path: int = Wing.paths(i)[0]
			pair[role] = Wing.point(i,Wing.SILL[path],15)
			ready.tick(pair)
			check(ready.brushed>0 and not ready.remaining,"departure with one line")
			pair[role] = Wing.cleat(i,1-role)
			check(not w.interact(role,pair),"caught partner’s silk")
			pair[role] = Wing.cleat(i,role)
			check(w.interact(role,pair) and not w.interact(role,pair),"duplicate catch")
			var s := Wing.side(i,role)
			var signum := s*2-1
			pair[role].x = signum*8.4
			w.tick(pair)
			var stable := w.progress()
			for j in 160:
				pair[role].x = signum*(8+.31*sin(j))
				w.tick(pair)
				check(w.progress()==stable,"chatter at notch boundary")
			pair[role] = Wing.point(i,signum*2,11)
			w.tick(pair)
			check(w.ends(i)[s]==signum*10,"walk off changed parked line")
			pair[role] = Wing.point(i,2,15)
			for j in 90:
				w.tick(pair)
			check(not w.remaining and w.stage==i,"solo launch")
			check(solve(restore(w),role),"recovery after single catch")

func restore(w: Wing) -> Wing:
	var before := w.snapshot()
	var copy := Wing.new()
	copy.apply(before)
	check(copy.snapshot()==before and copy.progress()==w.progress(),"wire round trip")
	copy.apply(w.save_state())
	check(w.snapshot()==before and not copy.remaining,"save mutated flight")
	return copy

func branches() -> void:
	var count := [0,0,0,0,0]
	for i in 3:
		for path: int in Wing.paths(i):
			for left: float in Wing.NOTCH:
				for right: float in Wing.NOTCH:
					var w := shelf(i)
					var pair := w.checkpoint()
					for role in 2:
						pair[role] = Wing.cleat(i,role)
						check(w.interact(role,pair),"could not catch")
						pair[role].x = -left if Wing.side(i,role)==0 else right
					w.tick(pair)
					var tips := Vector2(-left,right)
					check(w.ends(i)==tips,"crossed lines")
					var fit := Wing.fits(path,tips)
					var who := int(left+right>12)
					for attempt in 3:
						pair[who] = Wing.point(i,Wing.SILL[path],15)
						w.tick(pair)
						check(bool(w.remaining)==fit,"shadow and launch differ")
						if fit:
							break
						check(w.brushed>0 and w.ends(i)==tips,"lost parked ends on miss")
						pair[who].y += 3
						w.tick(pair)
					var saved := restore(w)
					var saved_snapshot := saved.snapshot()
					check(solve(saved,who),"failed recovery %s" % [w.snapshot()])
					if not fit:
						continue
					count[path] += 1
					var a := Wing.point(i,Wing.lane(path,0,0),15)
					var stable := w.progress()
					for frame in Wing.FLIGHT:
						check(w.move(a,Vector2.UP*6,0).y>a.y-1,"early entry")
						check(w.progress()==stable,"animation wrote checkpoint")
						w.tick(pair)
					check(w.stage==i+1 and w.route[i]==path and w.ends(i)==tips,"route lost")
					check(w.snapshot()==saved_snapshot,"live and disk settlement differ")
					if i == 1:
						var other := Wing.CLEFT if path==Wing.OUTSIDE else Wing.OUTSIDE
						var closed := Wing.point(i,Wing.lane(other,0,0),15)
						check(w.move(closed,Vector2.UP*5,0).y>=closed.y-1.01,"unselected route open")
					for role in 2:
						for track in 2:
							var start := Wing.point(i,Wing.lane(path,track,0),15)
							var p := w.move(start,Vector2.UP*20,role)
							check(absf(p.y-start.y+20)<.01,"outward walk")
							check(w.move(p,Vector2.DOWN*20,role).distance_to(start)<.08,"return walk")
							pair[role] = p
						w.tick(pair)
						check(w.camp==i+role,"shared camp moved too soon")
	check(count==[0,3,1,2,1],"unexpected solution counts %s" % [count])

func solve(w: Wing, slow: int, reload := false) -> bool:
	var players := w.checkpoint()
	for frame in 12000:
		var before := w.progress()
		for role in 2:
			if role == slow and frame%4==0:
				continue
			var action := w.probe(role,players)
			var p := players[role]
			players[role] = w.move(p,Vector2(action.x,action.y)*STEP,role)
			if not w.valid(players[role],role) or absf(w.height(p)-w.height(players[role]))>.07:
				return false
			if action.z and not w.interact(role,players):
				return false
		w.tick(players)
		if w.victory:
			if reload:
				print("role ",slow," with restarts, frames ",frame)
			return true
		if reload and before!=w.progress():
			w = restore(w)
			players = w.checkpoint()
	return false

func views(role: int) -> void:
	var w := shelf(1)
	var view := View.new()
	root.add_child(view)
	view.build(w,role)
	var pair := w.checkpoint()
	check(view.prompt(pair,"X").is_empty(),"unsolicited hint")
	for j in 3:
		view.request_hint()
		check(view.caption().begins_with("HINT"),"missing private hint")
	for k in 2:
		pair[k] = Wing.cleat(1,k)
		if k == role:
			check(view.prompt(pair,"X").contains("[ X ]"),"missing binding")
		w.interact(k,pair)
	var old := view.caption()
	pair[1].x = 2
	w.tick(pair)
	view.update(.5,pair)
	check(old!=view.caption() and view.caption().contains("cleft"),"stale hint")
	pair[0] = Wing.point(1,-2,15)
	w.tick(pair)
	view.update(.1,pair)
	check(view.art.wakes[Wing.CLEFT].visible and not view.art.wakes[Wing.OUTSIDE].visible,"wrong trail")
	for marker: MeshInstance3D in view.art.lips[Wing.CLEFT]:
		var top: float = marker.position.y+marker.scale.y*marker.mesh.radius
		check(top < Wing.RISE+view.art.Body.EYES[1],"sill hides the flight from Robot")
	for j in Wing.FLIGHT:
		w.tick(pair)
	pair[role] = Wing.NEST
	view.update(.2,pair)
	check(w.interact(role,pair),"missed nest")
	view.update(.2,pair)
	view.update(12,pair)
	view.attempted(Wing.NEST)
	check(view.caption()==View.MEMORY,"could not replay memory")
	pair[1] = Wing.point(2,-1.4,10.8)
	view.update(1.,pair)
	check(view.art.bird.wrap>.9,"missed shelter")
	w = shelf(3)
	pair = PackedVector2Array([Wing.perch(0),Wing.perch(1)])
	check(w.interact(role,pair) and not w.victory and not w.interact(role,pair),"solo ending")
	check(solve(restore(w),role),"missed reply")
	view.free()
