extends Node3D

const Art = preload("res://passage_art.gd")
const Journey = preload("res://passage_journey.gd")
var charm: MeshInstance3D
var fins: Array[Node3D] = []
var tails: Array[Node3D] = []
var design := Journey.NONE

# One pattern for the two cutting frames, the travelling light and its return.
static func cut(art: Art, parent: Node3D, pick: int) -> MeshInstance3D:
	var glow: Material = art.light[pick-1]
	if pick == Journey.MOON:
		for i in 35:
			var u := i/34.
			var a := lerpf(1.02,TAU-1.02,u)
			var r := .41+.11*absf(cos(PI*u))
			var w := .02+.28*sin(PI*u)
			var radial := Vector3(cos(a),sin(a),0)
			art.stamp(art.bud,glow,radial*r,Vector3(w,.14,.15),Basis(Vector3.BACK,a))
			if i%3 == 0:
				art.stamp(art.bud,art.pearl,radial*r+Vector3.BACK*.073,Vector3.ONE*.035)
	else:
		for i in 8:
			var rot := Basis(Vector3.BACK,i*PI/4.)
			var tip := rot.y*(.57 if i%2 == 0 else .39)
			art.stamp(art.bud,glow,tip*.48,Vector3(.15,tip.length(),.14),rot)
			art.stamp(art.bud,art.pearl,tip,Vector3.ONE*.047)
		art.stamp(art.bud,art.pearl,Vector3.ZERO,Vector3.ONE*.25)
	art.hoop(art.brass,Vector3.ZERO,.66,.037)
	art.hoop(art.hairline,Vector3.ZERO,.61,.009)
	for i in 24:
		var rot := Basis(Vector3.BACK,TAU*i/24.)
		art.stamp(art.bud,art.ivory,rot.y*.66,Vector3(.027,.08,.083),rot)
	return art.cast(Vector3.ZERO,parent)

# A pair of pleated membranes. The ribs share the waves at the leading
# edge while the long points at the back lift a little later.
func membrane() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 33:
		var u := i/32.
		var scallop := sin(PI*u*8.)
		var front := Vector3(1.85*u,.36*sin(PI*u),.1-.94*u*u)
		var back := Vector3(1.85*u,.16*sin(PI*u)-.13,-1.36+.52*u+.22*scallop*scallop)
		for j in 9:
			var v := j/8.
			tool.set_uv(Vector2(u,v))
			tool.add_vertex(front.lerp(back,v)+Vector3.UP*(.11*sin(PI*v)+.05*scallop*scallop*v))
			if i and j:
				var k := i*9+j
				for n in [k-10,k-1,k,k,k-9,k-10]:
					tool.add_index(n)
	tool.generate_normals()
	var fin := MeshInstance3D.new()
	fin.mesh = tool.commit()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
	shader_type spatial;
	render_mode cull_disabled;
	void vertex(){
		VERTEX.y+=UV.x*.29*sin(TIME*2.7-UV.x*3.-UV.y*2.);
	}
	void fragment(){
		float vein=pow(abs(cos(UV.x*25.133)),24.);
		float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
		vec3 glass=mix(vec3(.005,.08,.18),vec3(.04,.76,.65),UV.x);
		glass=mix(glass,vec3(1.,.26,.12),smoothstep(.45,.94,UV.y));
		ALBEDO=glass;
		EMISSION=glass*(.38+rim)+vec3(.84,.67,.32)*(vein*.56+step(.953,UV.y));
	}
	"""
	fin.material_override = mat
	return fin

func build(pick := Journey.NONE) -> void:
	var art := Art.new()
	add_child(art)
	art.bud.radial_segments = 16
	art.bud.rings = 8
	var shell := art.finish(Color("cf5041"),.25,.16)
	var dark := art.finish(Color("061728"),.4)
	art.stamp(art.bud,art.oxide,Vector3(0,.09,-.32),Vector3(1.46,.88,2.35))
	art.stamp(art.bud,art.ivory,Vector3(0,-.09,.1),Vector3(1.36,.74,1.59))
	art.stamp(art.bud,shell,Vector3(0,.22,.21),Vector3(1.35,.61,1.36))
	for i in 7:
		art.stamp(art.bud,art.light[i%2],Vector3(0,.52-.012*i*i,.34-.22*i),Vector3(.1,.09,.13))
	art.cast(Vector3.ZERO)
	for side: int in [-1,1]:
		var eye := Vector3(side*.42,.055,.68)
		for item in [[art.brass,0.,.43],[dark,.058,.35],[art.light[1],.135,.205],[dark,.17,.13]]:
			art.stamp(art.bud,item[0],eye+Vector3.BACK*item[1],Vector3.ONE*item[2])
		art.stamp(art.bud,art.pearl,eye+Vector3(-.043,.048,.236),Vector3.ONE*.052)
		for k in 3:
			art.stamp(art.bud,art.pearl,Vector3(side*(.15+k*.082),.34+.056*k,.813-.054*k),Vector3.ONE*.06)
		art.cast(Vector3.ZERO)
		var fin := membrane()
		fin.position = Vector3(.48*side,.03,.34)
		fin.scale.x = side
		add_child(fin)
		fins.append(fin)
		for j in 3:
			var p := Vector3(side*(.18+j*.14),-.18,-.53)
			var tip := Vector3(side*(.62+j*.42),-1.88+.38*j,-1.64)
			art.bar(art.brass,p,tip,.026,.023)
			art.stamp(art.bud,art.light[j%2],tip,Vector3(.078,.32,.085))
		tails.append(art.cast(Vector3.ZERO))
	if pick:
		carry(pick)

func carry(pick: int) -> void:
	design = pick
	var art := Art.new()
	add_child(art)
	art.bud.radial_segments = 12
	art.bud.rings = 6
	art.bar(art.brass,Vector3.DOWN*.29,Vector3.DOWN*.79,.034,.034)
	art.cast(Vector3.ZERO)
	charm = cut(art,self,pick)
	charm.position.y = -1.41
	var lamp := OmniLight3D.new()
	lamp.light_color = art.PALETTE[pick-1]
	lamp.light_energy = 1.2
	lamp.omni_range = 4.
	charm.add_child(lamp)

func swim(t: float) -> void:
	for i in 2:
		fins[i].rotation.z = (2*i-1)*.38*sin(t*2.7)
		tails[i].rotation.x = .19*sin(t*2.7-.85)
	if charm:
		charm.rotation.y = .33*sin(t*1.72)
	rotation.z = .08*sin(t*1.43)
