extends Node3D

const Routes = preload("res://scripts/chase_routes.gd")
const VehicleSc := preload("res://scripts/chase_vehicle.gd")
const Layout = preload("res://scripts/osd_layout.gd")
const ThemeLib = preload("res://scripts/ui_theme.gd")
const BEST := "user://chase_best.cfg"

var route_id := ""
var results_open := false
var percent := 0.0
var distance_m := 0.0
var best_percent := 0.0
var _vehicle: Node3D
var _samples := 0
var _good := 0
var _prev_s := 0.0
var _seen_s := false
var _added_osd := false
var _results: CanvasLayer
var _debug: MeshInstance3D
var _light_tick := 0.0

func osd_line() -> String:
	return "%s\n%s" % [
		tr("osd_chase_pct") % int(round(percent)),
		tr("osd_chase_dist") % distance_m,
	]

func _ready() -> void:
	add_to_group("chase")
	process_mode = Node.PROCESS_MODE_ALWAYS
	route_id = str(Settings.get_value("game", "chase", ""))
	var info := Routes.spec(route_id)
	if info.is_empty():
		route_id = ""
		return
	if str(info.get("map", "")) != str(Settings.get_value("game", "map", "yard")):
		route_id = ""
		return
	var kmh := float(Settings.get_value("game", "chase_kmh", 80))
	var vehicle := str(Settings.get_value("game", "chase_vehicle", "car"))
	_vehicle = VehicleSc.new()
	_vehicle.name = "ChaseVehicle"
	add_child(_vehicle)
	_vehicle.call("setup", route_id, vehicle, kmh)
	_load_best()
	_ensure_osd()
	_build_debug()
	_place_pilot()

func restart() -> void:
	if route_id == "":
		return
	results_open = false
	if _results != null:
		_results.queue_free()
		_results = null
	get_tree().paused = false
	_samples = 0
	_good = 0
	_prev_s = 0.0
	_seen_s = false
	percent = 0.0
	for node in get_tree().get_nodes_in_group("chase_debris"):
		node.queue_free()
	if _vehicle != null and _vehicle.has_method("setup"):
		var kmh := float(Settings.get_value("game", "chase_kmh", 80))
		var vehicle := str(Settings.get_value("game", "chase_vehicle", "car"))
		_vehicle.queue_free()
		_vehicle = VehicleSc.new()
		_vehicle.name = "ChaseVehicle"
		add_child(_vehicle)
		_vehicle.call("setup", route_id, vehicle, kmh)
	_place_pilot()

func show_sample_score() -> void:
	percent = 86.0
	distance_m = 8.4
	_samples = 100
	_good = 86

func _exit_tree() -> void:
	_remove_osd()

func _physics_process(delta: float) -> void:
	if route_id == "" or _vehicle == null or results_open or get_tree().paused:
		_debug_visible()
		return
	var along := float(_vehicle.get("_s"))
	if _seen_s and along + 5.0 < _prev_s:
		_finish_lap()
		return
	_prev_s = along
	_seen_s = true
	_score()
	_light_tick -= delta
	if _light_tick <= 0.0:
		_light_tick = 0.4
		_vehicle.call("set_lights", _night())
	_debug_visible()

func _score() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or bool(_vehicle.get("broken")):
		distance_m = float(_vehicle.get("distance_m"))
		return
	var view := get_viewport().get_visible_rect().size
	var aspect := view.x / maxf(view.y, 1.0)
	var keep_width := cam.keep_aspect == Camera3D.KEEP_WIDTH
	var metrics: Dictionary = Routes.frame_metrics(cam.global_position, cam.global_transform.basis, cam.fov, keep_width, aspect, _vehicle.global_position + Vector3.UP * 0.6)
	_samples += 1
	if float(metrics.get("point", 0.0)) >= 0.99:
		_good += 1
	percent = 100.0 * float(_good) / float(maxi(_samples, 1))
	distance_m = float(metrics.get("dist", 0.0))

func _finish_lap() -> void:
	if _shot():
		return
	_score()
	if percent > best_percent:
		best_percent = percent
		_save_best()
	results_open = true
	_open_summary()
	get_tree().paused = true

func _night() -> bool:
	var weather := get_parent().get_node_or_null("Weather") if get_parent() != null else null
	if weather == null:
		weather = get_tree().root.find_child("Weather", true, false)
	if weather == null:
		return false
	var id := str(weather.get("_id"))
	return id == "night" or id == "sunset" or id == "rain"

func _place_pilot() -> void:
	var drone := get_tree().get_first_node_in_group("drone") as Node3D
	if drone == null or not drone.has_method("place"):
		return
	var point := Routes.sample(route_id, 0.0)
	var forward := Routes.tangent(route_id, 0.0)
	drone.call("place", point - forward * 7.0 + Vector3.UP * 2.6)

func _ensure_osd() -> void:
	var layout := Layout.current()
	var elements: Array = layout.get("elements", [])
	for item in elements:
		if typeof(item) == TYPE_DICTIONARY and str(item.get("kind", "")) == "chase":
			item["visible"] = true
			Layout.live = layout
			Layout.revision += 1
			return
	var el := Layout.make("chase", true)
	el["visible"] = true
	elements.append(el)
	layout["elements"] = elements
	Layout.live = layout
	Layout.revision += 1
	_added_osd = true

func _remove_osd() -> void:
	if not _added_osd or Layout.live.is_empty():
		return
	var kept: Array = []
	for item in Layout.live.get("elements", []):
		if typeof(item) != TYPE_DICTIONARY or str(item.get("kind", "")) != "chase":
			kept.append(item)
	Layout.live["elements"] = kept
	Layout.revision += 1

func _build_debug() -> void:
	_debug = MeshInstance3D.new()
	_debug.name = "ChaseDebug"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.45, 1.0, 0.55, 0.35)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_debug.material_override = mat
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var total := Routes.length(route_id)
	var dist := 0.0
	while dist <= total:
		var point := Routes.sample(route_id, dist)
		mesh.surface_add_vertex(point + Vector3.UP * 0.12)
		dist += 1.0
	mesh.surface_end()
	_debug.mesh = mesh
	add_child(_debug)

func _debug_visible() -> void:
	if _debug == null:
		return
	_debug.visible = Layout.kind_visible("debug", Settings.on("osd", "debug", false)) and route_id != ""

func _open_summary() -> void:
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
	var title := _label(root, 40, Vector2(180, 80))
	title.text = tr("chase_title")
	var which := _label(root, 22, Vector2(180, 140))
	which.text = tr(str(Routes.spec(route_id).get("label", "")))
	var body := _label(root, 28, Vector2(180, 200))
	body.text = "%s\n%s  %d%%" % [osd_line(), tr("chase_best"), int(round(best_percent))]
	var box := VBoxContainer.new()
	box.position = Vector2(180, 340)
	box.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(box)
	_button(box, tr("chase_continue"), _continue)
	_button(box, tr("race_restart"), restart)
	_button(box, tr("race_menu"), _to_menu)

func _continue() -> void:
	results_open = false
	if _results != null:
		_results.queue_free()
		_results = null
	_samples = 0
	_good = 0
	percent = 0.0
	get_tree().paused = false

func _to_menu() -> void:
	get_tree().paused = false
	Settings.set_value("game", "chase", "", false)
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _label(parent: Node, size: int, pos: Vector2) -> Label:
	var label := Label.new()
	label.position = pos
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, on_press: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 52)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_ALL
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.pressed.connect(on_press)
	ThemeLib.react(button)
	parent.add_child(button)

func _shot() -> bool:
	for arg in OS.get_cmdline_user_args():
		if str(arg) == "--chase-shot":
			return true
	return false

func _key() -> String:
	return "%s|%s|%s" % [
		str(Settings.get_value("game", "map", "yard")),
		route_id,
		str(Settings.get_value("game", "chase_vehicle", "car")),
	]

func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(BEST) != OK:
		best_percent = 0.0
		return
	best_percent = float(cfg.get_value("best", _key(), 0.0))

func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.load(BEST)
	cfg.set_value("best", _key(), best_percent)
	cfg.save(BEST)
