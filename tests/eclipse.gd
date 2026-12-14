extends SceneTree

const E = preload("res://eclipse.gd")
const Body = preload("res://body.gd")
const View = preload("res://eclipse_view.gd")
const H := E.HUMAN
const R := E.ROBOT
const STEP := 4.4/60.
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(message)

func run() -> void:
	geometry()
	occupied()
	backtrack()
	for role in 2:
		var view := View.new()
		root.add_child(view)
		test_view(view,role)
		view.free()
	routes()
	print("Eclipse failures ",failures)
	quit(1 if failures else 0)

func geometry() -> void:
	var d := E.new()
	for i in range(-14,229):
		var u := i*.1
		check(absf(E.unit(E.point(u,E.spine(u)))-u) < .0001,"polar seam")
	check(Body.HEIGHT[1] < E.ARCH and Body.HEIGHT[0] > E.ARCH,"clearance")
	for p in [E.point(-.12,R),E.point(2.5,15.6),E.point(5.5,15.6)]:
		check(d.valid(p,1) and not d.valid(p,0),"low gallery")
	var rear := E.point(-.4,R)
	var across := E.point(.5,R)-rear
	check(E.unit(d.move(rear,across,0)) < -.26,"human walked through lintel")
	check(d.move(rear,across,1).distance_to(E.point(.5,R)) < .001,"robot blocked")
	var p := d.move(E.point(.5,R),E.point(2.5,R)-E.point(.5,R),1)
	check(E.unit(p) < 1.,"skipped missing flower")
	check(not d.interact(1,d.checkpoint()),"remote cap")
	check(not d.interact(0,d.checkpoint()),"remote handle")
	check(not d.valid(E.point(9.1,9.),0),"early spiral")
	check(is_equal_approx(E.height(E.point(8.5,R))+Body.EYES[1],Body.EYES[0]),"eye lines")

func occupied() -> void:
	var d := E.new()
	var pair := PackedVector2Array([E.point(0,H),E.point(.5,R)])
	check(d.interact(0,pair),"take reflector")
	for i in E.BUDS:
		d.caps = 3 if i >= 6 else (1 if i >= 3 else 0)
		pair[1] = E.point(i+.5,R)
		pair[0] = E.point(minf(i+.5,6.6),H)
		d.tick(pair)
		check(not d.stray(i) and not d.overhead(i),"unlit %s"%i)
		pair[0] = E.point(6 if i <= 3 else 0,H)
		for n in 180:
			d.tick(pair)
		check(d.valid(pair[1],1) and d.open(i),"lost footing %s"%i)
		var restored := E.new()
		restored.apply(d.snapshot())
		check(restored.valid(pair[1],1),"lost sync support")
		check(d.save_state()[5] == 0 and not d.save_state()[3],"saved temporary support")
		pair[1] = E.point(2.5,R)
		d.tick(pair)
		check(i==8 or not d.open(i),"empty flower still held")
	d.mirror = E.LIMIT
	d.towing = false
	pair = PackedVector2Array([E.point(8,H),E.point(5.5,15.7)])
	for n in 9:
		check(d.interact(1,pair),"swing cap")
		d.tick(pair)
		check(d.valid(pair[0],0),"stranded human")
	check(d.stray(7) and d.open(7),"support lost on wall change")
	pair[0] = E.point(6.5,H)
	d.tick(pair)
	check(not d.open(7),"stale support")
	d.caps = 3
	d.mirror = 631
	check(not d.open(7) and d.open(8),"reflector reach")
	d.mirror += 1
	check(d.open(7),"overlap boundary")
	pair[1] = E.point(8.4,R)
	d.tick(pair)
	check(d.stage == 2,"solo latch")
	pair[0] = E.point(8,H)
	d.tick(pair)
	check(d.stage == 3 and not d.victory,"joint latch")
	pair[0] = E.point(22,6)
	d.tick(pair)
	check(not d.victory,"solo exit")
	pair[1] = E.point(22,7)
	d.tick(pair)
	check(d.victory,"joint exit")

func walk(d: E, pair: PackedVector2Array, role: int, u: float, radius: float) -> void:
	var target := E.point(u,radius)
	for n in 230:
		var p := pair[role]
		if p.distance_to(target) < .015:
			return
		var next := E.point(move_toward(E.unit(p),u,.23),radius)
		pair[role] = d.move(p,(next-p).limit_length(STEP),role)
		d.tick(pair)
		if pair[role] == p:
			break
	check(false,"walk blocked at %s heading to %s"%[pair[role],target])

func flip(d: E, pair: PackedVector2Array, u: float) -> void:
	walk(d,pair,1,u,15.7)
	check(d.interact(1,pair),"unreachable cap")
	walk(d,pair,1,u,R)

func backtrack() -> void:
	var d := E.new()
	var pair := d.checkpoint()
	walk(d,pair,0,0,H)
	check(d.interact(0,pair),"unreachable handle")
	walk(d,pair,0,1,H)
	walk(d,pair,1,2.5,R)
	flip(d,pair,2.5)
	walk(d,pair,0,4,H)
	walk(d,pair,1,5.5,R)
	flip(d,pair,5.5)
	pair[1] = d.move(pair[1],E.point(4.5,R)-pair[1],1)
	check(E.unit(pair[1]) >= 5.,"backlit petal admitted robot")
	flip(d,pair,5.5)
	walk(d,pair,1,2.5,R)
	flip(d,pair,2.5)
	walk(d,pair,0,1,H)
	walk(d,pair,1,-1,R)
	check(d.caps == 0 and d.stage == 2,"retreat destroyed refuge")
	var reload := E.new()
	reload.apply(d.save_state())
	check(solve(reload,reload.checkpoint(),0),"restart after retreat")
	check(solve(d,pair,1),"continued after retreat")

func test_view(view: View, role: int) -> void:
	var d := E.new()
	view.build(d,role)
	var pair := d.checkpoint()
	check(not view.caption().contains("HINT"),"unsolicited hint")
	for i in 3:
		view.request_hint()
		check(view.caption().begins_with("HINT"),"missing hint")
	pair[0] = E.point(0,H)
	pair[1] = E.point(2.5,15.7)
	view.update(.1,pair)
	check(not view.caption().contains("HINT"),"stale hint")
	check(view.prompt(pair,"Pad X").contains("Pad X"),"binding")
	var art := view.art
	# Check actual cylinder extents, not just which node is shown.
	for i in art.rays:
		for ray: MeshInstance3D in art.rays[i].get_children():
			var pose := ray.transform
			var size: float = pose.basis.y.length()*ray.mesh.height
			check(is_equal_approx(pose.origin.y+size*.5,3.45),"ray crosses canopy")
			check(absf(pose.origin.y-size*.5-E.level(i+.5,R)) < .0001,"ray misses flower")
	for cap in 4:
		d.caps = cap
		for mirror in range(E.LIMIT+1):
			d.mirror = mirror
			art.update(d,0)
			for i in E.BUDS:
				var local: Vector3 = art.reflector.basis.inverse()*art.at(i+.5,R)
				var under := absf(atan2(-local.z,-local.x)) <= E.ARC*E.HALF+.000001
				var vertical: bool = i != 8 and not under
				if i != 8:
					check(art.rays[i].visible == vertical,"shaft clipped at wrong angle")
				var side := false
				if art.leaks.has(i):
					var j := 0 if i<4 else 1
					var target := art.aperture(j,1 if i in [1,4] else -1)
					side = (art.caps[j].transform*(Vector3.BACK*.39)).distance_to(target) > .2
					check(art.leaks[i].visible == side,"wrong aperture")
				var p := E.point(i+.5,R)
				check(art.petals[i].visible == d.valid(p,1) and art.buds[i].visible == (vertical or side),"light and floor disagree")
	for u in [6.5,6.75,6.98]:
		d.stage = 2
		d.caps = 1
		d.mirror = E.LIMIT
		pair = PackedVector2Array([E.point(6.6,H),E.point(u,R)])
		d.tick(pair)
		check(d.open(6) and not d.open(7),"missed cap setup")
		view.update(.1,pair)
		for tier in 3:
			view.request_hint()
		check(view.caption().contains("go back") and view.caption().contains("second cap"),"missed cap hint")
		check(d.goal(1,pair).x == 5.5,"missed cap target")
		var copy := E.new()
		copy.apply(d.snapshot())
		check(solve(copy,pair.duplicate(),role),"return to second cap")
	d.stage = 3
	view.update(.1,d.checkpoint())
	check(art.stair.visible and not art.daylight.visible,"transformation")
	d.victory = true
	view.update(0,d.checkpoint())
	view.request_hint()
	check(view.prompt(pair,"E").is_empty() and not view.caption().contains("HINT"),"ending")

func solve(d: E, pair: PackedVector2Array, slow: int, resume := false) -> bool:
	var seen := {}
	for n in 5200:
		for role in 2:
			if role == slow and n%3 != 0:
				continue
			var a := d.probe(role,pair)
			if a.z:
				if not d.interact(role,pair):
					return false
			else:
				pair[role] = d.move(pair[role],Vector2(a.x,a.y)*STEP,role)
		d.tick(pair)
		for role in 2:
			if not d.valid(pair[role],role):
				return false
		if resume:
			var mark := [d.stage,d.caps,d.held,d.victory]
			if not seen.has(mark):
				seen[mark] = true
				var copy := E.new()
				copy.apply(d.save_state())
				if not solve(copy,copy.checkpoint(),-1):
					return false
		if d.victory:
			return true
	print("Stalled at ",d.snapshot()," ",pair)
	return false

func routes() -> void:
	for slow in [-1,0,1]:
		var d := E.new()
		check(solve(d,d.checkpoint(),slow,slow==-1),"probe or resume %s"%slow)
	# Take each other's route, park at the wrong end, or back out after
	# uncovering the next hole. All must remain reversible.
	for u in [-1.,.8,3.7,6.4]:
		var d := E.new()
		d.mirror = E.LIMIT
		var pair := PackedVector2Array([E.point(-.7,R),E.point(u,H)])
		check(solve(d,pair,-1),"wrong walk")
	for j in 2:
		for mirror in [0,118,433,660]:
			var d := E.new()
			d.stage = j+1
			d.caps = j
			d.mirror = mirror
			var pair := d.checkpoint()
			pair[1] = E.point(E.WELLS[j]+.5,15.7)
			for n in 10:
				check(d.interact(1,pair),"repeat cap")
			check(solve(d,pair,-1),"wrong cap or mirror")
