extends SceneTree
# Test each costume through the actual gear loader and the original animation player.
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var looks: Script = load("res://enemies/creature_looks.gd")
	var files := {}
	var seen := {}
	var textures := {}
	var total := 0
	var errors := 0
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
				textures[tex.get_rid()]=tex.resource_path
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
	print("COSTUMES ",total," distinct bodies ",seen.size()," texture RIDs ",textures.size()," scenes ",files.size()," errors ",errors)
	if seen.size()!=total or textures.size()!=7 or errors!=0:
		quit(1)
		return
	quit()
