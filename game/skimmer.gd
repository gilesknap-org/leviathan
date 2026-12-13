extends Node3D

# A pair of pleated sails on each side of a spindle-shaped, air-breathing swimmer.
# Local -Z is the nose. All four membranes share one draw call.
var body := Node3D.new()
var school := MultiMesh.new()
var streamers := ShaderMaterial.new()
var phase := 0.0
var sail := ShaderMaterial.new()

func _ready() -> void:
	add_child(body)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("103348")
	skin.metallic = .34
	skin.roughness = .27
	skin.rim_enabled = true
	skin.rim = .83
	skin.rim_tint = .55
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color("ffc979")
	amber.emission_enabled = true
	amber.emission = Color("ffa348")
	amber.emission_energy_multiplier = 2.2
	var pearl := amber.duplicate() as StandardMaterial3D
	pearl.emission = Color("53ffed")
	pearl.albedo_color = pearl.emission
	var mesh := SphereMesh.new()
	mesh.radial_segments = 20
	mesh.rings = 10
	_part(mesh,Vector3.ZERO,Vector3(1.32,1.04,4.9),skin)
	_part(mesh,Vector3(0,-.16,-1.86),Vector3(1.05,.79,1.39),skin)
	for side: int in [-1,1]:
		for j in 6:
			var gill := Vector3(side*(.49+j*.03),-.09,-1.47+j*.21)
			_part(mesh,gill,Vector3(.092,.48,.098),pearl).rotation.x = .4
		_part(mesh,Vector3(.49*side,-.09,-1.76),Vector3(.23,.25,.43),amber)
		for i in 17:
			var t := i/16.0
			var z := lerpf(-1.47,2.22,t)
			var r := sqrt(1.-pow(z/2.47,2))
			_part(mesh,Vector3(side*.56*r,-.28*r,z),Vector3(.105,.09,.13)*r,pearl if i%4 else amber)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1,1]:
		for lobe in 2:
			var offset := (lobe + int(side>0)*2)*49*29
			for j in 29:
				var v := j/28.0
				for i in 49:
					var u := i/48.0
					var x := (.18+u*(6.7 if lobe==0 else 4.15))*side
					var edge := pow(1.-u,.62)
					var z := -2.11+2.85*u*u+v*edge*(3.1+2.65*u)
					if lobe:
						z = .78+3.9*u*u+v*edge*(1.56+1.6*u)
					var y := .23*sin(PI*v)*edge+.16*sin(u*PI*1.4)
					surface.set_uv(Vector2(u,v))
					surface.add_vertex(Vector3(x,y,z))
					if i and j:
						var k := offset+j*49+i
						for n: int in [k-50,k-1,k,k-50,k,k-49]:
							surface.add_index(n)
	var fins := MeshInstance3D.new()
	fins.mesh = surface.commit()
	fins.extra_cull_margin = 3
	sail.shader = preload("res://sails.gdshader")
	fins.material_override = sail
	body.add_child(fins)
	# Twin bundles of sensory filaments run out past the trailing edge.
	var threads := SurfaceTool.new()
	threads.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in 8:
		var offset := strand*130
		var side := -1 if strand%2 else 1
		var fan := .18+.13*floorf(strand*.5)
		for k in 65:
			var u := k/64.
			for edge in 2:
				var y := fan-.39 + (.054 if edge else -.054)*(1.-.87*u)
				var pos := Vector3(side*fan*(.39+u*2.),y,1.74+u*(7.3-fan*4.))
				threads.set_uv(Vector2(u,fan*side))
				threads.add_vertex(pos)
			if k:
				var n := offset+k*2
				for j: int in [n-2,n-1,n,n,n-1,n+1]:
					threads.add_index(j)
	var tail := MeshInstance3D.new()
	tail.mesh = threads.commit()
	tail.extra_cull_margin = 2.
	streamers.shader = Shader.new()
	streamers.shader.code = """
	shader_type spatial;
	render_mode unshaded, cull_disabled;
	uniform float beat;
	void vertex(){
		float a = beat-UV.x*6.+UV.y*3.;
		VERTEX.y += UV.x*(sin(a)*.73-.46);
		VERTEX.x += UV.x*cos(a)*.57;
	}
	void fragment(){
		float flash = pow(.5+.5*cos(33.*UV.x-beat*3.),10.);
		ALBEDO = mix(vec3(.018,.26,.31),vec3(.19,2.,1.6),flash);
	}"""
	tail.material_override = streamers
	body.add_child(tail)
	var followers := MultiMeshInstance3D.new()
	school.transform_format = MultiMesh.TRANSFORM_3D
	# A tiny forked tail and a darker back keep nearby followers legible.
	var fry := SurfaceTool.new()
	fry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose := Vector3(0,0,-.6)
	var fork := Vector3(0,0,.32)
	var spine := [Vector3(.21,0,-.1),Vector3(0,.28,-.1),Vector3(-.21,0,-.1),Vector3(0,-.18,-.1)]
	for j in 4:
		for v: Vector3 in [nose,spine[j],spine[(j+1)%4],fork,spine[(j+1)%4],spine[j]]:
			fry.set_color(Color("0b4a63") if v.y > .1 else Color("63e8d5"))
			fry.add_vertex(v)
	for v: Vector3 in [fork,Vector3(0,.34,.7),Vector3(0,0,.54),fork,Vector3(0,0,.54),Vector3(0,-.29,.64)]:
		fry.set_color(Color("ffce78"))
		fry.add_vertex(v)
	school.mesh = fry.commit()
	school.instance_count = 76
	followers.multimesh = school
	var scales := StandardMaterial3D.new()
	scales.vertex_color_use_as_albedo = true
	scales.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	scales.cull_mode = BaseMaterial3D.CULL_DISABLED
	followers.material_override = scales
	followers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(followers)
	advance(0)

func _part(mesh: Mesh, p: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = p
	part.scale = size
	part.material_override = mat
	body.add_child(part)
	return part

func advance(delta: float) -> void:
	phase = fmod(phase+delta,31.)
	var t := phase-6.
	var angle := t*TAU/31.
	body.position = Vector3(27*sin(angle),11.2+1.1*sin(3.*angle),-39+21*cos(angle))
	body.rotation = Vector3(.14*cos(.65*t),-PI/2+angle,-.6+.21*sin(5.*angle))
	sail.set_shader_parameter("beat",phase*TAU*9./31.)
	streamers.set_shader_parameter("beat",phase*TAU*9./31.)
	for i in school.instance_count:
		var f := float(i)
		var a := angle-.26+.28*sin(41.7*f)
		var v := Vector3(27*sin(a),10.9+sin(f*3.)*.82,-39+21*cos(a))
		var scatter := smoothstep(0.,1.,1.-v.distance_to(body.position)/8.)
		v.y += (1. if i%2 else -1.)*(.47+scatter*2.35)+.39*sin(2.*phase+f)
		v.z += sin(f*4.3)*1.85
		var axes := Basis(Vector3.UP,-PI/2+a).scaled_local(Vector3(.28,.36,.55)*(.8+.32*sin(f)))
		school.set_instance_transform(i,Transform3D(axes,v))
