extends Control

const ThemeLib = preload("res://scripts/ui_theme.gd")

var _page := "home"
var _joy_lock := false
var _btn_was := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	ThemeLib.apply(self)
	if _has("--settings-test"):
		return
	if _has("--shots"):
		var capture_script: Script = load("res://scripts/capture_ui.gd")
		var capture: Node = capture_script.new()
		add_child(capture)
		capture.call("start", self)
		return
	if _has("--self-test") or _has("--bench"):
		call_deferred("_go_flight")
		return
	if _has("--menu-test"):
		_menu_test()
		return
	show_page("home")

func show_page(page: String) -> void:
	_page = page
	for child in get_children():
		if child.is_in_group("capture"):
			continue
		child.free()
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.10)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	match page:
		"home":
			_home()
		"drones":
			_drones()
		"maps":
			_maps()
		"settings":
			_settings()

func _home() -> void:
	var title := _label("YardFPV", 64, Vector2(96, 64))
	title.add_theme_color_override("font_color", Color(0.96, 0.95, 0.92))
	_label(tr("menu_sub"), 22, Vector2(100, 142)).modulate = Color(0.75, 0.72, 0.64)
	var items := [
		["Fly", "menu_fly", _go_flight],
		["Drone", "menu_drone", func(): call_deferred("show_page", "drones")],
		["Map", "menu_map", func(): call_deferred("show_page", "maps")],
		["Settings", "menu_settings", func(): call_deferred("show_page", "settings")],
		["Quit", "menu_quit", func(): get_tree().quit()],
	]
	var previous: Button = null
	for i in items.size():
		var button := _action(items[i][0], tr(items[i][1]), Vector2(96, 230 + i * 68), Vector2(440, 56), items[i][2])
		if previous != null:
			previous.focus_neighbor_bottom = button.get_path()
			button.focus_neighbor_top = previous.get_path()
		previous = button
	var first := get_node_or_null("Fly") as Button
	if first != null:
		first.call_deferred("grab_focus")

func _drones() -> void:
	_label(tr("drone_title"), 40, Vector2(96, 56))
	var current := Settings.preset_path()
	var index := 0
	var previous: Button = null
	for item in Settings.drone_list():
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var path := str(item.get("file", ""))
		var text := tr(str(item.get("label_key", "")))
		var mass := _mass_grams(path)
		if mass > 0:
			text += "    %d g" % mass
		if path == current:
			text = "●  " + text
		var button := _action("Drone%d" % index, text, Vector2(96, 160 + index * 76), Vector2(560, 60), _pick_drone.bind(path))
		if previous != null:
			previous.focus_neighbor_bottom = button.get_path()
			button.focus_neighbor_top = previous.get_path()
		previous = button
		index += 1
	_action("Back", tr("menu_back"), Vector2(96, 160 + index * 76 + 12), Vector2(280, 52), func(): show_page("home"))

func _maps() -> void:
	_label(tr("map_title"), 40, Vector2(96, 56))
	var current := str(Settings.get_value("game", "map", "test"))
	var index := 0
	for item in Settings.map_list():
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(item.get("id", "test"))
		var text := tr(str(item.get("label_key", "map_test")))
		if id == current:
			text = "●  " + text
		_action("Map%d" % index, text, Vector2(96, 170), Vector2(560, 60), _pick_map.bind(id))
		var desc := _label(tr("map_test_desc"), 18, Vector2(100, 244))
		desc.modulate = Color(0.75, 0.76, 0.78)
		index += 1
	_action("Back", tr("menu_back"), Vector2(96, 320), Vector2(280, 52), func(): show_page("home"))

func _settings() -> void:
	var panel_script: Script = load("res://scripts/settings_ui.gd")
	var panel: Control = panel_script.new()
	panel.name = "SettingsPanel"
	add_child(panel)
	panel.closed.connect(func(): call_deferred("show_page", "home"))

func _pick_drone(path: String) -> void:
	Settings.set_value("game", "preset", path)
	call_deferred("show_page", "drones")

func _pick_map(id: String) -> void:
	Settings.set_value("game", "map", id)
	call_deferred("show_page", "maps")

func _go_flight() -> void:
	get_tree().change_scene_to_file(Settings.map_scene())

func _menu_test() -> void:
	show_page("home")
	for node_name in ["Fly", "Drone", "Map", "Settings", "Quit"]:
		if get_node_or_null(node_name) == null:
			print("MENU FAIL missing ", node_name)
			get_tree().quit(1)
			return
	if Settings.drone_list().size() != 3 or Settings.map_list().size() < 1:
		print("MENU FAIL lists")
		get_tree().quit(1)
		return
	show_page("drones")
	if get_node_or_null("Drone0") == null:
		print("MENU FAIL drones")
		get_tree().quit(1)
		return
	show_page("maps")
	if get_node_or_null("Map0") == null:
		print("MENU FAIL maps")
		get_tree().quit(1)
		return
	show_page("settings")
	if get_node_or_null("SettingsPanel") == null:
		print("MENU FAIL settings")
		get_tree().quit(1)
		return
	print("MENU PASS")
	get_tree().quit(0)

func _action(node_name: String, text: String, pos: Vector2, size: Vector2, on_press: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.position = pos
	button.size = size
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(on_press)
	add_child(button)
	return button

func _label(text: String, font_size: int, pos: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", font_size)
	add_child(label)
	return label

func _mass_grams(path: String) -> int:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return 0
	return int(round(float(parsed.get("mass_kg", 0.0)) * 1000.0))

func _process(_delta: float) -> void:
	if _page == "settings":
		return
	var device := Settings.connected_device()
	if device < 0:
		return
	var axis := Input.get_joy_axis(device, int(Settings.get_value("radio", "axis_pitch", 1)))
	if absf(axis) < 0.55:
		_joy_lock = false
	elif not _joy_lock:
		_joy_lock = true
		_move_focus(1 if axis > 0.0 else -1)
	var down := Input.is_joy_button_pressed(device, int(Settings.get_value("radio", "reset_button", 0)))
	if down and not _btn_was:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is BaseButton:
			focus.pressed.emit()
	_btn_was = down

func _move_focus(direction: int) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null:
		var fly := get_node_or_null("Fly") as Control
		if fly != null:
			fly.grab_focus()
		return
	var neighbor := focus.focus_neighbor_bottom if direction > 0 else focus.focus_neighbor_top
	if neighbor != NodePath():
		var next := get_node_or_null(neighbor)
		if next is Control:
			next.grab_focus()

func _has(flag: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == flag:
			return true
	for arg in OS.get_cmdline_args():
		if arg == flag:
			return true
	return false
