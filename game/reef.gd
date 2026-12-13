extends Node3D

# The tide gardens grow in colonies. Each species shares a single indexed mesh
# across the islands. Vertex alpha stores the strength of its photophores.
var rng := RandomNumberGenerator.new()
var tool := SurfaceTool.new()
var cursor := 0
var beds := {}
var paint := ShaderMaterial.new()
var coral: Array[Mesh] = []
var basalt: Mesh
var grass: Mesh
var anemone: Mesh
var filigree := false

const LIVING := """
shader_type spatial;
render_mode cull_disabled;
varying float glow;
varying vec3 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	float tide = TIME * .94 + p.x * .9 + p.z * .72;
	float bend = smoothstep(0., 1.5, VERTEX.y);
	VERTEX.xz += bend * vec2(.062*sin(tide), .032*sin(1.6*tide + VERTEX.y));
	glow = COLOR.a * (1.0 + .48*sin(tide * 1.4 - p.y*3.));
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float band = 0.5+0.5*sin(p.y*28.+2.*sin(p.z*6.)+sin(p.x*8.));
	ALBEDO = c*(.86+.14*band);
	ROUGHNESS = .42+.26*band;
	EMISSION = c*(glow + .035);
	BACKLIGHT = c*.22;
}
"""

func _ready() -> void:
	rng.seed = 7295
	paint.shader = Shader.new()
	paint.shader.code = LIVING
	basalt = _rock()
	for hue in ["fa5939","dc3267","ed8755"]:
		_begin()
		_branch(Vector3.ZERO,0,.49,0,Color(hue))
		coral.append(tool.commit())
	grass = _ribbons()
	anemone = _bloom()
	# More intricate varieties are reserved for eye level at the landing.
	var placement_seed := rng.state
	filigree = true
	for hue in ["ff5737","f9604c"]:
		_begin()
		_branch(Vector3.ZERO,0,.49,0,Color(hue))
		coral.append(tool.commit())
	rng.state = placement_seed
	for side in [-1,1]:
		for j in 8:
			var edge := Vector3(side*rng.randf_range(8.85,9.25),rng.randf_range(-.69,-.13),6.4-j*2.55)
			_island(edge,1.0,side*-.98,j%2 == 1)
			if j == 3 or j == 5:
				# These tall fans grow between, never through, the buttresses.
				_place(coral[3 if j == 3 else 4],edge-Vector3.UP*.13,Vector3(1.48,2.18 if j == 3 else 1.89,1.37),-.39*side)
		_flush()
		for j in 4:
			var far := Vector3(side*(15.0+j*3.4),-.64,-14.0-j*2.4)
			_island(far,rng.randf_range(1.25,1.9),-.4*side)
		_flush()
	for j in 6:
		_island(Vector3(j*2.62-6.5,-.42,9.12),1.0,0)
	_flush()
	_sparkwings()

func _begin() -> void:
	tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	cursor = 0

func _ring(center: Vector3, axis: Vector3, width: float, color: Color, connect_last: bool, count := 5, flat := 1.0) -> void:
	var u := axis.cross(Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	for j in count:
		var a := j*TAU/count
		var normal := (u*cos(a)+v*sin(a)/flat).normalized()
		tool.set_color(color)
		tool.set_normal(normal)
		tool.add_vertex(center + width*(u*cos(a)+v*sin(a)*flat))
		if connect_last:
			var i := cursor+j
			var k := cursor+(j+1)%count
			for index in [i-count,i,k-count,k-count,i,k]:
				tool.add_index(index)
	cursor += count

func _rock() -> Mesh:
	_begin()
	var edge := PackedVector3Array()
	for i in 11:
		var a := TAU*i/11.0
		edge.append(Vector3(cos(a),0,sin(a))*rng.randf_range(.85,1.14))
	for layer in 5:
		var tint: Color = [Color("071326"),Color("0e2236"),Color("19384a"),Color("286466"),Color("2f7879")][layer]
		for i in 11:
			var p := edge[i]*float([.87,1,.94,.71,.001][layer])
			p.y = float([-1.0,-.33,-.12,-.04,0][layer])+sin(i*7.7+layer)*.034
			tool.set_color(Color(tint,0))
			tool.set_normal((edge[i]+Vector3.UP*float([0,.08,.5,1.9,10][layer])).normalized())
			tool.add_vertex(p)
			if layer:
				var k := (i+1)%11+cursor
				var n := cursor+i
				for idx in [n-11,k-11,n,k-11,k,n]:
					tool.add_index(idx)
		cursor += 11
	return tool.commit()

func _branch(base: Vector3, angle: float, length: float, depth: int, hue: Color) -> void:
	var direction := Vector3(sin(angle),cos(angle),rng.randf_range(-.26,.26)).normalized()
	var end := base+direction*length
	var stem := Color("40163b").lerp(hue,pow(depth/6.0,1.07))
	var tint := Color("40163b").lerp(hue,pow((depth+1)/6.0,1.07))
	stem.a = 0
	tint.a = .035*depth
	var width := .073*pow(.67,depth)
	_ring(base-direction*width*.42,direction,width,stem,false)
	_ring(base.lerp(end,.55)+Vector3.BACK*length*.073,direction,width*.81,tint,true)
	_ring(end,direction,width*.61,tint,true)
	if depth == 5:
		var cap := hue.lerp(Color("ffe094"),rng.randf_range(.13,.83))
		cap.a = rng.randf_range(.08,.54)
		_ring(end+direction*.018,direction,.022,cap,true)
		_ring(end+direction*.057,direction,.001,cap,true)
		if filigree:
			# Curled feeding arms around each bud, swept in the same current.
			for k in 6:
				var a := k*TAU/6.0
				var reach := Vector3(cos(a),.48,sin(a))
				var arm := (direction+reach).normalized()
				var arm_length := rng.randf_range(.057,.117)
				var start := end-direction*.04
				var mid := end+reach*arm_length*.53
				var tip := mid+arm*arm_length*.66
				_ring(start,arm,.005,tint,false,3)
				_ring(mid,arm,.009,tint,true,3)
				_ring(tip,arm,.004,cap,true,3)
				_ring(tip+direction*.021,direction,.001,cap,true,3)
		return
	var spread := rng.randf_range(.28,.62)
	for signum in [-1,1]:
		_branch(end,angle*.79+signum*spread,length*rng.randf_range(.68,.88),depth+1,hue)
	if depth in [1,3,4]:
		_branch(base.lerp(end,.42),angle+rng.randf_range(-.25,.25),length*.71,depth+1,hue)

func _ribbons() -> Mesh:
	_begin()
	for i in 13:
		var angle := i*2.4
		var reach := Vector3(sin(angle),0,cos(angle))*rng.randf_range(.35,1.04)
		var high := rng.randf_range(.42,1.48)
		var tip := Color("08acab").lerp(Color("80ffca"),rng.randf())
		for j in 9:
			var t := j/8.0
			var p := reach*(t*t+.05)+Vector3.UP*high*sin(t*1.83)
			var dir := (reach*(2*t)+Vector3.UP*high*1.83*cos(t*1.83)).normalized()
			var c := Color("091934").lerp(tip,pow(t,2.2))
			c.a = .31*pow(t,7.0)
			_ring(p,dir,.003+.081*sin(PI*t),c,j>0,4,.21)
	return tool.commit()

func _bloom() -> Mesh:
	_begin()
	for i in 26:
		var a := i*2.4
		var ray := Vector3(sin(a),0,cos(a))
		var reach := sqrt(i/26.0)
		var height := (1.0-.52*reach)*rng.randf_range(.83,1.17)
		var tint := Color("0d4d87").lerp(Color("7252e4"),reach)
		tint.a = .12
		for j in 7:
			var t := j/6.0
			var p := ray*(.055+t*t*.56*reach)+Vector3.UP*(height*t)
			var tangent := (ray*t*reach+Vector3.UP*height).normalized()
			var c := tint.lerp(Color("43f8fb",.55),pow(t,5.))
			_ring(p,tangent,.043-.032*t,c,j>0,4)
			if j==6:
				_ring(p+tangent*.036,tangent,.034,c,true,4)
				_ring(p+tangent*.082,tangent,.002,c,true,4)
	return tool.commit()

func _place(mesh: Mesh, at: Vector3, size: Vector3, yaw: float) -> void:
	if not beds.has(mesh):
		beds[mesh] = []
	beds[mesh].append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),at))

func _island(p: Vector3, scale_factor: float, facing: float, clear := true) -> void:
	_place(basalt,p,Vector3(1.67*scale_factor,2.34,1.61*scale_factor),rng.randf()*TAU)
	for i in 7:
		var a := i*2.4
		var pos := p+Vector3(cos(a)*1.18,-rng.randf_range(.28,.86),sin(a)*1.19)*scale_factor
		_place(basalt,pos,Vector3(.61,1.73,.68)*scale_factor,a)
		_place(grass,pos,Vector3.ONE*rng.randf_range(.46,1.04)*scale_factor,a)
	for i in (3 if clear else 0):
		var root := p+Vector3(rng.randf_range(-.52,.52),-.18,rng.randf_range(-.64,.64))
		var size := scale_factor*rng.randf_range(.69,1.53)/(1.+.29*i)
		if p.z < -10 and absf(p.x) < 16:
			size *= .33
		_place(coral[rng.randi_range(0,2)],root,Vector3(size,size*1.16,size),facing+rng.randf_range(-.72,.72))
	for i in 3:
		var a := i*2.4+facing
		var root := p+Vector3(cos(a)*.89,-.17,sin(a)*.89)
		_place(anemone,root,Vector3.ONE*rng.randf_range(.48,1.13),a)

func _flush() -> void:
	for mesh: Mesh in beds:
		var instances: Array = beds[mesh]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = instances.size()
		for i in instances.size():
			batch.set_instance_transform(i,instances[i])
		var cluster := MultiMeshInstance3D.new()
		cluster.multimesh = batch
		cluster.material_override = paint
		if mesh != basalt and mesh != grass:
			cluster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cluster)
	beds.clear()

# The small filter feeders resemble a moving constellation viewed from afar.
# Their wingbeats and orbits run entirely in the vertex shader.
func _sparkwings() -> void:
	var silk := ShaderMaterial.new()
	silk.shader = Shader.new()
	silk.shader.code = """
	shader_type spatial;
	render_mode unshaded, cull_disabled;
	varying vec3 color;
	void vertex() {
		float t = TIME + float(INSTANCE_ID)*3.89;
		float wing = abs(VERTEX.x);
		VERTEX.y += wing * sin(21.*t);
		VERTEX.x *= .68+.28*cos(42.*t);
		VERTEX += vec3(.55*sin(t*.91),.29*sin(1.8*t)+.25*cos(t),.32*cos(t*.76));
		color = mix(vec3(3.6,1.25,.14),vec3(.23,1.2,1.6),step(.032,wing))*(1.+.34*sin(t*5.));
	}
	void fragment() {
		ALBEDO = color;
	}
	"""
	_begin()
	for side in [-1,1]:
		for p: Vector3 in [Vector3(0,0,-.037),Vector3(.087*side,0,.035),Vector3(0,0,.026)]:
			tool.add_vertex(p)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = tool.commit()
	batch.instance_count = 124
	for i in batch.instance_count:
		var side := 1 if i%2 else -1
		var p := Vector3(side*rng.randf_range(7.56,9.74),rng.randf_range(.53,3.7),rng.randf_range(-10,5))
		batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU),p))
	var swarm := MultiMeshInstance3D.new()
	swarm.multimesh = batch
	swarm.extra_cull_margin = .65
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	swarm.material_override = silk
	add_child(swarm)
