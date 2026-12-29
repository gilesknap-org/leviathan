extends SceneTree
# Test each costume through the actual gear loader and the original animation player.
func _init() -> void:
	_run.call_deferred()

func hit_trace(m: Variant) -> Array:
	var trace:=[]
	for clip in ["idle","walk","run","attack_a","attack_b","death_a","death_b"]:
		m.player.play(clip,0)
		for frame in 8:
			m.player.seek(m.length(clip)*frame/8.,true)
			for f in m._followers:
				m._place(f)
			for box in m.hitboxes:
				var shape: Shape3D=box.get_child(0).shape
				var size: Vector3=shape.size if shape is BoxShape3D else Vector3(shape.radius,shape.height if shape is CapsuleShape3D else 0.,0.)
				trace.append([clip,frame,box.part,box.multiplier,size,box.global_transform,box.collision_layer])
	return trace

func _run() -> void:
	await process_frame
	var looks: Script = load("res://enemies/creature_looks.gd")
	var living: Script = load("res://enemies/living_material.gd")
	var files := {}
	var seen := {}
	var textures := {}
	var total := 0
	var errors := 0
	var plain_hits:=[]
	for id in OS.get_cmdline_user_args():
		var actor: Node3D = looks.actor("host",id)
		root.add_child(actor)
		var player: AnimationPlayer = actor.find_children("*","AnimationPlayer",true,false)[0]
		var sk: Skeleton3D = actor.find_children("*","Skeleton3D",true,false)[0]
		var count := 0
		var parts := []
		for mesh: MeshInstance3D in sk.find_children("*","MeshInstance3D",true,false):
			parts.append(String(mesh.name))
			var mat:=mesh.get_active_material(0) as BaseMaterial3D
			if not mat or mesh.mesh.get_surface_count()!=1 or not mesh.skin:
				errors+=1
				continue
			for tex: Texture2D in [mat.albedo_texture,mat.roughness_texture,mat.normal_texture,mat.emission_texture]:
				if not tex:
					continue
				textures[tex.get_rid()]=tex
				if not tex.resource_path.begins_with("res://models/creatures/host_host_"):
					errors+=1
			count+=mesh.mesh.surface_get_array_index_len(0)/3
			files[mesh.mesh.resource_path.get_slice("::",0)]=true
			if mesh.name==&"body":
				seen[mesh.mesh.get_rid()]=mesh.mesh
			if not mesh.mesh.surface_get_format(0)&Mesh.ARRAY_FORMAT_COLOR:
				errors+=1
		parts.sort()
		if count>60000 or sk.get_bone_count()!=35 or parts!=["arm_hook","body","head"]:
			errors+=1
		for clip: String in ["lie","spawn","walk","run","attack_a","attack_b","death_a","death_b"]:
			player.play(clip,0,1.5 if clip=="spawn" else 1.)
			for phase: float in [.0,.42,.78,1.]:
				player.seek(phase*player.current_animation_length,true)
				player.advance(0.)
				if not sk.get_bone_global_pose(5).is_finite():
					errors+=1
		print("SHIFT ",id," triangles ",count," meshes ",parts)
		total+=1
		actor.free()
		# Exercise the runtime path separately from the static actor used above.
		var host: Variant = load("res://enemies/host.tscn").instantiate()
		host.model.look = looks.named(&"host",id)
		root.add_child(host)
		host.set_physics_process(false)
		var model: Variant = host.model
		var hits:=hit_trace(model)
		if id=="plain":
			plain_hits=hits
			print("REFERENCE hit records ",hits.size())
		elif not plain_hits.is_empty() and hits!=plain_hits:
			print("MISMATCHED hit records ",id)
			errors+=1
		for choice: String in ["8","plain",id]:
			model.receive_look(choice)
			var dressed: MeshInstance3D = model.skin_mesh("body")
			var material := dressed.get_active_material(0) as BaseMaterial3D
			if material and (not material.albedo_texture or not textures.has(material.albedo_texture.get_rid())):
				errors+=1
			var expected: String = "host.glb" if choice=="plain" else ("miner_"+choice+".glb")
			if not dressed.mesh.resource_path.get_slice("::",0).ends_with(expected):
				errors+=1
		# Detached pieces must be recognised by the wound reset even when
		# the close lamp variant has its own compiled shader.
		# Headless actors skip materials. Build the real shader surfaces
		# explicitly after the final switch so these checks also run in CI.
		if model._silent:
			model._own_light()
		if model.wounds.surfaces.size()!=2:
			errors+=1
		for paint: ShaderMaterial in model.wounds.surfaces:
			if not living.owns_shader(paint.shader):
				errors+=1
			if paint.resource_name=="host_body" and not paint.get_shader_parameter(&"twill"):
				errors+=1
		if not model.part_node(&"weak") or not model.part_node(&"head"):
			errors+=1
		for part: StringName in [&"arm_r", &"head"]:
			var piece: MeshInstance3D = model.skin_mesh(host.loose_parts[part])
			model.detach(part,Vector3.UP)
			if not piece or piece.visible or not model.skin_mesh("body").visible:
				errors+=1
			model.restore(part)
			if not piece.visible:
				errors+=1
		model.detach(&"arm_l",Vector3.UP)
		host.lost[&"arm_r"] = true
		if host._allowed(host._swing):
			errors+=1
		var doll: Variant = load("res://enemies/ragdoll.gd").start(model,load("res://core/hit.gd").new())
		if not doll or doll.get_child_count()==0:
			errors+=1
		else:
			await physics_frame
			doll.physical_bones_stop_simulation()
		host.free()
	await process_frame
	print("COSTUMES ",total," distinct bodies ",seen.size()," texture RIDs ",textures.size()," scenes ",files.size()," errors ",errors)
	await load("res://tests/tidy.gd").up(self)
	if seen.size()!=total or textures.size()!=7 or errors!=0:
		quit(1)
		return
	quit()
