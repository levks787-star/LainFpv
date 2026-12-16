extends Node

const Layout = preload("res://scripts/osd_layout.gd")
const SynthLib = preload("res://scripts/synth.gd")

func start() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sim: Node = get_parent()
	var drone = sim.get("drone")
	if drone != null:
		drone.set_physics_process(false)
	var kind := _arg("--osd-shot")
	if kind == "":
		kind = "editor"
	await _frames(24)
	_pose(kind)
	Layout.hold_save = true
	Layout.force_demo = kind == "cava"
	Layout.live = _layout(kind)
	Layout.revision += 1
	if kind == "cava":
		var player := AudioStreamPlayer.new()
		player.stream = SynthLib.motor("inch5")
		player.bus = "Master"
		player.volume_db = -6.0
		add_child(player)
		player.play()
	if kind == "editor":
		_open_editor(sim)
	await _frames(10)
	get_tree().paused = true
	await _frames(2)
	DirAccess.make_dir_recursive_absolute("/tmp/lainfpv-osd")
	if not await _save("/tmp/lainfpv-osd/%s.png" % kind):
		return
	print("OSD SHOT DONE")
	get_tree().quit(0)

func _layout(kind: String) -> Dictionary:
	var layout := Layout.factory()
	if kind == "green":
		layout["theme"] = "classic"
		layout["elements"].append(Layout.make("crosshair", true))
	elif kind == "amber":
		layout["theme"] = "amber"
		layout["elements"].append(Layout.make("crosshair", true))
	elif kind == "cava":
		layout["theme"] = "neon"
		var bars := Layout.make("cava_bars", true)
		bars["x"] = 0.02
		bars["y"] = 0.62
		bars["w"] = 0.42
		bars["h"] = 0.28
		bars["bars"] = 18
		var wave := Layout.make("cava_wave", true)
		wave["x"] = 0.52
		wave["y"] = 0.62
		wave["w"] = 0.44
		wave["h"] = 0.28
		wave["bars"] = 28
		wave["style"] = "wave"
		layout["elements"].append(bars)
		layout["elements"].append(wave)
	else:
		layout["theme"] = "lain"
	return layout

func _open_editor(sim: Node) -> void:
	var pause := sim.find_child("PauseMenu", true, false)
	if pause == null:
		return
	pause.visible = true
	var root = pause.get("_root")
	if root is CanvasItem:
		root.visible = false
	var settings = pause.get("_settings")
	if settings is CanvasItem:
		settings.visible = false
	var editor_script: Script = load("res://scripts/osd_editor.gd")
	var editor: Node = editor_script.new()
	editor.name = "OsdEditor"
	editor.process_mode = Node.PROCESS_MODE_ALWAYS
	pause.add_child(editor)
	editor.call("open", null)
	editor.set("_selected", "speed")
	editor.call("_refresh_inspector")
	editor.call("_refresh_list")

func _pose(kind: String) -> void:
	if kind == "editor" or kind == "":
		var cam := Camera3D.new()
		cam.fov = 58.0
		cam.current = true
		get_parent().add_child(cam)
		cam.global_position = Vector3(34.0, 12.0, 18.0)
		cam.look_at(Vector3(-6.0, 6.0, -30.0), Vector3.UP)
		return
	var drone := get_tree().get_first_node_in_group("drone") as Node3D
	if drone == null:
		return
	var pos := Vector3(8.0, 6.5, 11.0)
	if drone.has_method("place"):
		drone.call("place", pos)
	drone.set_physics_process(false)
	var basis := Basis.from_euler(Vector3(deg_to_rad(-68.0), deg_to_rad(-28.0), deg_to_rad(16.0)))
	drone.global_transform = Transform3D(basis, pos)
	var fpv := drone.get_node_or_null("FpvMount/FpvCamera") as Camera3D
	if fpv != null:
		fpv.current = true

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

func _arg(flag: String) -> String:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if str(args[i]) == flag and i + 1 < args.size():
			return str(args[i + 1])
	return ""
