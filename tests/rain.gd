extends SceneTree

const Rain = preload("res://rain.gd")
const View = preload("res://rain_view.gd")
const STEP := 4.4/60
var failures := 0
var saves := {}
var seen := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 8:
			push_error(message)
			print_stack()

func walk(g: Rain, p: PackedVector2Array, r: int, point: Vector2) -> void:
	p[r] = g.move(p[r],point-p[r],r)
	check(p[r].distance_to(point)<.002,"Blocked walk %s %s -> %s" % [g.snapshot(),p,point])
	g.tick(p)

func remember(g: Rain) -> void:
	var peer := Rain.new()
	peer.apply(g.snapshot())
	check(g.snapshot()==peer.snapshot(),"Wire state differs")
	saves[g.save_state()] = true

func use(g: Rain, p: PackedVector2Array, r: int, action: int) -> void:
	check(g.action(r,p)==action,"Wrong action %d at %s %s" % [action,p,g.snapshot()])
	check(g.interact(r,p),"Rejected use")
	seen[action] = true
	remember(g)

func settle(g: Rain, p: PackedVector2Array) -> void:
	var saved := g.save_state()
	for i in Rain.RISE:
		var y := Vector2(g.height(p[0]),g.height(p[1]))
		var before := g.progress()
		g.tick(p)
		for r in 2:
			check(g.valid(p[r],r) and absf(g.height(p[r])-y[r]) < .11,"Lost footing on lift")
		check(g.progress()==before and g.save_state()==saved,"Transient motion dirtied a save")
	remember(g)

func first(s: int) -> Rain:
	var g := Rain.new()
	var p := g.checkpoint()
	walk(g,p,0,Vector2(7*s,4))
	check(g.move(p[0],Vector2.UP*14,0).y>=2,"Human passed the low arch")
	walk(g,p,0,Vector2(0,4))
	walk(g,p,0,Rain.FRUIT)
	walk(g,p,1,Vector2(7*s,4))
	walk(g,p,1,Rain.splice(s))
	check(not g.interact(1,p),"Spliced free air")
	for i in 6:
		use(g,p,0,Rain.TAKE)
		walk(g,p,0,Vector2(-3.6*s,-8))
		use(g,p,0,Rain.PARK)
		check(not g.interact(1,p),"Spliced across the gap")
		use(g,p,0,Rain.TAKE)
		walk(g,p,0,Rain.FRUIT)
		use(g,p,0,Rain.LET_GO)
		use(g,p,0,Rain.TAKE)
		walk(g,p,0,Vector2(3.6*s,-8))
		check(not g.interact(1,p),"Unsecured sling")
		use(g,p,0,Rain.PARK)
		use(g,p,1,Rain.SPLICE)
		check(g.move(p[0],Vector2.UP*8,0).y>=-10,"Entered a moving tip")
		settle(g,p)
		check(g.feed==s and g.height(Rain.well(s))==10.,"Sap went the wrong way")
		walk(g,p,0,Vector2(3.5*s,-11))
		check(not g.interact(1,p),"Cut an occupied crossing")
		walk(g,p,0,Vector2(3.5*s,-8))
		if i<5:
			use(g,p,1,Rain.UNDO)
			settle(g,p)
	for r in 2:
		walk(g,p,r,Vector2(3.5*s,-8))
		for d in range(10,21):
			walk(g,p,r,Vector2(g.arc(-d),-d))
		walk(g,p,r,Vector2(0,-24))
	return g

func fan(g: Rain, s: int) -> void:
	var p := g.checkpoint()
	walk(g,p,1,Vector2(0,-24))
	check(g.move(Vector2(0,-24),Vector2.UP*18,0).y>=-28,"Human entered feeder")
	walk(g,p,1,Rain.LOST)
	use(g,p,1,Rain.SOCK)
	check(not g.interact(1,p),"Two socks from one")
	walk(g,p,1,Vector2(0,-40))
	# Test every feed choice with a rider. Both seams can open mid-walk.
	walk(g,p,0,Vector2(7*s,-24))
	walk(g,p,0,Vector2(7*s,-40))
	for dest: int in [1,-1,-1,1,s]:
		walk(g,p,1,Rain.hook(g.feed))
		use(g,p,1,Rain.FREE)
		settle(g,p)
		check(g.height(p[0])==0,"Rider left behind")
		check(g.move(p[0],Vector2.UP*9,0).y>=-44.5,"Walked up a cliff")
		check(absf(g.move(p[0],-s*Vector2.RIGHT*6,0).x)>=5,"Human crossed a thin root")
		walk(g,p,1,Rain.hook(dest))
		use(g,p,1,Rain.FEED)
		settle(g,p)
		check(g.height(p[0])==(10. if s==dest else 0.),"Wrong branch rose")
		check(absf(g.move(p[1],Vector2.RIGHT*dest*4,1).x)<5,"Robot stepped off the low fork")
	walk(g,p,0,Rain.vine(s))
	use(g,p,0,Rain.LIFT)
	walk(g,p,0,Vector2(s*7,-49))
	use(g,p,0,Rain.DROP)
	walk(g,p,0,Rain.vine(s))
	use(g,p,0,Rain.LIFT)
	walk(g,p,0,Rain.rim(s))
	use(g,p,0,Rain.TIE)
	use(g,p,0,Rain.UNTIE)
	walk(g,p,0,Rain.vine(s))
	use(g,p,0,Rain.LIFT)
	# Leave Human stranded. Drop the tether over the edge after the fall.
	use(g,p,1,Rain.FREE)
	settle(g,p)
	walk(g,p,0,Rain.rim(s))
	check(g.move(p[0],Vector2.DOWN*4,0).y < -44.5,"Fell from balcony")
	use(g,p,0,Rain.TIE)
	walk(g,p,1,Vector2(s*7,-40))
	walk(g,p,1,Rain.well(s))
	check(not g.interact(1,p),"Neither garden has sap")
	walk(g,p,1,Vector2(s*7,-40))
	walk(g,p,1,Rain.hook(-s))
	use(g,p,1,Rain.FEED)
	settle(g,p)
	walk(g,p,1,Vector2(s*7,-40))
	walk(g,p,1,Rain.well(s))
	use(g,p,1,Rain.WATER)
	check(g.move(p[0],Vector2.UP*12,0).y >= -53,"Crossed closed roots")
	settle(g,p)
	walk(g,p,1,Rain.rim(s))
	for r in 2:
		walk(g,p,r,Vector2(s*7,-62))
		walk(g,p,r,Rain.POOL)
		check(g.victory==bool(r),"Ended without a partner")
	remember(g)

func solve(g: Rain, slow := -1, p := PackedVector2Array()) -> bool:
	if p.is_empty():
		p = g.checkpoint()
	var cooldown := [0,0]
	for t in 13200:
		if g.victory:
			return true
		var moves := [g.probe(0,p),g.probe(1,p)]
		for r in 2:
			var a: Vector3 = moves[r]
			var old := g.height(p[r])
			p[r] = g.move(p[r],Vector2(a.x,a.y)*STEP*(.5 if r==slow else 1.),r)
			if absf(g.height(p[r])-old)>.09 or not g.valid(p[r],r):
				return false
			if a.z and t>=cooldown[r]:
				if not g.interact(r,p):
					return false
				cooldown[r] = t+24
		g.tick(p)
	print("Stalled ",p," ",g.snapshot()," ",g.suggest(0,p)," ",g.suggest(1,p))
	return false

# Exercise the full product of durable choices, including carrying the
# optional keepsake all the way back and undoing the first graft.
func checkpoints() -> void:
	for s: int in [-1,1]:
		for sock in [false,true]:
			var g := Rain.new()
			g.sock = sock
			remember(g)
			g.lean = s*Rain.BEND
			remember(g)
			g.graft = s
			g.feed = s
			g.stage = 1
			remember(g)
			g.stage = 2
			for feed: int in [-1,0,1]:
				g.feed = feed
				for tie: int in [-1,0,1]:
					g.tied = tie
					remember(g)
			g.stage = 3
			for root: int in [-1,1]:
				g.feed = -root
				g.tied = root
				g.victory = false
				remember(g)
				g.victory = true
				remember(g)
	check(saves.size()==62,"Incomplete checkpoint coverage")

# A direct diagonal towards the fork can oscillate at the gallery lip.
# Revisit it from the wrong side, including the long way over a balcony.
func detours() -> void:
	for s: int in [-1,1]:
		var g := Rain.new()
		var p := g.checkpoint()
		p[1] = Vector2(4*s,-5)
		check(solve(g,-1,p),"Back out of the middle stem")
		for pos: Vector2 in [Vector2(7*s,-49),Vector2(-7*s,-28),Vector2(7*s,-31)]:
			g = Rain.new()
			g.graft = s
			g.feed = s
			g.stage = 1
			g.lean = s*Rain.BEND
			g.apply(g.save_state())
			p = g.checkpoint()
			p[1] = pos
			check(solve(g,-1,p),"Backtrack to the low arch")

func views() -> void:
	for r in 2:
		var g := Rain.new()
		var p := g.checkpoint()
		var v := View.new()
		root.add_child(v)
		v.build(g,r)
		check(v.prompt(p,"Grip").is_empty(),"Unsolicited prompt")
		for tier in 3:
			v.request_hint()
			check(v.caption().begins_with("HINT"),"Hint missing")
		p[0] = Rain.FRUIT
		if not r:
			check(v.prompt(p,"Grip").contains("Grip"),"Binding ignored")
		g.interact(0,p)
		v.update(.1,p)
		check(not v.caption().begins_with("HINT"),"Stale instruction")
		for state in saves:
			g.apply(state)
			v.update(.1,g.checkpoint())
			v.request_hint()
			check(v.caption().begins_with("HINT") != g.victory,"Hint during ending")
			check(v.art.pair.visible==g.sock and v.art.loose.visible!=g.sock,"Sock state")
		for side: int in [-1,1]:
			g.hauling = side
			g.tied = 0
			for z in [-51.5,-49.,-45.]:
				p[0] = Vector2(side*7,z)
				v.art.update(g,p,.1)
				var root_stem := v.art.roots[Rain.index(side)]
				var tip := v.art.tips[Rain.index(side)].position
				check((root_stem.transform*Vector3.DOWN).is_equal_approx(tip),"Detached root")
				var near_eye := root_stem.transform*Vector3(0,-.75,0)
				check((near_eye.x-p[0].x)*side > .6,"Held root across view")
		v.free()

func run() -> void:
	remember(Rain.new())
	for s: int in [-1,1]:
		for garden: int in [-1,1]:
			fan(first(s),garden)
		check(solve(Rain.new(),Rain.index(s)),"Half-speed probe")
	checkpoints()
	detours()
	for state in saves:
		var g := Rain.new()
		g.apply(state)
		check(g.save_state()==state,"Unstable checkpoint")
		check(solve(g),"Unsolvable checkpoint %s" % [state])
	check(seen.size()==Rain.SOCK,"Missing action")
	views()
	await create_timer(.25).timeout
	print("Rain actions ",seen.size()," saves ",saves.size()," failures ",failures)
	quit(1 if failures else 0)
