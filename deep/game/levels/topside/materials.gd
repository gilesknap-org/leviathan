extends SceneTree
# Writes this level's scanned rock in its own warm colours: run.sh headless --script res://levels/topside/materials.gd

const HERE := "res://levels/topside/materials/"

func _init() -> void:
	DirAccess.make_dir_absolute(HERE)
	_save("scan_coast", "scan_coastal_cliff_02", {tint = "dcd0b8", colour = 0.8, brightness = 1.9})
	_save("scan_layers", "scan_namaqualand_cliff_01", {tint = "dcd0b8", colour = 0.45, brightness = 1.35})
	_save("scan_block", "scan_boulder_e", {tint = "d8d0c0", colour = 0.35, brightness = 1.25})
	_save("scan_shelf", "scan_boulder_e", {tint = "cfc6b2", colour = 0.45, brightness = 1.15})
	_save("scan_grit", "scan_boulder_d", {tint = "cfc6b4", colour = 0.4, brightness = 1.3})
	quit()

func _save(id: String, scan: String, over: Dictionary) -> void:
	var err := ResourceSaver.save(WorldMaterials.scan(scan, over), HERE + id + ".tres")
	if err:
		push_error("%s: %d" % [id, err])
