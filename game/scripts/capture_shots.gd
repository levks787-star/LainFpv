extends Node

# Renders stills of the live scene. Launched with: godot --path game -- --shots
# Output directory: YARDFPV_SHOT_DIR or /opt/cursor/artifacts

func start(sim) -> void:
	_run(sim)

func _run(sim) -> void:
	var dir := OS.get_environment("YARDFPV_SHOT_DIR")
	if dir.is_empty():
		dir = "/opt/cursor/artifacts"
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().process_frame

	var drone: DroneBody = sim.drone
	var map := sim.get_node("../Map") as Node3D
	var env_node := sim.get_node("../WorldEnvironment") as WorldEnvironment
	var ui := sim.get_node("../UI") as CanvasLayer
	var env := env_node.environment
	var saved_bg: int = env.background_mode
	var saved_ambient: int = env.ambient_light_source

	ui.visible = false
	map.visible = false
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.75, 0.76, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.70, 0.71, 0.73)
	env.ambient_light_energy = 0.85

	var cam := Camera3D.new()
	cam.fov = 38.0
	add_child(cam)
	cam.current = true

	var beauty := [
		["res://config/whoop_75.json", "lainfpv-whoop.png", 0.11],
		["res://config/3inch.json", "lainfpv-3inch.png", 0.26],
		["res://config/5inch_freestyle.json", "lainfpv-5inch.png", 0.40],
	]
	for item in beauty:
		if not sim._load_preset_path(item[0]):
			_fail("preset " + str(item[0]))
			return
		drone.set_physics_process(false)
		drone.global_position = Vector3(0, 0.6, 0)
		drone.rotation = Vector3(0.08, deg_to_rad(32.0), 0.0)
		drone.set_sticks(0.0, 0.0, 0.0, 0.7)
		drone.spool_motors()
		var focus := drone.global_position + Vector3(0, 0.01, 0)
		var dist: float = item[2]
		cam.global_position = focus + Vector3(dist * 0.62, dist * 0.42, dist * 0.78)
		cam.look_at(focus)
		for _i in 8:
			await get_tree().process_frame
		if not await _save(dir.path_join(str(item[1]))):
			return

	map.visible = true
	env.background_mode = saved_bg
	env.ambient_light_source = saved_ambient
	if not sim._load_preset_path("res://config/5inch_freestyle.json"):
		_fail("restore 5in")
		return
	drone.set_physics_process(false)
	drone.global_position = Vector3(0.1, 0.95, -0.4)
	drone.rotation = Vector3(0.0, deg_to_rad(18.0), 0.0)
	drone.set_sticks(0.0, 0.0, 0.0, 0.5)
	drone.spool_motors()
	cam.fov = 68.0
	cam.global_position = Vector3(0.7, 1.35, 0.7)
	cam.look_at(Vector3(0.15, 0.7, -10.0))
	for _i in 8:
		await get_tree().process_frame
	if not await _save(dir.path_join("lainfpv-map.png")):
		return

	ui.visible = true
	drone.global_position = Vector3(0.0, 1.35, -3.2)
	# Mount looks +35° up, so this nose-down attitude frames the gate.
	drone.rotation_degrees = Vector3(-40.0, 4.0, 0.0)
	drone.set_sticks(0.0, 0.2, 0.0, 0.62)
	drone.spool_motors()
	drone.set_flight_velocity(Vector3(0.4, -1.6, -11.0))
	var fpv := drone.get_node("FpvMount/FpvCamera") as Camera3D
	if fpv != null:
		fpv.current = true
	for _i in 6:
		await get_tree().process_frame
	if not await _save(dir.path_join("lainfpv-fpv.png")):
		return
	print("SHOTS DONE")
	get_tree().quit(0)

func _save(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.get_width() < 8:
		_fail("empty viewport " + path)
		return false
	var err: int = image.save_png(path)
	print("SHOT %s %s %dx%d" % [path, str(err), image.get_width(), image.get_height()])
	if err != OK:
		_fail("save " + path)
		return false
	return true

func _fail(message: String) -> void:
	push_error("YardFPV shots: " + message)
	print("SHOTS FAIL: ", message)
	get_tree().quit(1)
