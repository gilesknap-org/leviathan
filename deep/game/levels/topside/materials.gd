extends SceneTree
# Writes this level's scanned rock in its own warm colours: run.sh headless --script res://levels/topside/materials.gd

const HERE := "res://levels/topside/materials/"

func _init() -> void:
	DirAccess.make_dir_absolute(HERE)
	_save("scan_coast", "scan_coastal_cliff_02", {tint = "f0c896", colour = 0.75, brightness = 1.25})
	_save("scan_layers", "scan_namaqualand_cliff_01", {tint = "ecc292", colour = 0.55, brightness = 1.2})
	_save("scan_blocks", "scan_namaqualand_cliff_02", {tint = "ecc292", colour = 0.55, brightness = 1.2})
	quit()

func _save(id: String, scan: String, over: Dictionary) -> void:
	var err := ResourceSaver.save(WorldMaterials.scan(scan, over), HERE + id + ".tres")
	if err:
		push_error("%s: %d" % [id, err])
