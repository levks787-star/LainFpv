extends Node

func start(sim) -> void:
	_run(sim)

func _run(sim) -> void:
	var dir := "/tmp/lainfpv-grass"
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
	var mount := drone.get_node("FpvMount") as Node3D
	Settings.apply_graphics_preset("ultra")
	loader.call("build", "forest")
	await _frames(14)
	if mount != null:
		mount.rotation_degrees = Vector3(-6, 0, 0)
	if not await _view(drone, Vector3(1.4, 0.55, -4.2), Vector3(-24, 16, 0), 96.0, true, dir.path_join("forest-ultra-fpv.png")):
		return
	Settings.apply_graphics_preset("high")
	loader.call("build", "yard")
	await _frames(12)
	if not await _view(drone, Vector3(2.2, 2.6, 4.5), Vector3(8.2, 0.05, -10.0), 55.0, false, dir.path_join("yard-high-asphalt.png")):
		return
	Settings.apply_graphics_preset("ultra")
	loader.call("build", "bridge")
	await _frames(12)
	if not await _view(drone, Vector3(18, 8.5, 10), Vector3(-2, 0.4, -30), 58.0, false, dir.path_join("bridge-ultra-wide.png")):
		return
	Settings.apply_graphics_preset("medium")
	print("GRASS SHOTS DONE")
	get_tree().quit(0)

func _view(drone: DroneBody, pos: Vector3, look: Vector3, fov: float, fpv: bool, path: String) -> bool:
	if fpv:
		drone.visible = true
		drone.global_position = pos
		drone.rotation_degrees = look
		var cam := drone.get_node("FpvMount/FpvCamera") as Camera3D
		if cam == null:
			_fail("fpv")
			return false
		cam.fov = fov
		cam.current = true
	else:
		drone.visible = false
		var cam := get_node_or_null("GrassCam") as Camera3D
		if cam == null:
			cam = Camera3D.new()
			cam.name = "GrassCam"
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
	print("GRASS FAIL: ", message)
	get_tree().quit(1)
