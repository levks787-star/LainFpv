extends Node

func start(sim) -> void:
	_run(sim)

func _run(sim) -> void:
	var dir := OS.get_environment("YARDFPV_SHOT_DIR")
	if dir.is_empty():
		dir = "/opt/cursor/artifacts"
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().process_frame
	Settings.set_value("video", "jitter", true, false)
	Settings.set_value("video", "wobble", true, false)
	Settings.set_value("video", "shutter", true, false)
	Settings.set_value("video", "exposure", true, false)
	Settings.set_value("video", "noise", true, false)
	Settings.set_value("video", "analog", true, false)
	var drone: DroneBody = sim.drone
	var ui := sim.get_node("../UI") as CanvasLayer
	if not sim._load_preset_path("res://config/5inch_freestyle.json"):
		_fail("preset")
		return
	drone.set_physics_process(false)
	drone.global_position = Vector3(0.15, 1.4, -3.0)
	drone.rotation_degrees = Vector3(-36.0, 8.0, 0.0)
	drone.set_sticks(0.2, 0.0, 0.0, 0.66)
	drone.spool_motors()
	var post := get_tree().get_first_node_in_group("fpv_post")
	if post != null:
		post.preview_roll_dps = 680.0
	var fpv := drone.get_node("FpvMount/FpvCamera") as Camera3D
	if fpv != null:
		fpv.current = true
	if ui != null:
		ui.visible = true
	for _i in 8:
		await get_tree().process_frame
	if not await _save(dir.path_join("lainfpv-fpv-fx.png")):
		return
	if ui != null:
		ui.visible = false
	if post != null:
		post.preview_roll_dps = 0.0
		post.visible = false
	drone.global_position = Vector3(-1.35, 0.72, -4.55)
	drone.rotation_degrees = Vector3(10.0, -20.0, 0.0)
	drone.set_sticks(0.0, 0.0, 0.0, 0.9)
	drone.spool_motors()
	var cam := Camera3D.new()
	cam.fov = 64.0
	add_child(cam)
	cam.current = true
	cam.global_position = Vector3(-0.85, 1.25, -2.85)
	cam.look_at(Vector3(0.35, 0.5, -5.35))
	for _i in 10:
		await get_tree().process_frame
	if not await _save(dir.path_join("lainfpv-props.png")):
		return
	print("SHOTS DONE")
	get_tree().quit(0)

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
	print("SHOTS FAIL: ", message)
	get_tree().quit(1)
