extends Node3D

var gimbals: Array[MeshInstance3D] = []
var orbs: Array[MeshInstance3D] = []
var sounders: Array[AudioStreamPlayer3D] = []
var palette := [Color("ffb058"), Color("43f4db")]
var time := 0.0

func build(pads: Array) -> void:
	for i in 2:
		var pos := Vector3(pads[i].x, 0, pads[i].y)
		var body := CylinderMesh.new()
		body.top_radius = 0.18
		body.bottom_radius = 0.36
		body.height = 0.94
		piece(body, pos + Vector3.UP * 0.47, Color("103d44"))
		for height in [0.06, 0.93]:
			var ring := CylinderMesh.new()
			ring.height = 0.045
			ring.top_radius = 0.4 if height < 0.1 else 0.24
			ring.bottom_radius = ring.top_radius
			piece(ring, pos + Vector3.UP * height, palette[i], 1.6)
		var torus := TorusMesh.new()
		torus.inner_radius = 0.57
		torus.outer_radius = 0.63
		var halo := piece(torus, pos + Vector3.UP * 1.45, Color("dfb775"))
		halo.rotation.x = PI/2
		var inner := TorusMesh.new()
		inner.inner_radius = .416
		inner.outer_radius = .442
		var gimbal := piece(inner, halo.position, palette[i], .86)
		gimbals.append(gimbal)
		# Fluted bronze casing and an inlaid compass around each resonator.
		for n in 12:
			var angle := n * TAU / 12
			var outward := Vector3(sin(angle),0,cos(angle))
			var flute := piece(BoxMesh.new(),pos+outward*.275+Vector3.UP*.49,Color("d6ad76"))
			flute.scale = Vector3(.044,.82,.041)
			flute.rotation = Vector3(-.19,angle,0)
			var tick := piece(BoxMesh.new(),pos+outward*.89+Vector3.UP*.008,palette[i],.9)
			tick.scale = Vector3(.034,.012,.22 if n%3 == 0 else .09)
			tick.rotation.y = angle
		var rim := TorusMesh.new()
		rim.inner_radius = .73
		rim.outer_radius = .77
		piece(rim,pos+Vector3.UP*.012,Color("e1b371"))
		var light := OmniLight3D.new()
		add_child(light)
		light.position = pos + Vector3.UP*.93
		light.light_color = palette[i]
		light.light_energy = 1.3
		light.omni_range = 2.25
		var orb := piece(SphereMesh.new(), pos + Vector3.UP * 1.45, palette[i], 2.0)
		orb.scale = Vector3.ONE * 0.34
		orbs.append(orb)
		var audio := AudioStreamPlayer3D.new()
		add_child(audio)
		audio.position = orb.position
		audio.stream = tone(330.0 if i == 0 else 495.0)
		audio.unit_size = 5.0
		sounders.append(audio)

func piece(mesh: Mesh, pos: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.6
	mat.roughness = .31
	mat.emission_enabled = glow > 0
	mat.emission = color
	mat.emission_energy_multiplier = glow
	part.material_override = mat
	part.position = pos
	add_child(part)
	return part

func tone(hz: float) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 24000
	var samples := PackedByteArray()
	samples.resize(96000)
	for i in 48000:
		var t := i / 24000.0
		var a := TAU * hz * t
		var envelope := minf(t * 100, 1) * exp(-3 * t)
		samples.encode_s16(i*2, int((sin(a) + 0.3*sin(2.01*a) + 0.1*sin(4*a))*envelope*16000))
	clip.data = samples
	return clip

func ring(i: int) -> void:
	sounders[i].play()

func update(delta: float, tuned: int) -> void:
	time += delta
	for i in 2:
		var active := tuned & (1 << i)
		gimbals[i].rotation = Vector3(1.06+.42*sin(time+i),time*.65+i,0)
		orbs[i].position.y = 1.45 + 0.06 * sin(time*2 + i*PI)
		orbs[i].scale = Vector3.ONE * (0.49 if active else 0.31)
		orbs[i].material_override.emission = Color.WHITE if active else palette[i]
