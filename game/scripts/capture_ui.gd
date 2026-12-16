extends Node

func start(menu: Control) -> void:
	add_to_group("capture")
	_run(menu)

func _run(menu: Control) -> void:
	var dir := OS.get_environment("YARDFPV_SHOT_DIR")
	if dir.is_empty():
		dir = "/opt/cursor/artifacts"
	DirAccess.make_dir_recursive_absolute(dir)
	menu.show_page("home")
	await get_tree().create_timer(0.55).timeout
	if not await _save(dir.path_join("lainfpv-menu.png")):
		return
	Settings.set_value("game", "locale", "ru", false)
	menu.show_page("home")
	await get_tree().create_timer(0.55).timeout
	if not await _save(dir.path_join("lainfpv-menu-ru.png")):
		return
	Settings.set_value("game", "locale", "en", false)
	menu.show_page("drones")
	await get_tree().create_timer(0.45).timeout
	if not await _save(dir.path_join("lainfpv-drones.png")):
		return
	menu.show_page("settings")
	await get_tree().create_timer(0.45).timeout
	if not await _save(dir.path_join("lainfpv-settings-en.png")):
		return
	Settings.set_value("game", "locale", "ru", false)
	var panel := menu.get_node_or_null("SettingsPanel")
	if panel != null and panel.has_method("rebuild"):
		panel.rebuild()
	for _i in 4:
		await get_tree().process_frame
	if not await _save(dir.path_join("lainfpv-settings-ru.png")):
		return
	Settings.set_value("game", "locale", "en", false)
	var graphics := menu.get_node_or_null("SettingsPanel")
	if graphics != null:
		graphics._cat = "graphics"
		if graphics.has_method("rebuild"):
			graphics.rebuild()
	for _i in 6:
		await get_tree().process_frame
	if not await _save(dir.path_join("lainfpv-graphics.png")):
		return
	menu.call("_go_flight")

func start_maps(menu: Control) -> void:
	add_to_group("capture")
	var dir := OS.get_environment("YARDFPV_SHOT_DIR")
	if dir.is_empty():
		dir = "/opt/cursor/artifacts"
	DirAccess.make_dir_recursive_absolute(dir)
	menu.show_page("maps")
	for _i in 8:
		await get_tree().process_frame
	if not await _save(dir.path_join("lainfpv-maps.png")):
		return
	print("SHOTS DONE")
	get_tree().quit(0)

func _save(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.get_width() < 8:
		print("SHOTS FAIL empty ", path)
		get_tree().quit(1)
		return false
	var err: int = image.save_png(path)
	print("SHOT %s %s %dx%d" % [path, str(err), image.get_width(), image.get_height()])
	if err != OK:
		get_tree().quit(1)
		return false
	return true
