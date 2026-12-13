extends Node3D

# A downy, night-fishing bird. Its broken crown plume and shortened right
# primaries distinguish it from the school even at the top of the shaft.
var head := Node3D.new()
var eyes: Array[Node3D] = []
var wings: Array[Node3D] = []
var down: Array[Node3D] = []
var sphere := SphereMesh.new()
var ink := coat("10132a")
var mantle := coat("255065")
var face := coat("ffce93")
var chest := coat("db6c49")
var pearl := coat("9dffef",1.85)
var iris := coat("ff9833",1.25)
var dark := coat("07081b")
var wrap := 0.

func coat(tint: String, light := .12) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.roughness = .48
	mat.rim_enabled = true
	mat.rim = .75
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = light
	return mat

func oval(parent: Node3D, material: Material, p: Vector3, size: Vector3, tilt := 0.) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = sphere
	obj.material_override = material
	obj.position = p
	obj.scale = size
	obj.rotation.z = tilt
	parent.add_child(obj)
	return obj

func build() -> void:
	sphere.radial_segments = 20
	sphere.rings = 12
	dark.roughness = .17
	add_child(head)
	head.position = Vector3(0,.34,.11)
	oval(self,mantle,Vector3(0,-.1,-.09),Vector3(1.19,1.34,1.29))
	oval(self,chest,Vector3(0,-.16,.21),Vector3(1.07,1.15,.91))
	oval(head,ink,Vector3.ZERO,Vector3(1.45,1.18,1.23))
	for j in 4:
		for k in 5-j:
			var x := (k-2+j*.5)*.155
			oval(self,face,Vector3(x,-.12-j*.116,.643-.78*x*x-j*j*.009),Vector3(.125,.21,.053),x)
	for s: int in [-1,1]:
		oval(head,face,Vector3(.29*s,-.05,.32),Vector3(.74,.82,.68),-.38*s)
		oval(head,mantle,Vector3(.49*s,.36,0),Vector3(.32,.8,.29),-.69*s)
		var tip := Vector3(.76*s,.67,0)
		oval(head,iris,tip,Vector3(.13,.4,.135),(-1.45 if s < 0 else -.74)*s)
		var eye := Node3D.new()
		head.add_child(eye)
		eyes.append(eye)
		eye.position = Vector3(.303*s,.023,.62)
		oval(eye,ink,Vector3.ZERO,Vector3(.48,.5,.19))
		oval(eye,iris,Vector3(0,0,.04),Vector3(.397,.41,.195))
		oval(eye,dark,Vector3(-s*.02,0,.083),Vector3(.298,.355,.163))
		oval(eye,pearl,Vector3(-.061,.078,.155),Vector3.ONE*.079)
		oval(eye,face,Vector3(.058,-.074,.158),Vector3.ONE*.03)
		for j in 3:
			oval(head,pearl,Vector3(s*(.36+j*.093),-.235+j*.045,.612-.04*j),Vector3(.051,.091,.052),-.45*s)
			oval(self,iris,Vector3(s*(.18+j*.09),-.702,.2),Vector3(.097,.127,.35))
		var joint := Node3D.new()
		wings.append(joint)
		add_child(joint)
		joint.position = Vector3(s*.47,.045,0)
		for j in 9:
			var length := (2.05-.112*j) if s < 0 else (1.39-.074*j)
			var feather := oval(joint,ink if j%2 else mantle,Vector3(s*length*.48,0,.32-.136*j),
				Vector3(length,.172,.324),s*(.27-.064*j))
			feather.position.y = length*.48*sin(.27-.064*j)
			down.append(feather)
			oval(feather,pearl if j%3 == 0 else iris,Vector3(s*.36,.11,.23),Vector3(.15,.76,.52))
			oval(joint,chest,Vector3(s*.25,.125,.28-.115*j),Vector3(.81,.238,.26),s*(.29-.08*j))
	var bill := oval(head,iris,Vector3(0,-.171,.666),Vector3(.235,.145,.38))
	bill.rotation.x = .32
	oval(head,ink,Vector3(0,-.236,.691),Vector3(.17,.091,.236)).rotation.x = .4

func pose(t: float, delta: float, visitor: Vector3, shelter: bool, lift: float) -> void:
	wrap = move_toward(wrap,float(shelter),delta*1.7)
	var blink := smoothstep(.972,1.,cos(t*1.81))
	for eye in eyes:
		eye.scale.y = maxf(.045,1.-blink-.79*wrap)
	head.rotation.y = clampf(atan2(visitor.x,maxf(.1,visitor.z)),-.82,.82)*(1.-lift)
	head.rotation.z = .13*sin(t*1.6)+.26*wrap
	head.rotation.x = .11*sin(t*2.35)+.3*wrap
	head.position.y = .34+.022*sin(3.*t)-.14*wrap
	for i in 2:
		var s := i*2-1
		var hug := wrap if i == 0 else 0.
		wings[i].rotation.z = s*lerpf(-.73+.11*sin(3.*t)+.8*hug,.82*sin(t*7.),lift)
		wings[i].rotation.y = s*lerpf(1.-1.83*hug,.1,lift)
	for j in 9:
		down[j].rotation.y = wrap*(.1+.115*j)
