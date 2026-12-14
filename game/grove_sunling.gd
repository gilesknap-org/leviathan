extends RefCounted

# Single continuous fin surfaces fold into a pair of trailing ribbons. UV.x
# is distance from the shoulder and UV.y is distance down a membrane.
var skin := SurfaceTool.new()
var count := 0

func point(p: Vector3, n: Vector3, color: Color, uv: Vector2, u: int, v: int, columns: int) -> void:
	skin.set_color(color)
	skin.set_uv(uv)
	skin.set_normal(n)
	skin.add_vertex(p)
	if u and v:
		for k in [-columns-1,-columns,0,-columns-1,0,-1]:
			skin.add_index(count+k)
	count += 1

func bead(p: Vector3, scale: Vector3, color: Color) -> void:
	for j in 7:
		var t := PI*(j/6.-.5)
		for i in 11:
			var a := TAU*i/10
			var n := Vector3(cos(a)*cos(t),sin(t),sin(a)*cos(t))
			point(p+scale*n,(n/scale).normalized(),color,Vector2.ZERO,i,j,11)

func build() -> ArrayMesh:
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var light := Color(1.,.86,.42,.08)
	for j in 23:
		var t := j/22.
		var w := .245*sqrt(1.-pow(2.*t-1.,2.))*(1.18-.83*t)
		for i in 21:
			var a := TAU*i/20
			var n := Vector3(cos(a),sin(a),t*2.-1.).normalized()
			var p := Vector3(cos(a)*w,sin(a)*w*.9+.05*sin(PI*t),t-.47)
			var flank := Color(.12,.046,.14).lerp(Color(1.,.69,.33,.48),smoothstep(-.29,.7,-sin(a)))
			point(p,n,flank,Vector2.ZERO,i,j,21)
	for side: float in [-1.,1.]:
		var eye := Vector3(side*.183,.082,-.25)
		bead(eye,Vector3.ONE*.062,light)
		bead(eye+Vector3(.021*side,0,-.018),Vector3.ONE*.055,Color(.01,.013,.042))
		bead(eye+Vector3(.048*side,.025,-.053),Vector3.ONE*.013,Color.WHITE)
		for j in 7:
			bead(Vector3(side*(.192-j*.014),.064,-.075+.074*j),Vector3.ONE*(.026-.002*j),light)
		for tail in [false,true]:
			for j in 15:
				var v := j/14.
				for i in 17:
					var u := i/16.
					var x := .073+.99*u*(1.-.15*v)
					var z := -.35+.71*v+.33*u*u+.16*u*v+.05*sin(v*PI*6.)*u
					var y := .11*sin(u*PI)+.04*sin(v*PI)
					if tail:
						z = .28+.98*u
						x = .032+.18*u*u+(v-.5)*(.048+.13*sin(PI*u))
						y = -.1*u+.034*sin(u*TAU)
					else:
						z -= .52*u*v
					var paint := Color(.94,.28,.063,.39).lerp(Color(.38,.028,.16,.7),v)
					if i == 16 or j == 0 or j == 14 or (i == 13 and j%3 == 1):
						paint = light
					point(Vector3(x*side,y,z),Vector3.UP,paint,Vector2(u,v),i,j,17)
	return skin.commit()
