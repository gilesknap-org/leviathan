extends RefCounted

# An indexed grid for the cut bronze, hull strakes and sailcloth. Adjacent
# rows share their normals, with hard seams between separate reliefs.
var surface := SurfaceTool.new()
var count := 0

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func put(p: Vector3, i: int, j: int, width: int, uv := Vector2.ZERO) -> void:
	surface.set_uv(uv)
	surface.add_vertex(p)
	if i and j:
		for k in [-width-1,-1,-width,-1,0,-width]:
			surface.add_index(count+k)
	count += 1

func mesh() -> ArrayMesh:
	surface.generate_normals()
	return surface.commit()

# Two strands of the same carving meet at a cusp. A convex, fluted
# cross-section catches strips of light as the tide clock rotates.
func carving(points: PackedVector3Array, width: float, depth: float) -> void:
	for j in points.size():
		var t := float(j)/(points.size()-1)
		var tangent := points[maxi(0,j-1)].direction_to(points[mini(j+1,points.size()-1)])
		var across := tangent.cross(Vector3.BACK).normalized()
		for i in 9:
			var u := (i-4.)*.25
			var flare := .42+.58*sin(t*PI)
			var z := (1.-u*u)*(.81+.19*cos(u*TAU))*depth
			put(points[j]+across*width*u*flare+Vector3.BACK*z,i,j,9)

static func tracery() -> ArrayMesh:
	var panel := new()
	for i in 18:
		var frame := Basis(Vector3.BACK,i*TAU/18.)
		for side: int in [-1,1]:
			var arch := PackedVector3Array()
			var crest := PackedVector3Array()
			for j in 29:
				var t := j/28.
				var bulge := sin(PI*t)
				var x := side*.55*bulge*(.47+t)
				arch.append(frame*Vector3(x,1.89+2.36*t,.028+.09*bulge))
				var b := frame.rotated(Vector3.BACK,PI/18.)
				crest.append(b*Vector3(side*.48*bulge,3.94+.81*t,.09))
			panel.carving(arch,.082,.087)
			panel.carving(crest,.071,.076)
	return panel.mesh()

static func ribs() -> ArrayMesh:
	var ribs := new()
	for side: int in [-1,1]:
		for j in 7:
			var line := PackedVector3Array()
			for i in 55:
				var t := i/54.
				var a := .015+t*1.54
				var r := 5.28+.43*j+.21*sin(8.*a)
				line.append(Vector3(side*r*cos(a),(.91+.013*j)*r*sin(a),.16*sin(t*PI)))
			ribs.carving(line,.147,.22)
		for j in 9:
			var scroll := PackedVector3Array()
			for i in 37:
				var t := i/36.
				var a := TAU*t*1.17
				var r := .97-.89*t
				var b := Basis(Vector3.BACK,side*(.1+j*.165))
				scroll.append(b*Vector3(side*(6.29+r*cos(a)),r*sin(a),.19))
			ribs.carving(scroll,.054,.059)
	return ribs.mesh()

static func hull(rail: bool) -> ArrayMesh:
	var shell := new()
	for side: int in [-1,1]:
		for j in 41:
			var u := j/20.-1.
			var breadth := .285*(1.-u*u)
			var rise := .086*u*u
			for i in 9:
				var t := i/8.
				var y := .036+.34*t+rise*(1.7-.74*t)
				var z := breadth*sqrt(t)*(.97+.05*cos(PI*t*8.))
				if rail:
					y = .38+rise+.028*sin(t*TAU)
					z = breadth+.023*cos(t*TAU)
				shell.put(Vector3(.81*u,y,side*z),i,j,9,Vector2(u,t))
	return shell.mesh()

static func canvas() -> ArrayMesh:
	var cloth := new()
	for j in 25:
		var t := j/24.
		for i in 17:
			var u := i/16.
			var x := (.014+.59*u)*(1.-t*.991)
			var y := .444+.704*t+.032*u*(1.-t)
			var z := sin(PI*u)*(.045+.151*sin(PI*t))*(1.-t)
			z += .018*sin(t*TAU*3.)*sin(u*PI)*(1.-t)
			cloth.put(Vector3(x,y,z),i,j,17,Vector2(u,t))
	return cloth.mesh()

static func swimmer() -> ArrayMesh:
	var fish := new()
	for j in 33:
		var t := j/32.
		var r := sqrt(1.-pow(2.*t-1.,2.))*(.32-.29*t)
		for i in 25:
			var a := i*TAU/24.
			var y := r*sin(a)+.036*sin(PI*t*2.)
			fish.put(Vector3(.56-1.09*t,y,r*.83*cos(a)),i,j,25,Vector2(t,a))
	for side: int in [-1,1]:
		for fluke in [true,false]:
			for j in 13:
				var t := j/12.
				for i in 9:
					var u := i/8.
					var p := Vector3(.21-.46*t-.19*u*(1.-t),-.031-.18*t,side*(.08+.32*t))
					if fluke:
						p = Vector3(-.38-.46*t-.22*u*(1.-t),side*(.036+.29*t),.032*sin(t*PI))
					fish.put(p,i,j,9,Vector2(1.+t,u))
	return fish.mesh()
