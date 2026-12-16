extends Node

func start_menu(menu: Node) -> void:
	await _frames(8)
	menu.call("show_page", "settings")
	await _frames(3)
	var panel := menu.get_node_or_null("SettingsPanel")
	if panel == null:
		_fail("trail settings")
		return
	panel.set("_cat", "osd")
	panel.call("rebuild")
	await _frames(8)
	DirAccess.make_dir_recursive_absolute("/tmp/lainfpv-trail")
	if not await _save("/tmp/lainfpv-trail/osd.png"):
		return
	print("TRAIL MENU DONE")
	get_tree().quit(0)

func start_flight(sim: Node) -> void:
	await _frames(210)
	var drone := sim.get("drone") as Node3D
	if drone == null:
		_fail("trail drone")
		return
	var fpv := drone.get_node_or_null("FpvMount/FpvCamera") as Camera3D
	var chase := drone.get_node_or_null("ChaseCamera") as Camera3D
	if fpv != null:
		fpv.current = false
	if chase != null:
		chase.current = true
	await _frames(6)
	if not await _save("/tmp/lainfpv-trail/trail.png"):
		return
	print("TRAIL SHOT DONE")
	get_tree().quit(0)

func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame

func _save(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.get_width() < 16:
		print("SHOT FAIL ", path)
		get_tree().quit(1)
		return false
	var err := image.save_png(path)
	if err != OK:
		print("SHOT FAIL ", path, " ", err)
		get_tree().quit(1)
		return false
	print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
	return true

func _fail(why: String) -> void:
	print("TRAIL SHOT FAIL ", why)
	get_tree().quit(1)
