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
	Settings.set_value("video", "noise", true, false)
	Settings.set_value("video", "exposure", true, false)
	var drone: DroneBody = sim.drone
	var ui := sim.get_node("../UI") as CanvasLayer
	if ui != null:
		ui.visible = false
	drone.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 46.0
	cam.near = 0.02
	add_child(cam)
	if not await _drones(sim, drone, cam, dir):
		return
	if not await _maps(sim, drone, cam, dir):
		return
	print("SHOTS DONE")
	get_tree().quit(0)

func _drones(sim, drone: DroneBody, cam: Camera3D, dir: String) -> bool:
	var jobs := [
		["res://config/whoop_75.json", "lainfpv-drone-whoop.png", 0.2],
		["res://config/3inch.json", "lainfpv-drone-3inch.png", 0.36],
		["res://config/5inch_freestyle.json", "lainfpv-drone-5inch.png", 0.52],
	]
	for job in jobs:
		if not sim._load_preset_path(str(job[0])):
			_fail("preset " + str(job[0]))
			return false
		drone.set_physics_process(false)
		drone.visible = true
		drone.global_position = Vector3(0, 0.04, 0)
		drone.rotation_degrees = Vector3(8, 38, -6)
		drone.spool_motors()
		cam.fov = 42.0
		cam.current = true
		var dist := float(job[2])
		cam.global_position = Vector3(dist * 0.82, dist * 0.26, dist * 0.48)
		cam.look_at(Vector3(0, 0.02, -0.01))
		await _frames(14)
		if not await _save(dir.path_join(str(job[1]))):
			return false
	return true

func _maps(sim, drone: DroneBody, cam: Camera3D, dir: String) -> bool:
	var loader: Node = sim.get_node("../Map")
	if loader == null or not loader.has_method("build"):
		_fail("map loader")
		return false
	if not sim._load_preset_path("res://config/5inch_freestyle.json"):
		_fail("5inch")
		return false
	drone.set_physics_process(false)
	var shots := [
		["yard", Vector3(22, 15, 12), Vector3(1, 4, -28), Vector3(-0.3, 1.45, -3.8), Vector3(-24, 8, 0), Vector3(-8.2, 3.6, -17.5), Vector3(-16, 28, 6)],
		["forest", Vector3(11, 5.2, 2), Vector3(-1, 0.4, -26), Vector3(0.2, 1.25, -7.5), Vector3(-22, 4, 0), Vector3(0.6, 0.7, -22), Vector3(-6, -12, 4)],
		["bridge", Vector3(16, 11, 6), Vector3(0, 4, -24), Vector3(0.2, 4.35, -12), Vector3(-20, 6, 0), Vector3(1.4, 0.85, -18), Vector3(8, 155, -4)],
	]
	for shot in shots:
		var id := str(shot[0])
		loader.call("build", id)
		await _frames(18)
		drone.visible = false
		cam.fov = 55.0
		cam.current = true
		cam.global_position = shot[1] as Vector3
		cam.look_at(shot[2] as Vector3)
		await _frames(8)
		if not await _save(dir.path_join("lainfpv-%s-wide.png" % id)):
			return false
		if not await _fpv(drone, shot[3] as Vector3, shot[4] as Vector3, dir.path_join("lainfpv-%s-fpv-1.png" % id)):
			return false
		if not await _fpv(drone, shot[5] as Vector3, shot[6] as Vector3, dir.path_join("lainfpv-%s-fpv-2.png" % id)):
			return false
	return true

func _fpv(drone: DroneBody, pos: Vector3, rot: Vector3, path: String) -> bool:
	drone.visible = true
	drone.global_position = pos
	drone.rotation_degrees = rot
	drone.spool_motors()
	var fpv := drone.get_node("FpvMount/FpvCamera") as Camera3D
	if fpv == null:
		_fail("fpv camera")
		return false
	fpv.current = true
	await _frames(12)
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
	print("SHOTS FAIL: ", message)
	get_tree().quit(1)
