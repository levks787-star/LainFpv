extends Node

func start(sim) -> void:
	_run(sim)

func _run(sim) -> void:
	var dir := OS.get_environment("YARDFPV_SHOT_DIR")
	if dir.is_empty():
		dir = "/opt/cursor/artifacts"
	DirAccess.make_dir_recursive_absolute(dir)
	Settings.set_value("graphics", "vsync", false, false)
	Settings.set_value("video", "analog", false, false)
	Settings.set_value("video", "jitter", false, false)
	Settings.set_value("video", "wobble", false, false)
	Settings.set_value("video", "shutter", false, false)
	Settings.set_value("video", "noise", false, false)
	Settings.set_value("video", "exposure", true, false)
	var drone: DroneBody = sim.drone
	var ui := sim.get_node("../UI") as CanvasLayer
	if ui != null:
		ui.visible = false
	drone.set_physics_process(false)
	var loader: Node = sim.get_node("../Map")
	if loader == null or not loader.has_method("build"):
		_fail("map loader")
		return
	if not sim._load_preset_path("res://config/5inch_freestyle.json"):
		_fail("5inch")
		return
	var shots := [
		["yard", Vector3(24, 14, 18), Vector3(2, 2, -55), Vector3(-0.3, 1.45, -3.8), Vector3(-24, 8, 0)],
		["forest", Vector3(14, 9, 8), Vector3(-2, 0.5, -48), Vector3(0.2, 1.25, -7.5), Vector3(-22, 4, 0)],
		["bridge", Vector3(22, 12, 18), Vector3(0, 3, -36), Vector3(0.2, 4.35, -12), Vector3(-20, 6, 0)],
	]
	for shot in shots:
		var id := str(shot[0])
		Settings.apply_graphics_preset("high")
		loader.call("build", id)
		await _frames(16)
		if not await _view(drone, shot[1] as Vector3, shot[2] as Vector3, 58.0, false, dir.path_join("lainfpv-models-%s-high-wide.png" % id)):
			return
		if not await _view(drone, shot[3] as Vector3, shot[4] as Vector3, 115.0, true, dir.path_join("lainfpv-models-%s-high-fpv.png" % id)):
			return
		if id == "forest":
			if not await _view(drone, Vector3(3.0, 1.55, -70.0), Vector3(-14.0, 5.0, 0.0), 100.0, true, dir.path_join("lainfpv-models-edge-high-fpv.png")):
				return
		if id == "yard":
			if not await _view(drone, Vector3(7.5, 0.62, -5.2), Vector3(7.8, 0.04, -16.0), 34.0, false, dir.path_join("lainfpv-models-wet-high.png")):
				return
		Settings.apply_graphics_preset("ultra")
		loader.call("build", id)
		await _frames(12)
		if not await _view(drone, shot[1] as Vector3, shot[2] as Vector3, 58.0, false, dir.path_join("lainfpv-models-%s-ultra-wide.png" % id)):
			return
		if not await _view(drone, shot[3] as Vector3, shot[4] as Vector3, 115.0, true, dir.path_join("lainfpv-models-%s-ultra-fpv.png" % id)):
			return
		if id == "forest":
			if not await _view(drone, Vector3(3.0, 1.55, -70.0), Vector3(-14.0, 5.0, 0.0), 100.0, true, dir.path_join("lainfpv-models-edge-ultra-fpv.png")):
				return
		if id == "yard":
			if not await _view(drone, Vector3(7.5, 0.62, -5.2), Vector3(7.8, 0.04, -16.0), 34.0, false, dir.path_join("lainfpv-models-wet-ultra.png")):
				return
	Settings.apply_graphics_preset("medium")
	print("COMPARE DONE")
	get_tree().quit(0)

func _view(drone: DroneBody, pos: Vector3, look: Vector3, fov: float, fpv: bool, path: String) -> bool:
	if fpv:
		drone.visible = true
		drone.global_position = pos
		drone.rotation_degrees = look
		drone.spool_motors()
		var cam := drone.get_node("FpvMount/FpvCamera") as Camera3D
		if cam == null:
			_fail("fpv")
			return false
		cam.current = true
	else:
		drone.visible = false
		var cam := get_node_or_null("CompareCam") as Camera3D
		if cam == null:
			cam = Camera3D.new()
			cam.name = "CompareCam"
			add_child(cam)
		cam.fov = fov
		cam.current = true
		cam.global_position = pos
		cam.look_at(look)
	await _frames(8)
	return await _save(path)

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
	print("COMPARE FAIL: ", message)
	get_tree().quit(1)
