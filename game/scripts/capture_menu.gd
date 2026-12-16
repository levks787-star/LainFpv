extends Node

func start_audio(menu: Node) -> void:
	await _frames(8)
	menu.call("show_page", "settings")
	await _frames(3)
	var panel := menu.get_node_or_null("SettingsPanel")
	if panel == null:
		_fail("audio settings")
		return
	panel.set("_cat", "audio")
	panel.call("rebuild")
	await _frames(8)
	DirAccess.make_dir_recursive_absolute("/tmp/lainfpv-sound")
	if not await _save("/tmp/lainfpv-sound/audio-settings.png"):
		return
	print("AUDIO SHOT DONE")
	get_tree().quit(0)

func start(host) -> void:
	if host.get("drone") != null:
		_pause(host)
		return
	_menus(host)

func _menus(menu: Node) -> void:
	var dir := "/tmp/lainfpv-menu"
	DirAccess.make_dir_recursive_absolute(dir)
	await _frames(16)
	menu.call("show_page", "home")
	await _frames(8)
	if not await _save(dir.path_join("main.png")):
		return
	menu.call("show_page", "settings")
	await _frames(3)
	var panel := menu.get_node_or_null("SettingsPanel")
	if panel == null:
		_fail("settings")
		return
	panel.set("_cat", "graphics")
	panel.call("rebuild")
	await _frames(6)
	if not await _save(dir.path_join("settings-graphics.png")):
		return
	menu.call("show_page", "drones")
	await _frames(6)
	if not await _save(dir.path_join("drones.png")):
		return
	menu.call("_go_flight")

func _pause(sim: Node) -> void:
	var dir := "/tmp/lainfpv-menu"
	DirAccess.make_dir_recursive_absolute(dir)
	var ui := sim.get_node_or_null("../UI") as CanvasLayer
	if ui != null:
		ui.visible = false
	await _frames(10)
	var pause := sim.find_child("PauseMenu", true, false)
	if pause == null or not pause.has_method("open"):
		_fail("pause")
		return
	pause.call("open", false)
	await _frames(6)
	if not await _save(dir.path_join("pause.png")):
		return
	print("MENU SHOTS DONE")
	get_tree().quit(0)

func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame

func _save(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.get_width() < 8:
		_fail("empty " + path)
		return false
	var err: int = image.save_png(path)
	print("SHOT %s %s %dx%d" % [path, str(err), image.get_width(), image.get_height()])
	if err != OK:
		_fail("save " + path)
		return false
	return true

func _fail(message: String) -> void:
	print("MENU SHOTS FAIL: ", message)
	get_tree().quit(1)
