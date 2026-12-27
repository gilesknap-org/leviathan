class_name EngineStill
# What moves, by its own shader, by turning or by beating, has every lamp it stands in draw all its shadows again, in every picture. The trunk,
# the shell, the drill and the heart are big enough for their shadow to be missed, so a copy that keeps still throws it for them.

## [param on] is what the copy goes with, if not with the thing itself; [param wears] what it is made of, if there are holes in it.
static func stand_in(own: MeshInstance3D, on: Node3D = own, wears: Material = null) -> void:
	var twin := MeshInstance3D.new()
	twin.name = "Still"
	twin.mesh = own.mesh
	if not wears:
		# The far side of it, or the lit side would lie in its own shadow wherever it swells and sinks
		wears = StandardMaterial3D.new()
		(wears as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_FRONT
	for i in own.mesh.get_surface_count():
		var own_skin := own.get_active_material(i) as BaseMaterial3D
		# What one sees through throws none
		twin.set_surface_override_material(i, own_skin if own_skin and own_skin.transparency else wears)
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	twin.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	own.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(twin)
	twin.global_transform = own.global_transform

## It withers, or there is a hole in it: from now on it throws its own.
static func let_go(own: MeshInstance3D) -> void:
	var twin := own.get_node_or_null(^"Still") as MeshInstance3D
	if twin:
		# What it wears must outlive it
		var _wears := twin.get_surface_override_material(0)
		twin.free()
		own.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
