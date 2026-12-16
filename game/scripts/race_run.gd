extends Node3D

const Courses = preload("res://scripts/courses.gd")
const SynthLib = preload("res://scripts/synth.gd")
const ThemeLib = preload("res://scripts/ui_theme.gd")
const Visual = preload("res://scripts/drone_visual.gd")
const BOARD := "user://race_board.res"

var track_id := ""
var results_open := false
var _state: Dictionary = {}
var _start := Vector3.ZERO
var _phase := ""
var _count := 3
var _count_t := 0.0
var _wrong_until := 0
var _mats: Array = []
var _ghost: Node3D
var _play_pos := PackedVector3Array()
var _play_quat := PackedFloat32Array()
var _play_time := PackedFloat32Array()
var _play_best := 0
var _play_t := 0.0
var _rec_pos := PackedVector3Array()
var _rec_quat := PackedFloat32Array()
var _rec_time := PackedFloat32Array()
var _rec_clock := 0.0
var _best_pos := PackedVector3Array()
var _best_quat := PackedFloat32Array()
var _best_time := PackedFloat32Array()
var _hud: CanvasLayer
var _count_label: Label
var _info: Label
var _back: Label
var _arrow: Control
var _dist: Label
var _results: CanvasLayer
var _beep: AudioStreamPlayer
var _previewing := false

var _r_was := false
var _esc_was := false

func _ready() -> void:
	add_to_group("race")
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _blocked():
		return
	track_id = str(Settings.get_value("game", "race", ""))
	var spec := Courses.track(track_id)
	if spec.is_empty():
		track_id = ""
		return
	if str(spec.get("map", "")) != str(Settings.get_value("game", "map", "yard")):
		track_id = ""
		return
	if bool(spec.get("soon", false)) and get_tree().get_first_node_in_group("chimney") == null:
		track_id = ""
		return
	var gates: Array = spec.get("gates", [])
	_start = spec.get("start", Vector3.ZERO)
	_state = Courses.new_state(gates, _laps())
	_load_ghost()
	_build_course(gates)
	_build_pad()
	_build_ghost()
	_build_hud()
	_beep = AudioStreamPlayer.new()
	_beep.stream = SynthLib.beep()
	_beep.bus = "Master"
	add_child(_beep)
	_begin_count()

func restart() -> void:
	if track_id == "":
		return
	results_open = false
	if _results != null:
		_results.visible = false
	var osd := get_node_or_null("../../../UI/OSD")
	if osd is CanvasItem:
		osd.visible = true
	get_tree().paused = false
	_state = Courses.new_state(Courses.track(track_id).get("gates", []), _laps())
	_rec_pos = PackedVector3Array()
	_rec_quat = PackedFloat32Array()
	_rec_time = PackedFloat32Array()
	_rec_clock = 0.0
	_best_pos = PackedVector3Array()
	_best_quat = PackedFloat32Array()
	_best_time = PackedFloat32Array()
	_play_t = 0.0
	_wrong_until = 0
	_previewing = false
	_begin_count()

func preview() -> void:
	if track_id == "":
		return
	_previewing = true
	_phase = "live"
	_count = 0
	if _count_label != null:
		_count_label.visible = false
	var drone := get_tree().get_first_node_in_group("drone") as Node3D
	if drone != null:
		var pose := _start + Vector3(0, 1.2, -1.4)
		var basis := Basis.IDENTITY
		if track_id == "yard_hall":
			pose = Vector3(10.0, 3.15, -8.4)
			basis = Basis.from_euler(Vector3(deg_to_rad(-24.0), 0.0, 0.0))
		drone.place(pose)
		drone.set_physics_process(false)
		drone.global_transform = Transform3D(basis, pose)
		var fpv := drone.get_node_or_null("FpvMount/FpvCamera") as Camera3D
		if fpv != null:
			fpv.current = true
	_refresh_gates()

func show_sample_results() -> void:
	if track_id == "":
		return
	_state["finished"] = true
	_state["total"] = 24600
	_state["best"] = 11800
	_state["best_splits"] = PackedFloat32Array([2.4, 3.1, 3.6, 2.7])
	_state["done"] = _laps()
	var sample: Array = [
		{"total": 22100, "best": 10800},
		{"total": 24600, "best": 11800},
		{"total": 26300, "best": 12100},
		{"total": 28900, "best": 13000},
	]
	_open_results(sample)

func _begin_count() -> void:
	_phase = "count"
	_count = 3
	_count_t = 0.0
	_hold_drone()
	_tone(0.85)
	if _count_label != null:
		_count_label.visible = true
		_count_label.text = "3"

func _physics_process(delta: float) -> void:
	if get_tree().paused or track_id == "" or _state.is_empty() or _phase != "live" or results_open or _previewing:
		return
	var drone := get_tree().get_first_node_in_group("drone") as Node3D
	if drone == null:
		return
	var now := Time.get_ticks_msec()
	var started_before := bool(_state["started"])
	var done_before := int(_state["done"])
	Courses.push(_state, drone.global_position, now)
	if bool(_state["wrong"]):
		_wrong_until = now + 1200
	if bool(_state["started"]) and not started_before:
		_rec_clear()
		_rec_clock = 0.0
		_play_t = 0.0
		_rec_add(drone, 0.0)
	elif int(_state["done"]) > done_before:
		_rec_add(drone, _rec_clock)
		if bool(_state["improved"]):
			_keep_best()
		_rec_clear()
		_rec_clock = 0.0
		_play_t = 0.0
		if not bool(_state["finished"]):
			_rec_add(drone, 0.0)
	elif bool(_state["started"]) and not bool(_state["finished"]):
		_rec_clock += delta
		_play_t += delta
		if Engine.get_physics_frames() % 3 == 0:
			_rec_add(drone, _rec_clock)
	if bool(_state["finished"]):
		_commit()
		_open_results(_rows_from_disk())
	_play_ghost()

func _process(delta: float) -> void:
	if track_id == "" or _hud == null:
		return
	if _phase == "count" and not get_tree().paused:
		_count_t += delta
		if _count_t >= 1.0:
			_count_t = 0.0
			_count -= 1
			if _count > 0:
				_count_label.text = str(_count)
				_tone(0.85 + float(3 - _count) * 0.12)
				_hold_drone()
			elif _count == 0:
				_count_label.text = tr("osd_go")
				_tone(1.45)
				_release_drone()
			else:
				_phase = "live"
				_count_label.visible = false
	_refresh_gates()
	_hud_text()
	_aim_arrow()
	if results_open:
		_poll_restart()

func _hold_drone() -> void:
	var drone := get_tree().get_first_node_in_group("drone") as Node3D
	if drone == null:
		return
	drone.set_physics_process(false)
	drone.place(_start)

func _release_drone() -> void:
	var drone := get_tree().get_first_node_in_group("drone") as DroneBody
	if drone == null:
		return
	drone.place(_start)
	drone.set_sticks(0.0, 0.0, 0.0, 0.0)
	drone.set_physics_process(true)

func _build_course(gates: Array) -> void:
	for i in gates.size():
		var gate: Dictionary = gates[i]
		var frame := Node3D.new()
		var center: Vector3 = gate.get("p", Vector3.ZERO)
		frame.position = center
		frame.rotation = Vector3(0, deg_to_rad(float(gate.get("yaw", 0.0))), 0)
		var w := float(gate.get("w", 2.0))
		var h := float(gate.get("h", 2.0))
		var mat := _gate_mat(false)
		_bar(frame, Vector3(-w * 0.5, 0, 0), Vector3(0.1, h, 0.1), mat)
		_bar(frame, Vector3(w * 0.5, 0, 0), Vector3(0.1, h, 0.1), mat)
		_bar(frame, Vector3(0, h * 0.5, 0), Vector3(w, 0.1, 0.1), mat)
		_bar(frame, Vector3(0, -h * 0.5, 0), Vector3(w, 0.1, 0.1), mat)
		var flag := _flag(frame, Vector3(w * 0.5 + 0.05, h * 0.15, 0), mat)
		var number := Label3D.new()
		number.text = str(i + 1)
		number.font_size = 64
		number.pixel_size = 0.012
		number.outline_size = 12
		number.modulate = Color(0.9, 1.0, 0.9)
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		number.no_depth_test = true
		number.position = Vector3(0, h * 0.5 + 0.42, 0)
		frame.add_child(number)
		add_child(frame)
		_mats.append({"mat": mat, "flag": flag, "label": number})

func _flag(parent: Node3D, pos: Vector3, _mat: Material) -> StandardMaterial3D:
	var pole := MeshInstance3D.new()
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.05, 1.1, 0.05)
	pole.mesh = pole_mesh
	pole.position = pos + Vector3(0, 0.2, 0)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pole_mat.albedo_color = Color(0.85, 0.88, 0.86)
	pole.material_override = pole_mat
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pole)
	var cloth := MeshInstance3D.new()
	var cloth_mesh := BoxMesh.new()
	cloth_mesh.size = Vector3(0.55, 0.32, 0.04)
	cloth.mesh = cloth_mesh
	cloth.position = pos + Vector3(-0.28, 0.62, 0)
	var flag_mat := _gate_mat(false)
	cloth.material_override = flag_mat
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cloth)
	return flag_mat

func _bar(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	mesh_inst.material_override = mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_inst)

func _gate_mat(hot: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint_gate(mat, hot)
	return mat

func _paint_gate(mat: StandardMaterial3D, hot: bool) -> void:
	if hot:
		mat.albedo_color = Color(0.45, 1.0, 0.48, 0.95)
	else:
		mat.albedo_color = Color(0.75, 0.82, 0.76, 0.42)

func _refresh_gates() -> void:
	var next := int(_state.get("next", 0))
	for i in _mats.size():
		var row: Dictionary = _mats[i]
		var hot := i == next and _phase == "live" and not bool(_state.get("finished", false))
		var mat: StandardMaterial3D = row["mat"]
		var flag: StandardMaterial3D = row["flag"]
		_paint_gate(mat, hot)
		_paint_gate(flag, hot)
		var label: Label3D = row["label"]
		label.modulate = Color(0.55, 1.0, 0.5) if hot else Color(0.8, 0.86, 0.8)

func _build_pad() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = _start + Vector3(0, -0.11, 0)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 0.1, 2.8)
	shape_node.shape = shape
	body.add_child(shape_node)
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = shape.size
	mesh_inst.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.13, 0.12)
	mat.roughness = 0.9
	mesh_inst.material_override = mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh_inst)
	var line := MeshInstance3D.new()
	var line_mesh := BoxMesh.new()
	line_mesh.size = Vector3(2.0, 0.04, 0.08)
	line.mesh = line_mesh
	line.position = Vector3(0, 0.07, -1.2)
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color(0.9, 0.95, 0.9)
	line.material_override = line_mat
	body.add_child(line)
	add_child(body)

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 12
	add_child(_hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ThemeLib.apply(root)
	_hud.add_child(root)
	_count_label = _osd_label(root, 120)
	_count_label.set_anchors_preset(Control.PRESET_CENTER)
	_count_label.position = Vector2(-80, -80)
	_count_label.custom_minimum_size = Vector2(160, 120)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info = _osd_label(root, 28)
	_info.position = Vector2(980, 28)
	_info.custom_minimum_size = Vector2(580, 160)
	_back = _osd_label(root, 36)
	_back.position = Vector2(980, 200)
	_back.modulate = Color(1.0, 0.72, 0.35)
	_back.text = tr("osd_back")
	_back.visible = false
	_arrow = GateArrow.new()
	_arrow.position = Vector2(776, 380)
	root.add_child(_arrow)
	_dist = _osd_label(root, 20)
	_dist.position = Vector2(740, 450)
	_dist.custom_minimum_size = Vector2(120, 32)
	_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _hud_text() -> void:
	if _info == null:
		return
	if results_open:
		_info.visible = false
		_back.visible = false
		_arrow.visible = false
		_dist.visible = false
		if _count_label != null:
			_count_label.visible = false
		return
	_info.visible = true
	if _phase == "count":
		_info.text = "%s %d/%d\n%s 1\n%s" % [tr("osd_lap"), 1, _laps(), tr("osd_next"), tr("race_restart_hint")]
		_arrow.visible = false
		_dist.visible = false
		_back.visible = false
		return
	var now := Time.get_ticks_msec()
	var shown := 0
	if bool(_state.get("started", false)):
		var origin := int(_state.get("t0", now))
		if bool(_state.get("finished", false)):
			shown = int(_state.get("total", 0))
		else:
			shown = now - origin
	var lap_now := mini(int(_state.get("done", 0)) + 1, _laps())
	_info.text = "%s %d/%d\n%s %s\n%s %d\n%s" % [
		tr("osd_lap"), lap_now, _laps(),
		tr("osd_time"), _clock(shown),
		tr("osd_next"), int(_state.get("next", 0)) + 1,
		tr("race_restart_hint"),
	]
	_back.visible = now < _wrong_until
	var live := _phase == "live" and not results_open and not bool(_state.get("finished", false))
	_arrow.visible = live
	_dist.visible = live

func _aim_arrow() -> void:
	if _arrow == null or not _arrow.visible:
		return
	var gates: Array = _state.get("gates", [])
	var next := int(_state.get("next", 0))
	if next < 0 or next >= gates.size():
		return
	var gate: Dictionary = gates[next]
	var target: Vector3 = gate.get("p", Vector3.ZERO)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var local := cam.global_transform.basis.inverse() * (target - cam.global_position)
	_arrow.rotation = atan2(local.x, -local.z)
	_dist.text = "%d m" % int(round(cam.global_position.distance_to(target)))

func _open_results(rows: Array) -> void:
	results_open = true
	_phase = "done"
	if _arrow != null:
		_arrow.visible = false
	if _results != null:
		_results.queue_free()
	_results = CanvasLayer.new()
	_results.layer = 46
	_results.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_results)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	ThemeLib.apply(root)
	_results.add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.015, 0.72)
	root.add_child(dim)
	var title := _osd_label(root, 40)
	title.position = Vector2(180, 48)
	title.text = tr("race_title")
	var which := _osd_label(root, 22)
	which.position = Vector2(180, 100)
	which.text = tr(str(Courses.track(track_id).get("label", "")))
	var times := _osd_label(root, 26)
	times.position = Vector2(180, 150)
	times.text = "%s  %s\n%s  %s" % [
		tr("osd_total"), _clock(int(_state.get("total", 0))),
		tr("osd_best"), _clock(int(_state.get("best", 0))),
	]
	var splits := _osd_label(root, 20)
	splits.position = Vector2(180, 240)
	splits.custom_minimum_size = Vector2(700, 80)
	splits.text = "%s  %s" % [tr("race_splits"), _split_text()]
	var board := _osd_label(root, 20)
	board.position = Vector2(180, 330)
	board.custom_minimum_size = Vector2(640, 360)
	board.text = _board_text(rows)
	var box := VBoxContainer.new()
	box.position = Vector2(980, 360)
	box.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(box)
	_result_button(box, tr("race_restart"), restart)
	_result_button(box, tr("race_menu"), _to_menu)
	var rule := _osd_label(root, 16)
	rule.position = Vector2(180, 820)
	rule.custom_minimum_size = Vector2(900, 40)
	rule.text = tr("race_back_rule")
	var osd := get_node_or_null("../../../UI/OSD")
	if osd is CanvasItem:
		osd.visible = false
	get_tree().paused = true

func _board_text(rows: Array) -> String:
	var lines: PackedStringArray = []
	lines.append(tr("race_board"))
	if rows.is_empty():
		lines.append(tr("race_empty"))
		return "\n".join(lines)
	var n := mini(rows.size(), 10)
	for i in n:
		var row: Dictionary = rows[i]
		lines.append("%d   %s   %s" % [i + 1, _clock(int(row.get("total", 0))), _clock(int(row.get("best", 0)))])
	return "\n".join(lines)

func _split_text() -> String:
	var splits: PackedFloat32Array = _state.get("best_splits", PackedFloat32Array())
	if splits.is_empty():
		return "--"
	var parts: PackedStringArray = []
	for i in splits.size():
		parts.append("%d %0.1f" % [i + 1, float(splits[i])])
	return "  ".join(parts)

func _result_button(parent: Node, text: String, on_press: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 52)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_ALL
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.pressed.connect(on_press)
	ThemeLib.react(button)
	parent.add_child(button)

func _to_menu() -> void:
	get_tree().paused = false
	Settings.set_value("game", "race", "", false)
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _poll_restart() -> void:
	if not results_open:
		return
	var reset_down := Input.is_physical_key_pressed(KEY_R)
	var device := Settings.connected_device()
	if device >= 0:
		var button := int(Settings.get_value("radio", "reset_button", 0))
		reset_down = reset_down or Input.is_joy_button_pressed(device, button)
	if reset_down and not _r_was:
		_r_was = true
		restart()
		return
	_r_was = reset_down
	var esc_down := Input.is_physical_key_pressed(KEY_ESCAPE)
	if esc_down and not _esc_was:
		_esc_was = true
		_to_menu()
		return
	_esc_was = esc_down

func _build_ghost() -> void:
	if _play_pos.size() < 2:
		return
	_ghost = Node3D.new()
	var style := "inch5"
	var sim := get_tree().get_first_node_in_group("sim")
	if sim != null:
		var key := str(sim.get("preset_key"))
		if key == "preset_whoop":
			style = "whoop"
		elif key == "preset_3inch":
			style = "inch3"
	var packed := load(str(Visual.MODELS.get(style, Visual.MODELS["inch5"]))) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	_ghost.add_child(inst)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.55, 0.95, 1.0, 0.38)
	_tint(inst, mat)
	add_child(_ghost)

func _tint(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mesh_inst := node as MeshInstance3D
		mesh_inst.material_override = mat
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_tint(child, mat)

func _play_ghost() -> void:
	if _ghost == null or _play_time.size() < 2 or not bool(_state.get("started", false)):
		if _ghost != null:
			_ghost.visible = bool(_state.get("started", false))
		return
	_ghost.visible = true
	var span := _play_time[_play_time.size() - 1]
	if span < 0.05:
		return
	var t := clampf(_play_t, 0.0, span)
	var i := 0
	while i < _play_time.size() - 1 and _play_time[i + 1] < t:
		i += 1
	var i2 := mini(i + 1, _play_pos.size() - 1)
	var a := _play_time[i]
	var b := _play_time[mini(i + 1, _play_time.size() - 1)]
	var u := 0.0 if b <= a else clampf((t - a) / (b - a), 0.0, 1.0)
	var pos := _play_pos[mini(i, _play_pos.size() - 1)].lerp(_play_pos[i2], u)
	if _play_quat.size() >= (i2 + 1) * 4:
		var q0 := Quaternion(_play_quat[i * 4], _play_quat[i * 4 + 1], _play_quat[i * 4 + 2], _play_quat[i * 4 + 3])
		var q1 := Quaternion(_play_quat[i2 * 4], _play_quat[i2 * 4 + 1], _play_quat[i2 * 4 + 2], _play_quat[i2 * 4 + 3])
		_ghost.global_transform = Transform3D(Basis(q0.slerp(q1, u)), pos)
	else:
		_ghost.global_position = pos

func _rec_add(drone: Node3D, t: float) -> void:
	_rec_pos.append(drone.global_position)
	var q := drone.global_transform.basis.get_rotation_quaternion()
	_rec_quat.append_array(PackedFloat32Array([q.x, q.y, q.z, q.w]))
	_rec_time.append(t)

func _rec_clear() -> void:
	_rec_pos = PackedVector3Array()
	_rec_quat = PackedFloat32Array()
	_rec_time = PackedFloat32Array()

func _keep_best() -> void:
	_best_pos = PackedVector3Array(_rec_pos)
	_best_quat = PackedFloat32Array(_rec_quat)
	_best_time = PackedFloat32Array(_rec_time)

func _key() -> String:
	var preset := "preset_5inch"
	var sim := get_tree().get_first_node_in_group("sim")
	if sim != null:
		preset = str(sim.get("preset_key"))
	var map_id := str(Courses.track(track_id).get("map", ""))
	return "%s|%s|%s" % [map_id, track_id, preset]

func _read_file() -> Dictionary:
	if not FileAccess.file_exists(BOARD):
		return {}
	var file := FileAccess.open(BOARD, FileAccess.READ)
	if file == null:
		return {}
	var data = file.get_var(true)
	file.close()
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data

func _load_ghost() -> void:
	var row = _read_file().get(_key(), {})
	if typeof(row) != TYPE_DICTIONARY:
		return
	_play_pos = row.get("ghost_pos", PackedVector3Array())
	_play_quat = row.get("ghost_quat", PackedFloat32Array())
	_play_time = row.get("ghost_time", PackedFloat32Array())
	_play_best = int(row.get("ghost_best", 0))

func _rows_from_disk() -> Array:
	var row = _read_file().get(_key(), {})
	if typeof(row) != TYPE_DICTIONARY:
		return []
	var rows = row.get("rows", [])
	if typeof(rows) != TYPE_ARRAY:
		return []
	return rows

func _commit() -> void:
	var data := _read_file()
	var row = data.get(_key(), {})
	if typeof(row) != TYPE_DICTIONARY:
		row = {}
	var rows: Array = row.get("rows", []) if typeof(row.get("rows", [])) == TYPE_ARRAY else []
	row["rows"] = Courses.board_insert(rows, int(_state.get("total", 0)), int(_state.get("best", 0)), _state.get("best_splits", PackedFloat32Array()))
	var stored := int(row.get("ghost_best", 0))
	if _best_pos.size() >= 2 and (stored <= 0 or int(_state.get("best", 0)) < stored):
		row["ghost_pos"] = _best_pos
		row["ghost_quat"] = _best_quat
		row["ghost_time"] = _best_time
		row["ghost_best"] = int(_state.get("best", 0))
	data[_key()] = row
	var file := FileAccess.open(BOARD, FileAccess.WRITE)
	if file == null:
		return
	file.store_var(data, true)
	file.close()

func _tone(pitch: float) -> void:
	if _beep == null:
		return
	var vol := float(Settings.get_value("audio", "ui", 0.55))
	if vol <= 0.001:
		return
	_beep.pitch_scale = pitch
	_beep.volume_db = linear_to_db(vol) - 6.0
	_beep.play()

func _laps() -> int:
	var n := int(Settings.get_value("game", "laps", 3))
	if n != 1 and n != 3 and n != 5:
		return 3
	return n

func _clock(ms: int) -> String:
	var clamped := maxi(ms, 0)
	var tenths := int(clamped / 100) % 10
	var secs := int(clamped / 1000)
	var mins := int(secs / 60)
	secs = secs % 60
	if mins > 0:
		return "%d:%02d.%d" % [mins, secs, tenths]
	return "%d.%d" % [secs, tenths]

func _osd_label(parent: Node, size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _blocked() -> bool:
	for flag in ["--self-test", "--bench", "--map-test", "--shots", "--compare-shots", "--grass-shots", "--trail-shot", "--menu-shots"]:
		if _has(flag):
			return true
	return false

func _has(flag: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == flag:
			return true
	for arg in OS.get_cmdline_args():
		if arg == flag:
			return true
	return false

class GateArrow extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(48, 48)
		size = Vector2(48, 48)
		pivot_offset = Vector2(24, 24)

	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(24, 2),
			Vector2(44, 42),
			Vector2(24, 30),
			Vector2(4, 42),
		]), Color(0.55, 1.0, 0.5, 0.95))
