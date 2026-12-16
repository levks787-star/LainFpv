extends Node

func start() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("chase_shot_freeze")
	var shot := _arg("--chase-shot")
	await _frames(10)
	var chase := get_tree().get_first_node_in_group("chase")
	if chase == null or str(chase.get("route_id")) == "":
		print("CHASE SHOT FAIL chase")
		get_tree().quit(1)
		return
	var vehicle := chase.get_node_or_null("ChaseVehicle") as Node3D
	if vehicle == null:
		print("CHASE SHOT FAIL vehicle")
		get_tree().quit(1)
		return
	var drone := get_tree().get_first_node_in_group("drone") as Node3D
	if drone != null:
		drone.set_physics_process(false)
		drone.global_position = Vector3(0, -40, 0)
	chase.set_physics_process(false)
	var vehicle_body := vehicle
	vehicle_body.set_physics_process(false)
	if shot != "boom":
		chase.call("show_sample_score")
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(cam)
	if shot == "close":
		_aim(cam, vehicle, 3.6, 1.35, 0.7, 42.0)
	elif shot == "osd":
		chase.call("show_sample_score")
		_aim(cam, vehicle, 6.5, 2.1, 0.7, 80.0)
	elif shot == "stroller":
		_aim(cam, vehicle, 4.2, 1.8, 0.75, 48.0)
	elif shot == "boom":
		var side := vehicle.global_transform.basis.x.normalized()
		cam.fov = 60.0
		cam.global_position = vehicle.global_position + side * 3.6 + Vector3.UP * 2.4
		cam.look_at(vehicle.global_position + Vector3.UP * 1.3, Vector3.UP)
		vehicle.set_physics_process(true)
		vehicle.call("notify_hit", vehicle.global_position + Vector3(0, 0.4, 0.2), Vector3(0.6, 1.6, 0.3))
		await get_tree().create_timer(0.08).timeout
	else:
		_aim(cam, vehicle, 6.2, 1.8, 0.55, 78.0)
	cam.current = true
	await _frames(4)
	var dir := "/tmp/lainfpv-chase"
	DirAccess.make_dir_recursive_absolute(dir)
	var name := shot if shot != "" else "chase"
	if not await _save("%s/%s.jpg" % [dir, name]):
		return
	print("CHASE SHOT DONE ", name)
	get_tree().quit(0)

func _aim(cam: Camera3D, vehicle: Node3D, back: float, up: float, look_up: float, fov: float) -> void:
	var forward := -vehicle.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3(0, 0, -1)
	forward = forward.normalized()
	var side := forward.cross(Vector3.UP).normalized()
	cam.fov = fov
	cam.global_position = vehicle.global_position - forward * back + Vector3.UP * up + side * 0.35
	cam.look_at(vehicle.global_position + Vector3.UP * look_up, Vector3.UP)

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
	var err := image.save_jpg(path, 0.86)
	if err != OK:
		print("SHOT FAIL ", path, " ", err)
		get_tree().quit(1)
		return false
	print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
	return true

func _arg(flag: String) -> String:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if str(args[i]) == flag and i + 1 < args.size():
			return str(args[i + 1])
	return ""
