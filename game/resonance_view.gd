extends Node3D

const Game = preload("res://resonance.gd")
const Art = preload("res://resonance_art.gd")
const INTRO := [
	"ROBOT   /   I can feel her pulse through my feet. Every fourth beat is missing.",
	"HUMAN   /   Look under the skin. Those little lights are trying to get back into circulation.",
	"ROBOT   /   She’s sending a white cell to fight us. It’s caught in the same fever.",
	"HUMAN   /   She’s breathing all the way out.    ROBOT   /   I didn’t know I was holding mine."
]
const ROLES := ["Human","Robot"]
const COLORS := [Color("ffbd67"),Color("69ffea")]
var data: Game
var role: int
var art := Art.new()
var map := Control.new()
var players := PackedVector2Array()
var roots: Array[MeshInstance3D] = []
var cells: Array[MeshInstance3D] = []
var sockets: Array[MeshInstance3D] = []
var wards: Array[MeshInstance3D] = []
var petals: Array[Node3D] = []
var gifts: Array[MeshInstance3D] = []
var carriers: Array[MeshInstance3D] = []
var bubble: MeshInstance3D
var line := ""
var duration := 0.0
var hint := 0
var before := PackedInt32Array()
var time := 0.0

func point(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x,h,p.y)

func sign_at(p: Vector2, words: String, tint: Color, height := 2.1) -> void:
	var label := Label3D.new()
	label.position = point(p,height)
	label.text = words
	label.pixel_size = .012
	label.font_size = 44
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = tint
	label.visibility_range_end = 32
	add_child(label)

func disc(p: Vector2, color: String, radius := 1.88) -> MeshInstance3D:
	art.part(self,art.ball,point(p),Vector3(radius*2,.22,radius*2),art.finish(Art.INK))
	return art.part(self,art.ring,point(p,.13),Vector3.ONE*radius,art.finish(color,1.5))

func build(state: Game, player: int) -> void:
	role = player
	data = state
	add_child(art)
	art.build()
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(map)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.size = Vector2(204,250)
	map.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	map.position = get_viewport().get_visible_rect().size*Vector2(1,.5)-Vector2(224,125)
	map.draw.connect(_draw_map)
	for side in 2:
		var ink := Art.GOLD if side == 0 else Art.ICE
		for i in 4:
			var p := Game.bed(side,i)
			disc(p,ink)
			if side == role:
				sign_at(p,Game.NAMES[side][i],COLORS[side],2.65)
			for j in 9:
				var a := TAU*j/9
				var r := Vector3(cos(a),0,sin(a))
				var stem := art.part(self,art.ball,point(p,.56)+r*.82,Vector3(.3,1.4,.32),art.finish(Art.BLUE,.4))
				stem.rotation = Vector3(.55*sin(a),0,-.55*cos(a))
			for j in i+1:
				var a := TAU*j/(i+1)
				art.part(self,art.ball,point(p,1.35)+Vector3(cos(a),0,sin(a))*.54,Vector3.ONE*.54,art.finish(ink,2))
		disc(Game.root(side),ink)
		sign_at(Game.root(side),ROLES[side]+"  /  Cradle",COLORS[side])
		for i in 4:
			roots.append(art.part(self,art.ball,point(Game.root(side),.46)+Vector3(i*.66-1,0,0),Vector3(.56,.85,.56),art.finish(Art.BLUE)))
		carriers.append(art.part(self,art.ball,Vector3.ZERO,Vector3.ONE*.5,art.finish(ink,2.4)))
		gifts.append(disc(Game.end(side),ink))
		sign_at(Game.end(side),ROLES[side],COLORS[side])
	disc(Game.RELIC,Art.PEARL,1)
	sign_at(Game.RELIC,"Iri",Color(Art.PEARL),1.4)
	for i in 12:
		var a := i*2.4
		art.part(self,art.ball,point(Game.RELIC,.2+i*.067)+Vector3(cos(a),0,sin(a))*.29,Vector3.ONE*(.41-i*.018),art.finish(Art.PEARL,1.2))
	for i in 6:
		var p := Game.valve(i)
		var side := int(i>=3)
		var ink := Art.GOLD if side == 0 else Art.ICE
		disc(p,ink)
		sign_at(p,Game.STATIONS[i],COLORS[side])
		var step := Vector3.RIGHT if side == 0 else Vector3.BACK
		for j in 12:
			var origin := Vector3(-12,.06,p.y) if side == 0 else Vector3(p.x,.06,-72)
			art.part(self,art.ball,origin+step*(j*2),Vector3.ONE*.18,art.finish(ink,1))
	for i in 9:
		var p := Vector2(-8+8*(i%3),-68+8*floori(i/3.0))
		sockets.append(disc(p,Art.BLUE,2.4))
		cells.append(art.part(self,art.ball,point(p,.61),Vector3(1.5,1.2,1.5),art.finish(Art.PEARL,2)))
	disc(Game.CENTER,Art.ICE)
	sign_at(Game.CENTER,"Spring",Color(Art.ICE),1.3)
	for i in 4:
		var p := Game.nest(i)
		wards.append(disc(p,Art.PEARL))
		sign_at(p,Game.FLOWERS[i],Color(Art.PEARL),2.6)
		var bloom := Node3D.new()
		add_child(bloom)
		bloom.position = point(p)
		petals.append(bloom)
		for j in 8+i*2:
			var a := j*TAU/(8+i*2)
			var leaf := art.part(bloom,art.ball,Vector3(cos(a),.49,sin(a))*.81,Vector3(.57,1.91,.33),art.finish(Art.VIOLET,.77))
			leaf.rotation = Vector3(.96,a+PI/2,0)
		art.part(bloom,art.ball,Vector3.UP*.7,Vector3.ONE*.83,art.finish(Art.PEARL,1.6))
	var film := art.finish(Art.ICE,.46).duplicate() as StandardMaterial3D
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.albedo_color.a = .21
	film.cull_mode = BaseMaterial3D.CULL_DISABLED
	bubble = art.part(self,art.ball,Vector3.ZERO,Vector3.ONE*5,film)
	update(0,data.checkpoint())

func say(words: String, seconds := 8.0) -> void:
	line = words
	duration = seconds

func caption() -> String:
	return line if duration > 0 else ""

func _changed() -> void:
	var next_task := before.is_empty() or data.stage != before[0] or data.pair != before[2] or data.circuit != before[7] or data.healed != before[8]
	if next_task:
		hint = 0
	var outdated := not before.is_empty() and data.recovery != before[11]
	if hint == 3:
		outdated = outdated or data.board != before[6] or data.shield != before[9] or data.lure != before[10]
	if line.begins_with("HINT") and (next_task or outdated):
		duration = 0
	if before.is_empty() or data.stage != before[0]:
		say(INTRO[data.stage])
	elif data.memory != before[5]:
		if data.memory == 3:
			say("IRI   /   That second sound was my own heart. For nine minutes, she slowed hers to match it.",11)
		else:
			say("IRI   /   I fell asleep here once. Listen closely. Can you hear two beats?    /    Both touch the pearl.",10)
	elif data.misses != before[12]:
		say("The fever broke through. Both drink at the central spring. Every healed flower is safe.")
	elif data.healed != before[8]:
		say("The white cell folds a wing.   /   %d of four wounds closed." % data.healed)
	elif data.circuit != before[7]:
		say("One current restored. The golden sockets have moved.")
	elif data.farewell != before[13]:
		say("IRI   /   I can hear her again. Come up to the light.")
	before = data.snapshot()
	for i in 8:
		var filled := i%4 < data.pair or (i%4 == data.pair and data.planted & (1<<floori(i/4.0)))
		roots[i].material_override = art.finish(Art.PEARL,2) if filled else art.finish(Art.BLUE)
	for i in 9:
		cells[i].visible = bool(data.board & (1<<i))
		var socket: int = Game.GOALS[mini(1,data.circuit)] & (1<<i)
		sockets[i].material_override = art.finish(Art.GOLD,2) if socket else art.finish(Art.BLUE,.35)
	bubble.visible = data.shield >= 0
	if bubble.visible:
		bubble.position = point(Game.nest(data.shield))
	for i in 4:
		var ink := Art.PEARL
		if data.stage == 2:
			if role == 0 and i in Game.THREATS[data.healed]:
				ink = Art.ROSE
			if role == 1 and i == Game.WOUNDS[data.healed]:
				ink = Art.GOLD
			if i == data.shield:
				ink = Art.ICE
		wards[i].material_override = art.finish(ink,1.8)
	map.visible = data.stage < 3

func update(delta: float, positions: PackedVector2Array) -> void:
	players = positions
	time += delta
	duration -= delta
	if before != data.snapshot():
		_changed()
	art.animate(delta,data)
	map.queue_redraw()
	for i in 2:
		carriers[i].visible = bool(data.carrying & ~data.planted & (1<<i))
		carriers[i].position = point(players[i],2.36+.13*sin(time*3))
		if data.farewell & (1<<i):
			gifts[i].position.y = minf(8,gifts[i].position.y+delta)
	for i in 9:
		cells[i].position.y = .8+.23*sin(2*time+i)
	for i in 4:
		petals[i].scale.y = .94+.12*sin(3*time+i)
		if data.stage == 2 and role == 0 and i in Game.THREATS[data.healed]:
			petals[i].scale.y += .36*sin(time*5)

func hud_obstacle() -> Rect2:
	return map.get_global_rect() if map.visible else Rect2()

func _plot(p: Vector2) -> Vector2:
	return Vector2(102,132)+(p-Vector2(0,[-19,-60,-101][data.stage]))*4.6

func _write(p: Vector2, words: String, tint := Color.WHITE, size := 13) -> void:
	map.draw_string(ThemeDB.fallback_font,p+Vector2(-94,4),words,HORIZONTAL_ALIGNMENT_CENTER,188,size,tint)

func _draw_map() -> void:
	if data.stage >= 3:
		return
	map.draw_rect(Rect2(0,0,204,250),Color("100e24e6"))
	map.draw_rect(Rect2(0,0,204,2),COLORS[role])
	var title := ""
	var footer := ""
	match data.stage:
		0:
			title = "Tell %s   /   %s" % [ROLES[1-role],Game.NAMES[1-role][Game.CALLS[data.pair][1-role]]]
			footer = "Cradles   %d / 4" % data.pair
			for i in 4:
				_write(_plot(Game.bed(role,i)),Game.NAMES[role][i],COLORS[role])
			for side in 2:
				map.draw_arc(_plot(Game.root(side)),9,0,TAU,24,COLORS[side],2)
			_write(_plot(Game.RELIC)-Vector2(0,9),"Iri")
		1:
			title = "Current   %d / 2" % (data.circuit+1)
			footer = "Pearls into gold rings"
			for i in 6:
				_write(_plot(Game.valve(i)),Game.STATIONS[i],COLORS[int(i>=3)],16)
			for i in 9:
				var p := _plot(Vector2(-8+8*(i%3),-68+8*floori(i/3.0)))
				map.draw_arc(p,13,0,TAU,32,Color(Art.GOLD) if Game.GOALS[data.circuit] & (1<<i) else Color(Art.BLUE),2.4)
				if data.board & (1<<i):
					map.draw_circle(p,7,Color(Art.PEARL))
		2:
			title = "Fever   %d / 4" % (data.healed+1)
			footer = "Spring at centre"
			for i in 4:
				var p := _plot(Game.nest(i))
				var tag := ""
				if role == 0 and i in Game.THREATS[data.healed]:
					tag = "Strike"
				if role == 1 and i == Game.WOUNDS[data.healed]:
					tag = "Mend"
				if data.shield == i:
					tag += " + Ward"
				if data.lure == i:
					tag = "Lured"
				_write(p-Vector2(0,12),Game.FLOWERS[i])
				_write(p+Vector2(0,12),tag,COLORS[role],12)
			map.draw_arc(_plot(Game.CENTER),10,0,TAU,20,Color(Art.ICE),2)
	_write(Vector2(102,21),title,COLORS[role],15)
	_write(Vector2(102,233),footer)
	for i in 2:
		var dot := _plot(players[i]).clamp(Vector2(5,31),Vector2(199,216))
		map.draw_circle(dot,4,COLORS[i])
		if i == role:
			map.draw_arc(dot,6,0,TAU,16,Color.WHITE,1)

func attempted(p: Vector2) -> void:
	if data.stage == 0 and not data.carrying & (1<<role):
		for i in 4:
			if Game.near(p,Game.bed(role,i)) and i != Game.CALLS[data.pair][role]:
				say("That cell curls away. Ask your partner which one is calling.",4)
	elif data.stage == 1:
		for i in range(3*role,3*role+3):
			if Game.near(p,Game.valve(i)) and data.shift(data.board,i) == data.board:
				say("Nothing here can move. Try a crossing current.",4)

	elif data.stage == 2 and role == 0 and data.lure >= 0:
		var flower := Game.flower(p)
		if flower >= 0 and flower != Game.WOUNDS[data.healed]:
			say("That flower is healthy. Ask Robot which flower needs mending.",4)

func request_hint() -> void:
	hint = mini(3,hint+1)
	var text := ""
	match data.stage:
		0:
			text = "Your map names what your partner needs. Trade the two names."
			if hint >= 2:
				text = "Find your cell on the map, then carry it to the matching cradle in the middle."
			if hint == 3:
				text = "Collect %s and plant it at the %s cradle." % [Game.NAMES[role][Game.CALLS[data.pair][role]],ROLES[role]]
				if data.planted & (1<<role):
					text = "Tell your partner to collect %s." % Game.NAMES[1-role][Game.CALLS[data.pair][1-role]]
		1:
			text = "Move all three pearls into the gold rings. A pearl leaving one edge returns at the other."
			if hint >= 2:
				text = "Rows A–C flow right. Columns 1–3 flow down. Shift a pearl into your partner’s current."
			if hint == 3:
				var id := data.suggestion()
				text = "%s, use %s once. Ask again after each shift for the next move." % [ROLES[int(id>=3)],Game.STATIONS[id]]
		2:
			var pair: Array = Game.THREATS[data.healed]
			text = "Human sees both strikes. Robot sees the wound. Describe your map to each other."
			if hint >= 2:
				text = "Ward one strike and lure at the other. Keep the robot inside the ward while the human mends."
			if hint == 3:
				if data.shield not in pair:
					text = "Robot, ward %s. Human, lure at %s." % [Game.FLOWERS[pair[1]],Game.FLOWERS[pair[0]]]
				elif data.lure < 0:
					text = "Human, lure at %s." % Game.FLOWERS[pair[1] if data.shield == pair[0] else pair[0]]
				else:
					text = "Robot, stand at %s. Human, mend at %s." % [Game.FLOWERS[data.shield],Game.FLOWERS[Game.WOUNDS[data.healed]]]
			if data.recovery:
				text = "Both use the central spring once. Then cover the same pair of strikes again."
		3:
			text = "Walk beneath the heart. Each touch your own ring to send a beat to Iri."
	say("HINT   /   "+text,12)

func prompt(positions: PackedVector2Array, key: String) -> String:
	var p := positions[role]
	var bit := 1<<role
	var use := "[ %s ]   " % key
	if Game.near(p,Game.RELIC) and not data.memory & bit:
		return use+"Listen to Iri’s pearl"
	if data.stage > 0 and p.y > Game.LIMIT[data.stage-1]:
		return "Follow the current towards the heart"
	match data.stage:
		0:
			if data.planted & bit:
				return "Cell planted   /   Guide your partner to their cradle"
			if data.carrying & bit:
				return use+"Plant the cell" if Game.near(p,Game.root(role)) else "Carry the cell to the "+ROLES[role]+" cradle"
			for i in 4:
				if Game.near(p,Game.bed(role,i)):
					return use+"Gather "+Game.NAMES[role][i]
			return "Trade names   /   Find the cell your partner calls on your bank"
		1:
			for i in range(3*role,3*role+3):
				if Game.near(p,Game.valve(i)):
					return use+"Shift "+Game.STATIONS[i]+[" right"," down"][role]
			return ["Operate A–C on the left to shift rows right","Operate 1–3 at the entrance to pull columns down"][role]
		2:
			if data.recovery:
				if not data.recovery & bit:
					return "Help your partner find the spring"
				return use+"Drink" if Game.near(p,Game.CENTER) else "Regroup at the spring in the centre"
			var id := Game.flower(p)
			if role == 1:
				if data.lure >= 0:
					if id != data.shield:
						return "Return to the ward at "+Game.FLOWERS[data.shield]
					return "Hold here   /   Tell Human to mend "+Game.FLOWERS[Game.WOUNDS[data.healed]]
				if id == data.shield and id >= 0:
					return "Ward set   /   Ask Human to lure at the other strike"
				return use+"Ward "+Game.FLOWERS[id] if id >= 0 else "Ask Human for a strike to ward"
			if data.shield < 0:
				return "Call out both strikes   /   Robot wards one"
			if data.lure < 0:
				if id >= 0 and id != data.shield:
					return use+"Lure to "+Game.FLOWERS[id]
				return "Lure at the other strike   /   Check the ward before you call"
			if not Game.near(positions[1],Game.nest(data.shield)):
				return "Robot must return to the ward"
			return use+"Mend "+Game.FLOWERS[id] if id == Game.WOUNDS[data.healed] else "Ask Robot where to mend"
		3:
			if data.farewell & bit:
				return "Listen for your partner’s heartbeat"
			return use+"Send a heartbeat" if Game.near(p,Game.end(role)) else "Approach your ring beneath the heart"
	return ""
