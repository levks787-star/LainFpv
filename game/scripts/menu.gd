extends Control

const ThemeLib = preload("res://scripts/ui_theme.gd")
const Stage = preload("res://scripts/menu_stage.gd")
const ScrimShader = preload("res://shaders/menu_scrim.gdshader")

var _page := "home"
var _joy_lock := false
var _btn_was := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	ThemeLib.apply(self)
	if _has("--settings-test"):
		return
	if not (_has("--self-test") or _has("--bench") or _has("--map-test") or _has("--compare-shots") or _has("--grass-shots")):
		Stage.attach(self)
		_fill_lang()
	if _has("--shots"):
		var capture_script: Script = load("res://scripts/capture_ui.gd")
		var capture: Node = capture_script.new()
		add_child(capture)
		capture.call("start", self)
		return
	if _has("--self-test") or _has("--bench") or _has("--map-test") or _has("--compare-shots") or _has("--grass-shots"):
		call_deferred("_go_flight")
		return
	if _has("--map-shot"):
		var map_capture: Script = load("res://scripts/capture_ui.gd")
		var map_node: Node = map_capture.new()
		add_child(map_node)
		map_node.call("start_maps", self)
		return
	if _has("--menu-test"):
		_menu_test()
		return
	show_page("home")

func show_page(page: String) -> void:
	_page = page
	for child in get_children():
		if child.is_in_group("capture") or child.is_in_group("chrome"):
			continue
		child.free()
	var scrim := ColorRect.new()
	scrim.name = "Scrim"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scrim_mat := ShaderMaterial.new()
	scrim_mat.shader = ScrimShader
	scrim.material = scrim_mat
	add_child(scrim)
	match page:
		"home":
			_home()
		"drones":
			_drones()
		"maps":
			_maps()
		"settings":
			_settings()
	for child in get_children():
		if child.is_in_group("capture") or child.is_in_group("chrome"):
			continue
		if child is CanvasItem:
			_animate_in(child)
	_sync_lang()
	_raise_chrome()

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
	var current := str(Settings.get_value("game", "map", "yard"))
	var index := 0
	var previous: Button = null
	for item in Settings.map_list():
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(item.get("id", "yard"))
		var text := tr(str(item.get("label_key", "map_yard")))
		if id == current:
			text = "●  " + text
		var y := 160 + index * 160
		var button := _action("Map%d" % index, text, Vector2(96, y), Vector2(640, 56), _pick_map.bind(id))
		var desc_key := str(item.get("desc_key", ""))
		if desc_key != "":
			var desc := _label(tr(desc_key), 18, Vector2(100, y + 64))
			desc.modulate = Color(0.75, 0.76, 0.78)
		var preview_path := str(item.get("preview", ""))
		if preview_path != "" and ResourceLoader.exists(preview_path):
			var preview := TextureRect.new()
			preview.texture = load(preview_path)
			preview.position = Vector2(860, y - 8)
			preview.size = Vector2(280, 158)
			preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			add_child(preview)
		if previous != null:
			previous.focus_neighbor_bottom = button.get_path()
			button.focus_neighbor_top = previous.get_path()
		previous = button
		index += 1
	_action("Back", tr("menu_back"), Vector2(96, 160 + index * 160), Vector2(280, 52), func(): show_page("home"))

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
	var fade := get_node_or_null("FlightFade") as ColorRect
	if fade == null:
		get_tree().change_scene_to_file(Settings.map_scene())
		return
	fade.move_to_front()
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.32).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func(): get_tree().change_scene_to_file(Settings.map_scene()))

func _animate_in(node: CanvasItem) -> void:
	var target_alpha := node.modulate.a
	node.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	if node is Control:
		var control := node as Control
		var anchored := control.anchor_right > control.anchor_left or control.anchor_bottom > control.anchor_top
		if not anchored:
			var target_pos := control.position
			control.position.x += 36.0
			tw.tween_property(control, "position", target_pos, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", target_alpha, 0.22)

func _fill_lang() -> void:
	var row := get_node_or_null("LangSwitch") as HBoxContainer
	if row == null:
		return
	for code in ["en", "ru"]:
		var button := Button.new()
		button.name = code.to_upper()
		button.text = code.to_upper()
		button.custom_minimum_size = Vector2(88, 44)
		button.focus_mode = Control.FOCUS_ALL
		var locale_code: String = code
		button.pressed.connect(_set_lang.bind(locale_code))
		ThemeLib.react(button)
		row.add_child(button)

func _set_lang(code: String) -> void:
	Settings.set_value("game", "locale", code)
	show_page(_page)

func _sync_lang() -> void:
	var row := get_node_or_null("LangSwitch")
	if row == null:
		return
	row.visible = _page == "home"
	var locale := str(Settings.get_value("game", "locale", "en"))
	for code in ["en", "ru"]:
		var button := row.get_node_or_null(code.to_upper()) as Button
		if button == null:
			continue
		if locale.begins_with(code):
			button.add_theme_color_override("font_color", Color(0.95, 0.62, 0.22))
		else:
			button.remove_theme_color_override("font_color")
	row.move_to_front()

func _raise_chrome() -> void:
	var fade := get_node_or_null("FlightFade")
	if fade != null:
		fade.move_to_front()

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
	ThemeLib.react(button)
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
