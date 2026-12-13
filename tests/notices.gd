extends SceneTree

func _initialize() -> void:
	var out := OS.get_environment("LEVIATHAN_OUT")
	if out.is_empty():
		out = "res://../dist"
	var notices := FileAccess.open(out.path_join("NOTICES.txt"), FileAccess.WRITE)
	if notices == null:
		quit(1)
		return
	notices.store_line("Leviathan uses the Godot Engine.\n")
	notices.store_line(Engine.get_license_text())
	for library in Engine.get_copyright_info():
		notices.store_line("\n" + library.name)
		for part in library.parts:
			for author in part.copyright:
				notices.store_line(author)
			notices.store_line(part.license)
	var licenses := Engine.get_license_info()
	for key in licenses:
		notices.store_line("\n" + key + "\n" + licenses[key])
	notices.close()
	quit()
