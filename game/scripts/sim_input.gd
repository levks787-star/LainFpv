extends Node

var drone: DroneBody
var self_test := false
var bench := false
var _bench_spooled := false
var _preset_path := "res://config/5inch_freestyle.json"
var finished := false
var phase := 0
var hover_y := 0.0
var hover_thr := 0.0
var cam_uptilt := 35.0
var preset_key := "preset_5inch"
var manual_sticks := false
var has_spawn_captured := false
var trail_shot := false
var _trail_frame := 0

var raw_axes := PackedFloat32Array()
var raw_buttons := PackedByteArray()
var joy_connected := false
var joy_name := ""
var mapped_roll := 0.0
var mapped_pitch := 0.0
var mapped_yaw := 0.0
var mapped_throttle := 0.0

var _device_id := -1
var _deadband := 0.04
var _axis_roll := 0
var _axis_pitch := 1
var _axis_throttle := 2
var _axis_yaw := 3
var _invert_roll := false
var _invert_pitch := false
var _invert_throttle := false
var _invert_yaw := false
var _reset_button := 0
var _reset_held := false
var _fpv := true

func _init() -> void:
	# Sticks must be written before DroneBody integrates this physics tick.
	process_priority = -10
	process_physics_priority = -10

func _ready() -> void:
	if _has_arg("--map-test"):
		return
	drone = get_node("../Drone") as DroneBody
	self_test = _wants_self_test()
	bench = _has_arg("--bench")
	trail_shot = _has_arg("--trail-shot")
	if _wants_shots() or _wants_compare() or _wants_grass() or _wants_menu_shots():
		manual_sticks = true
	raw_axes.resize(8)
	raw_buttons.resize(12)
	var path := "res://config/5inch_freestyle.json"
	if not self_test and not manual_sticks and not bench:
		path = Settings.preset_path()
	if not _load_preset_path(path) and self_test:
		_fail("flight config")
		return
	var extras_script: Script = load("res://scripts/flight_extras.gd")
	var extras: Node = extras_script.new()
	add_child(extras)
	extras.call("setup", self)
	if not Settings.changed.is_connected(_on_settings):
		Settings.changed.connect(_on_settings)
	if manual_sticks:
		if drone != null:
			drone.set_physics_process(false)
		var script_path := "res://scripts/capture_shots.gd"
		if _wants_compare():
			script_path = "res://scripts/capture_compare.gd"
		elif _wants_grass():
			script_path = "res://scripts/capture_grass.gd"
		elif _wants_menu_shots():
			script_path = "res://scripts/capture_menu.gd"
		var script: Script = load(script_path)
		var shots: Node = script.new()
		add_child(shots)
		shots.call("start", self)
		return
	if bench:
		var bench_script: Script = load("res://scripts/bench.gd")
		add_child(bench_script.new())
	if trail_shot:
		var trail_capture: Script = load("res://scripts/capture_trail.gd")
		var trail_node: Node = trail_capture.new()
		add_child(trail_node)
		trail_node.call("start_flight", self)
	if _has_arg("--race-shot"):
		var race_capture: Script = load("res://scripts/capture_race.gd")
		var race_node: Node = race_capture.new()
		race_node.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(race_node)
		race_node.call("start")
	if _arg_value("--chase-shot") != "":
		var chase_capture: Script = load("res://scripts/capture_chase.gd")
		var chase_node: Node = chase_capture.new()
		chase_node.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(chase_node)
		chase_node.call("start")
	if _arg_value("--look-shot") != "":
		var look_capture: Script = load("res://scripts/capture_look.gd")
		var look_node: Node = look_capture.new()
		look_node.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(look_node)
		look_node.call("start")
	if _arg_value("--osd-shot") != "":
		var osd_capture: Script = load("res://scripts/capture_osd.gd")
		var osd_node: Node = osd_capture.new()
		osd_node.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(osd_node)
		osd_node.call("start")

func _physics_process(_delta: float) -> void:
	if drone == null or finished or manual_sticks:
		return
	_poll_radio()
	if bench:
		drone.set_sticks(0.0, 0.0, 0.0, hover_thr)
		if not _bench_spooled:
			drone.spool_motors()
			_bench_spooled = true
		return
	if self_test:
		_self_test()
	elif trail_shot:
		_trail_sticks()
	else:
		_joy_reset()
		drone.set_sticks(mapped_roll, mapped_pitch, mapped_yaw, mapped_throttle)

func _trail_sticks() -> void:
	_trail_frame += 1
	if _trail_frame == 1:
		drone.spool_motors()
	var wobble := sin(float(_trail_frame) * 0.07)
	drone.set_sticks(0.08 * wobble, -0.14, 0.58, clampf(hover_thr + 0.06, 0.0, 1.0))

func _input(event: InputEvent) -> void:
	if self_test or drone == null or finished:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.physical_keycode == KEY_R:
			if not _restart_activity():
				drone.reset_to_spawn()
		elif key.physical_keycode == KEY_V:
			_toggle_view()
		elif key.physical_keycode == KEY_1:
			_select_preset("res://config/whoop_75.json")
		elif key.physical_keycode == KEY_2:
			_select_preset("res://config/3inch.json")
		elif key.physical_keycode == KEY_3:
			_select_preset("res://config/5inch_freestyle.json")

func _self_test() -> void:
	phase += 1
	if phase <= 180:
		drone.set_sticks(0.0, 0.0, 0.0, hover_thr)
		if phase == 1:
			drone.spool_motors()
		if phase == 180:
			var dy := absf(drone.get_altitude() - hover_y)
			var vy := absf(drone.get_linear_velocity().y)
			print("SELFTEST hover dy=%.4f vy=%.4f upset=%s" % [dy, vy, str(drone.is_upset())])
			if dy > 0.2 or vy > 0.5 or drone.is_upset():
				_fail("hover unstable dy=%.4f vy=%.4f" % [dy, vy])
				return
			drone.place(Vector3(0, 40, 0))
			drone.set_sticks(1.0, 0.0, 0.0, hover_thr)
			drone.spool_motors()
	elif phase < 270:
		drone.set_sticks(1.0, 0.0, 0.0, hover_thr)
	elif phase == 270:
		var rate := drone.get_pilot_rate_deg()
		var expected := drone.get_full_stick_rate_dps(0)
		var err := absf(rate.x - expected) / maxf(expected, 1.0)
		print("SELFTEST roll actual=%.2f expected=%.2f err=%.4f pitch=%.2f yaw=%.2f alt=%.2f" % [
			rate.x, expected, err, rate.y, rate.z, drone.get_altitude(),
		])
		if err > 0.12 or absf(rate.y) > 80.0 or absf(rate.z) > 80.0 or drone.get_altitude() < 5.0:
			_fail("roll rate")
			return
		# Drop onto the ground from just above it. Closing speed stays under the
		# tumble threshold, so the quad should settle instead of falling through.
		drone.place(Vector3(0, 0.12, 0))
		drone.set_sticks(0.0, 0.0, 0.0, 0.0)
	elif phase < 330:
		drone.set_sticks(0.0, 0.0, 0.0, 0.0)
	else:
		var altitude := drone.get_altitude()
		print("SELFTEST ground y=%.4f" % altitude)
		if altitude < 0.0 or altitude > 0.15:
			_fail("ground contact y=%.4f" % altitude)
			return
		_pass()

func _poll_radio() -> void:
	var device := Settings.connected_device()
	if device < 0:
		joy_connected = false
		joy_name = ""
		for i in raw_axes.size():
			raw_axes[i] = 0.0
		for i in raw_buttons.size():
			raw_buttons[i] = 0
		mapped_roll = 0.0
		mapped_pitch = 0.0
		mapped_yaw = 0.0
		mapped_throttle = 0.0
		return
	joy_connected = true
	joy_name = Input.get_joy_name(device)
	for i in raw_axes.size():
		raw_axes[i] = Input.get_joy_axis(device, i)
	for i in raw_buttons.size():
		raw_buttons[i] = 1 if Input.is_joy_button_pressed(device, i) else 0
	mapped_roll = Settings.map_stick("roll", Input.get_joy_axis(device, int(Settings.get_value("radio", "axis_roll", 0))), false)
	mapped_pitch = Settings.map_stick("pitch", Input.get_joy_axis(device, int(Settings.get_value("radio", "axis_pitch", 1))), false)
	mapped_yaw = Settings.map_stick("yaw", Input.get_joy_axis(device, int(Settings.get_value("radio", "axis_yaw", 3))), false)
	mapped_throttle = Settings.map_stick("throttle", Input.get_joy_axis(device, int(Settings.get_value("radio", "axis_throttle", 2))), true)

func _restart_race() -> bool:
	var race := get_tree().get_first_node_in_group("race")
	if race == null or str(race.get("track_id")) == "":
		return false
	if race.has_method("restart"):
		race.call("restart")
		return true
	return false

func _restart_activity() -> bool:
	if _restart_race():
		return true
	var chase := get_tree().get_first_node_in_group("chase")
	if chase == null or str(chase.get("route_id")) == "":
		return false
	if chase.has_method("restart"):
		chase.call("restart")
		return true
	return false

func _joy_reset() -> void:
	var down := false
	var reset_button := int(Settings.get_value("radio", "reset_button", 0))
	if joy_connected and reset_button >= 0 and reset_button < raw_buttons.size():
		down = raw_buttons[reset_button] == 1
	if down and not _reset_held:
		if not _restart_activity():
			drone.reset_to_spawn()
	_reset_held = down

func _resolve_device() -> int:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return -1
	if _device_id >= 0 and pads.has(_device_id):
		return _device_id
	if _device_id >= 0:
		return -1
	return int(pads[0])

func _shape(raw: float, invert: bool) -> float:
	var value := -raw if invert else raw
	value = clampf(value, -1.0, 1.0)
	var magnitude := absf(value)
	if magnitude < _deadband or _deadband >= 0.99:
		return 0.0
	return signf(value) * (magnitude - _deadband) / (1.0 - _deadband)

func _throttle(raw: float, invert: bool) -> float:
	var value := -raw if invert else raw
	value = clampf(value, -1.0, 1.0)
	return (value + 1.0) * 0.5

func _load_radio() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("res://config/radio.cfg") != OK:
		push_warning("YardFPV: config/radio.cfg missing, using AETR defaults")
		return
	_device_id = int(cfg.get_value("device", "id", -1))
	_axis_roll = int(cfg.get_value("axes", "roll", 0))
	_axis_pitch = int(cfg.get_value("axes", "pitch", 1))
	_axis_throttle = int(cfg.get_value("axes", "throttle", 2))
	_axis_yaw = int(cfg.get_value("axes", "yaw", 3))
	_invert_roll = bool(cfg.get_value("invert", "roll", false))
	_invert_pitch = bool(cfg.get_value("invert", "pitch", false))
	_invert_throttle = bool(cfg.get_value("invert", "throttle", false))
	_invert_yaw = bool(cfg.get_value("invert", "yaw", false))
	_deadband = float(cfg.get_value("stick", "deadband", 0.04))
	_reset_button = int(cfg.get_value("buttons", "reset", 0))

func _load_preset_path(path: String) -> bool:
	var text := FileAccess.get_file_as_string(path)
	if drone == null or text.is_empty() or not drone.configure_json(text):
		var why := "missing drone"
		if drone != null and not text.is_empty():
			why = drone.get_config_error()
		push_error("YardFPV flight config: " + why)
		return false
	_apply_camera(text)
	_apply_body(text)
	if not has_spawn_captured:
		drone.capture_spawn()
		has_spawn_captured = true
	else:
		drone.reset_to_spawn()
	_preset_path = path
	if not self_test and not manual_sticks:
		Settings.apply_rates_to(drone, path)
		_apply_user_camera()
	hover_y = drone.get_altitude()
	hover_thr = drone.get_hover_throttle()
	print("YardFPV preset=%s hover_throttle=%.4f roll_dps=%.1f pitch_dps=%.1f yaw_dps=%.1f" % [
		preset_key,
		hover_thr,
		drone.get_full_stick_rate_dps(0),
		drone.get_full_stick_rate_dps(1),
		drone.get_full_stick_rate_dps(2),
	])
	return true

func _apply_body(text: String) -> void:
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	preset_key = str(parsed.get("label_key", "preset_5inch"))
	var visual := drone.get_node("Visual")
	if visual != null and visual.has_method("rebuild"):
		visual.rebuild(str(parsed.get("visual", "inch5")))
	var size = parsed.get("collision_m", [0.28, 0.07, 0.28])
	var shape_node := drone.get_node("CollisionShape3D") as CollisionShape3D
	if shape_node != null and typeof(size) == TYPE_ARRAY and size.size() == 3:
		var box := shape_node.shape as BoxShape3D
		if box == null:
			box = BoxShape3D.new()
			shape_node.shape = box
		box.size = Vector3(float(size[0]), float(size[1]), float(size[2]))
	var camera_cfg = parsed.get("camera", {})
	if typeof(camera_cfg) == TYPE_DICTIONARY:
		var mount_pos = camera_cfg.get("mount_m", null)
		var mount := drone.get_node("FpvMount") as Node3D
		if mount != null and typeof(mount_pos) == TYPE_ARRAY and mount_pos.size() == 3:
			mount.position = Vector3(float(mount_pos[0]), float(mount_pos[1]), float(mount_pos[2]))

func _apply_camera(text: String) -> void:
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var camera_cfg = parsed.get("camera", {})
	if typeof(camera_cfg) != TYPE_DICTIONARY:
		return
	cam_uptilt = float(camera_cfg.get("uptilt_deg", 35.0))
	var fov := float(camera_cfg.get("fov_horizontal_deg", 115.0))
	var mount := drone.get_node("FpvMount") as Node3D
	var camera := drone.get_node("FpvMount/FpvCamera") as Camera3D
	if mount != null:
		mount.rotation_degrees = Vector3(cam_uptilt, 0, 0)
	if camera != null:
		camera.fov = fov
		camera.keep_aspect = Camera3D.KEEP_WIDTH

func _select_preset(path: String) -> void:
	Settings.set_value("game", "preset", path)
	_load_preset_path(path)

func _apply_user_camera() -> void:
	if drone == null or self_test or manual_sticks:
		return
	cam_uptilt = float(Settings.get_value("camera", "uptilt", 35.0))
	var fov := float(Settings.get_value("camera", "fov", 115.0))
	var mount := drone.get_node("FpvMount") as Node3D
	var camera := drone.get_node("FpvMount/FpvCamera") as Camera3D
	if mount != null:
		mount.rotation_degrees = Vector3(cam_uptilt, 0, 0)
	if camera != null:
		camera.fov = fov
		camera.keep_aspect = Camera3D.KEEP_WIDTH

func _on_settings(section: String) -> void:
	if drone == null or self_test or manual_sticks:
		return
	if section == "camera":
		_apply_user_camera()
	if section.begins_with("rates"):
		Settings.apply_rates_to(drone, _preset_path)

func _toggle_view() -> void:
	_fpv = not _fpv
	var fpv := drone.get_node("FpvMount/FpvCamera") as Camera3D
	var chase := drone.get_node("ChaseCamera") as Camera3D
	if fpv != null:
		fpv.current = _fpv
	if chase != null:
		chase.current = not _fpv

func _wants_shots() -> bool:
	return _has_arg("--shots")

func _wants_compare() -> bool:
	return _has_arg("--compare-shots")

func _wants_grass() -> bool:
	return _has_arg("--grass-shots")

func _wants_menu_shots() -> bool:
	return _has_arg("--menu-shots")

func _wants_self_test() -> bool:
	return _has_arg("--self-test")

func _arg_value(flag: String) -> String:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if str(args[i]) == flag and i + 1 < args.size():
			return str(args[i + 1])
	return ""

func _has_arg(flag: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == flag:
			return true
	for arg in OS.get_cmdline_args():
		if arg == flag:
			return true
	return false

func _fail(message: String) -> void:
	if finished:
		return
	finished = true
	print("SELFTEST FAIL: ", message)
	get_tree().quit(1)

func _pass() -> void:
	if finished:
		return
	finished = true
	print("SELFTEST PASS")
	get_tree().quit(0)
