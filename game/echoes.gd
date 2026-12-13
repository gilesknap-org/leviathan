extends Node3D

const Passage = preload("res://passage.gd")
const PALETTE := [Color("ffad53"),Color("44ffe9")]
const ALERT := Color("ff3852")
const INK := Color("11374a")
const ROLES := ["Human", "Robot"]
var hint_state := []
var together := false
var canopy := Node3D.new()
var discs: Array[MeshInstance3D] = []
var arch_open := false
var gates: Array[MeshInstance3D] = []
var bars: Array[MeshInstance3D] = []
var pads: Array[MeshInstance3D] = []
var enemy := Node3D.new()
var core: MeshInstance3D
var blades: Array[MeshInstance3D] = []
var seam: MeshInstance3D
var dial: Array[MeshInstance3D] = []
var time := 0.0
var stage := -1
var hint := -1
var hint_until := 0
var runes: Array[Label3D] = []
var line := ""
var line_until := 0
var data: Passage
var role: int
var finale := false
var shelter := StandardMaterial3D.new()
var burst: MeshInstance3D
var aid: MeshInstance3D
var thresholds: Array[MeshInstance3D] = []
var last_count := 0

func piece(mesh: Mesh, pos: Vector3, size: Vector3, color: Color, power := 0.0, parent: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.4
	mat.emission_enabled = power > 0
	mat.emission = color
	mat.emission_energy_multiplier = power
	node.material_override = mat
	node.position = pos
	node.scale = size
	parent.add_child(node)
	return node

func inscription(pos: Vector3, text: String, color: Color, size := 36) -> Label3D:
	var label := Label3D.new()
	add_child(label)
	label.text = text
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = size
	label.modulate = color
	label.outline_size = 10
	label.pixel_size = 0.009
	label.visibility_range_end = 14
	label.visibility_range_end_margin = 3
	label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	label.double_sided = true
	return label

func point(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x,y,p.y)

func build(state: Passage, player: int) -> void:
	data = state
	role = player
	_low_arch()
	for i in 3:
		var z: float = Passage.DOORS[i]
		gates.append(piece(BoxMesh.new(),Vector3(0,1.8,z),Vector3(6,3.6,0.24),INK))
		var door := gates.back() as MeshInstance3D
		for j in 3:
			var trim := TorusMesh.new()
			trim.inner_radius = 0.93
			trim.outer_radius = 1.0
			var radius := 0.36 + j*0.36
			var wheel := piece(trim,Vector3(0,0,0.58),Vector3(radius/6,0.15,radius/3.6),PALETTE[j%2],0.65,door)
			wheel.rotation.x = PI/2
		for x in [-2.8,2.8]:
			piece(BoxMesh.new(),Vector3(x,1.9,z),Vector3(0.26,3.8,0.4),PALETTE[0 if x < 0 else 1],1.4)
		piece(BoxMesh.new(),Vector3(0,3.8,z),Vector3(6,0.25,0.42),INK)
	for side in 2:
		for i in 4:
			var p := data.key_position(side,i)
			var color: Color = PALETTE[side]
			piece(CylinderMesh.new(),point(p,0.53),Vector3(0.68,0.53,0.68),INK)
			var jewel := piece(SphereMesh.new(),point(p,1.32),Vector3(0.34,0.44,0.34),color,1.8)
			if side == role:
				dial.append(jewel)
				inscription(point(p,1.98),Passage.NAMES[i],color,42)
			var ring := piece(TorusMesh.new(),point(p,1.32),Vector3.ONE*0.42,color,0.55)
			ring.rotation.z = PI*0.5
	var code := PackedStringArray()
	for key in Passage.KEYS[1-role]:
		code.append(Passage.NAMES[key])
	var receiver := "ROBOT" if role == 0 else "HUMAN"
	inscription(Vector3(-4 if role == 0 else 4,2.7,-9),"FOR THE " + receiver + "\n" + "   ·   ".join(code),PALETTE[1-role],46)
	for i in 2:
		var x := -5 if i == 0 else 5
		thresholds.append(piece(BoxMesh.new(),Vector3(x,0.03,-26),Vector3(9.6,0.05,0.24),PALETTE[i],1.4))
	aid = piece(TorusMesh.new(),Vector3.ZERO,Vector3.ONE,PALETTE[1-role],2.0)
	aid.visible = false
	seam = piece(BoxMesh.new(),Vector3(0,0.56,-34.5),Vector3(0.2,1.12,17),INK)
	for i in 4:
		var sign_x := 1 if i%2 == 0 else -1
		var gate := piece(BoxMesh.new(),Vector3(5*sign_x,1.5,Passage.CROSS[i]),Vector3(10,3,0.25),INK)
		bars.append(gate)
		for j in 12:
			var stripe := piece(BoxMesh.new(),Vector3((j-5.5)/12,0,0.55),Vector3(0.003,0.89,0.04),PALETTE[i%2],0.45,gate)
			stripe.rotation.z = 0.035 if j%2 == 0 else -0.035
		var pad := piece(CylinderMesh.new(),point(Passage.PLATES[i],0.035),Vector3(2.9,0.04,2.9),PALETTE[i%2],1.0)
		pads.append(pad)
		var thread := piece(BoxMesh.new(),point(Passage.PLATES[i],0.08),Vector3(12,0.04,0.09),PALETTE[i%2],1.4)
		thread.position.x += 6*sign_x
		runes.append(inscription(Vector3(1.8*sign_x,2.1,Passage.CROSS[i]+0.18),str(i+1),PALETTE[i%2],72))
	shelter.albedo_color = Color("427870")
	shelter.emission_enabled = true
	shelter.emission = Color("b2ffdc")
	var length: float = Passage.TERRACE-Passage.DOORS[2]
	for side in [-1,1]:
		var edge := Vector3(side*Passage.RIB_HALF_WIDTH,.018,Passage.TERRACE-length*.5)
		piece(BoxMesh.new(),edge,Vector3(.065,.025,length),INK).material_override = shelter
	add_child(enemy)
	core = piece(SphereMesh.new(),Vector3.ZERO,Vector3.ONE*0.84,ALERT,2.3,enemy)
	for i in 9:
		var blade := piece(SphereMesh.new(),Vector3.ZERO,Vector3(0.26,1.35,0.36),Color("431d45"),0.25,enemy)
		blades.append(blade)
	burst = piece(TorusMesh.new(),Vector3.ZERO,Vector3.ONE,ALERT,1.6)
	for i in 4:
		piece(TorusMesh.new(),point(Passage.NESTS[i],0.04),Vector3(1.7,0.2,1.7),Color("9c657f"),0.8)

func _low_arch() -> void:
	add_child(canopy)
	canopy.position = Vector3(0,Passage.CLEARANCE,Passage.ARCH_Z)
	var depth := Passage.ARCH_DEPTH
	piece(BoxMesh.new(),Vector3(0,0.65,0),Vector3(6.45,1.3,depth),INK,0,canopy)
	for s in [-1,1]:
		piece(BoxMesh.new(),Vector3(0,0.09,s*(depth/2.0+0.01)),Vector3(6.45,0.08,0.05),PALETTE[1],2.3,canopy)
		piece(BoxMesh.new(),Vector3(s*3.16,2.5,Passage.ARCH_Z),Vector3(.32,5.1,depth+.3),INK)
		for j in 7:
			var z := (j-3)*.58
			piece(BoxMesh.new(),Vector3(s*3.0,0.48,Passage.ARCH_Z+z),Vector3(.035,.8,.065),PALETTE[1],1.8)
			piece(BoxMesh.new(),Vector3(s*(.23+.42*j),.73,depth/2.0+.03),Vector3(.14,.87,.16),Color("bb9157"),.3,canopy)
	for i in 2:
		var disc := piece(CylinderMesh.new(),point(Passage.LIFTS[i],.04),Vector3(2.6,.04,2.6),PALETTE[i],1.6)
		discs.append(disc)
	# Low guide lights make the far plate readable from the robot's eye height.
	for j in 7:
		piece(BoxMesh.new(),Vector3(1.35,.018,-16.4-j*.86),Vector3(.11,.028,.41),PALETTE[1],1.8)

func say(text: String, seconds := 8) -> void:
	line = text
	line_until = Time.get_ticks_msec()+seconds*1000

func question() -> Array:
	match data.stage:
		0: return [0,data.counts[0],data.counts[1]]
		1: return [1,data.lifted,data.opened]
		2: return [2,together,data.defeated,data.marked,data.health.has(0),data.epoch]
		_: return [3,data.victory]

func request_hint() -> void:
	if data.victory:
		return
	hint_state = question()
	hint = mini(hint+1,2)
	hint_until = Time.get_ticks_msec()+12500

func guidance() -> String:
	match data.stage:
		0:
			var other := 1-role
			var next := data.counts[other]
			var clue := "Ask for the next name. Your companion's inscription is for you."
			if next < 4:
				clue = "Tell %s to play %s next on their side." % [ROLES[other], Passage.NAMES[Passage.KEYS[other][next]]]
			return ["Whose name is above the inscription?", "Each of you can read the other's music.", clue][hint]
		1:
			if not data.lifted:
				return ["Look beneath the low arch.", "Only Robot fits through. The two discs work together.",
					"Human, stand on the near amber disc. Robot, go under to the far jade disc."][hint]
			var side := data.opened%2
			return ["Look where the bright thread crosses the divide.", "A disc on one side lowers a rib on the other.",
				"%s, step on the %s disc on the %s as you face the far gate." % [ROLES[side],
				["first","second"][int(data.opened/2.0)],["left","right"][side]]][hint]
		2:
			if data.rescue:
				return "The signals will return together. Your work here will hold."
			if data.health.has(0):
				return ["Look for a flickering ring.", "A close companion can restore a signal.",
					"%s, stand beside your companion and use Revive." % ROLES[1-data.health.find(0)]][hint]
			if not together and not data.countdown:
				return ["The rib continues beyond the bridge.", "She waits for both of you.",
					"Both walk past the start of the centre rib into the feeding vault."][hint]
			var where: String = ["near left","far right","far left","near right"][data.defeated]
			return ["Watch the visitor when one of you stands on the centre rib.",
				"One can shelter both on the rib while the other marks or dislodges.",
				"%s, approach the %s nest from the entrance and use %s. %s can brace the rib." % [
				ROLES[data.attacker()],where,"Dislodge" if data.marked else "Mark",ROLES[1-data.attacker()]]][hint]
		_:
			return ["Look beyond the last arch.", "She needs to hear both sets of footsteps.",
				"Walk together to the very end of the causeway."][hint]

func update(delta: float, players: PackedVector2Array) -> void:
	time += delta
	together = data.together(players)
	if hint_until and (Time.get_ticks_msec() >= hint_until or hint_state != question()):
		hint_until = 0
	if stage != data.stage:
		stage = data.stage
		hint = -1
		hint_until = 0
		say([
			"FLIGHT LOG   /   We were following a distress call. Then the ground drew breath.",
			"ROBOT   /   I can feel her breathing through the floor.",
			"BIOSCAN   /   Something is feeding here.",
			"ROBOT   /   Did you feel that too? She drew a breath, right under our feet."
		][stage])
	if data.lifted != arch_open:
		arch_open = data.lifted
		hint = -1
		hint_until = 0
		if arch_open and stage == 1 and not data.opened:
			say("HUMAN   /   It moved. All that weight, and we barely touched it.", 5)
	canopy.position.y = move_toward(canopy.position.y,4.3 if arch_open else Passage.CLEARANCE,delta*4.5)
	for i in 2:
		discs[i].material_override.emission_energy_multiplier = .16 if arch_open else (3.1 if players[i].distance_to(Passage.LIFTS[i]) < 1.32 else 1.0)
	if data.victory and not finale:
		finale = true
		say("ARCHIVE   /   Iri. I taught her to call my name when she was afraid. I never taught her when to stop.",14)
	for i in 3:
		gates[i].position.y = move_toward(gates[i].position.y,-2.0 if i < stage else 1.8,delta*6.0)
	for i in 4:
		runes[i].visible = i >= data.opened
		bars[i].position.y = move_toward(bars[i].position.y,-1.7 if i < data.opened else 1.5,delta*5.0)
		pads[i].material_override.emission_energy_multiplier = 2.0+sin(time*3) if i == data.opened else 0.12
		dial[i].position.y = 1.32+0.06*sin(i+time*2.0)
		var index: int = Passage.KEYS[role].find(i)
		dial[i].material_override.emission = Color.WHITE if index < data.counts[role] else PALETTE[role]
	for threshold in thresholds:
		threshold.visible = stage < 2
	aid.visible = data.health[1-role] == 0
	aid.position = point(players[1-role],0.09+0.035*sin(time*4))
	aid.scale = Vector3(1,0.2,1)*(1.35+0.3*sin(time*4))
	seam.visible = stage < 2
	enemy.visible = stage == 2
	burst.visible = enemy.visible and data.countdown > 0 and not data.sheltered(players)
	if enemy.visible:
		shelter.emission_energy_multiplier = 1.2 if data.sheltered(players) else .18
		enemy.position = point(Passage.NESTS[data.defeated],1.55+0.22*sin(time*3))
		core.material_override.emission = PALETTE[data.attacker()] if data.marked else ALERT
		for i in 9:
			var a := TAU*i/9+time*0.7
			var limb := blades[i]
			limb.position = Vector3(sin(a),cos(a),sin(a+time)*0.42)*(0.84+0.13*sin(5*time))
			limb.rotation.z = -a
		var u := clampf(1-data.countdown/130.0,0,1)
		burst.position = enemy.position.lerp(point(players[data.victim()],0.35),u)
		burst.scale = Vector3.ONE*(0.2+u*0.8)
	if data.counts[role] < last_count:
		say("The sequence broke. Listen to your companion and try again.",4)
	last_count = data.counts[role]

func caption() -> String:
	if Time.get_ticks_msec() < hint_until and hint_state == question() and not data.victory:
		return "HINT    /    " + guidance()
	if Time.get_ticks_msec() < line_until:
		return line
	return ""

func prompt(players: PackedVector2Array, key: String) -> String:
	var pos := players[role]
	match data.stage:
		0:
			if data.counts[role] == 4:
				return "Your phrase is complete. Help your companion finish theirs."
			var nearby := data.nearest_key(role,pos)
			var action := "[ %s ]   %s" % [key,Passage.NAMES[nearby]] if nearby >= 0 else "Read the inscription on your side"
			return "%s      ·      %d / 4" % [action,data.counts[role]]
		1:
			if not data.lifted:
				if pos.distance_to(Passage.LIFTS[role]) < 1.32:
					return "Rib braced   ·   Waiting for the other side"
				if pos.y > -10:
					return "Follow the causeway"
				return "Amber brace" if role == 0 else "Jade brace"
			if pos.y > -23:
				return "Follow the causeway"
			return "Ribs cleared   ·   %d / 4" % data.opened
		2:
			if data.rescue:
				return "Signal fading…"
			if data.health[role] == 0:
				return "Down    ·    Call your companion over"
			if data.health[1-role] == 0:
				return "Approach your companion    ·    [ %s ]  Revive" % key
			if not data.countdown and not data.together(players):
				return "Reach the next terrace together"
			var safe := data.sheltered(players)
			var pulse := "Pulse in %ds" % ceili(data.countdown/60.0)
			if safe:
				pulse = "Both sheltered"
			elif not data.countdown:
				pulse = "At rest"
			var action := "Dislodge" if data.marked else "Mark"
			if role == data.attacker():
				var close := pos.distance_to(Passage.NESTS[data.defeated]) <= Passage.REACH
				action = ("[ %s ]  " % key if close else "Approach to ") + action
			else:
				action = "%s can %s" % [ROLES[1-role],action.to_lower()]
			return "Vitality %d / 4     ·     %s     ·     %s" % [data.health[role],action,pulse]
		_:
			return "End of the first passage" if finale else "Approach the far edge together"
