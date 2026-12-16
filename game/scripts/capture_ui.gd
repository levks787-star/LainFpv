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
	for _i in 6:
		await get_tree().process_frame
	if not await _save(dir.path_join("lainfpv-menu.png")):
		return
	menu.show_page("drones")
	for _i in 4:
		await get_tree().process_frame
	if not await _save(dir.path_join("lainfpv-drones.png")):
		return
	menu.show_page("settings")
	for _i in 4:
		await get_tree().process_frame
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
	menu.call("_go_flight")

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
