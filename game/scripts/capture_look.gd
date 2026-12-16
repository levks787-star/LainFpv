extends Node

func start() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _frames(28)
	var kind := _arg_value("--look-shot")
	if kind == "":
		kind = "sunset"
	_hide_osd()
	_pose(kind)
	await _frames(16)
	_pose(kind)
	DirAccess.make_dir_recursive_absolute("/tmp/lainfpv-look")
	if not await _save("/tmp/lainfpv-look/%s.png" % kind):
		return
	print("LOOK SHOT DONE")
	get_tree().quit(0)

func _pose(kind: String) -> void:
	if kind == "rain":
		_fpv(Vector3(8.4, 2.6, -0.4), -62.0, 4.0)
	elif kind == "orbit":
		_wide_fpv(Vector3(58.0, 11.0, 44.0), Vector3(38.0, 34.0, 22.0))
	elif kind == "wide" or kind == "day":
		_cam(Vector3(98.0, 44.0, 88.0), Vector3(38.0, 34.0, 22.0), 58.0)
	elif kind == "night":
		_cam(Vector3(80.0, 6.0, 72.0), Vector3(40.0, 32.0, 24.0), 70.0)
	else:
		_cam(Vector3(34.0, 11.0, 18.0), Vector3(-6.0, 6.0, -30.0), 50.0)

func _wide_fpv(from: Vector3, at: Vector3) -> void:
	var cam := get_parent().get_node_or_null("OrbitCam") as Camera3D
	if cam == null:
		cam = Camera3D.new()
		cam.name = "OrbitCam"
		get_parent().add_child(cam)
	cam.fov = 115.0
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.current = true
	cam.global_position = from
	cam.look_at(at, Vector3.UP)

func _fpv(pos: Vector3, pitch_deg: float, yaw_deg: float) -> void:
	var drone := get_tree().get_first_node_in_group("drone") as Node3D
	if drone == null:
		return
	drone.place(pos)
	drone.set_physics_process(false)
	var basis := Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0))
	drone.global_transform = Transform3D(basis, pos)
	var fpv := drone.get_node_or_null("FpvMount/FpvCamera") as Camera3D
	if fpv != null:
		fpv.current = true

func _cam(from: Vector3, at: Vector3, fov: float) -> void:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.current = true
	get_parent().add_child(cam)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)

func _hide_osd() -> void:
	var main := get_parent().get_parent()
	if main == null:
		return
	var osd := main.get_node_or_null("UI/OSD")
	if osd is CanvasItem:
		(osd as CanvasItem).visible = false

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

func _arg_value(flag: String) -> String:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if str(args[i]) == flag and i + 1 < args.size():
			return str(args[i + 1])
	return ""
