extends Control

const ThemeLib = preload("res://scripts/ui_theme.gd")
const Stage = preload("res://scripts/menu_stage.gd")

var _page := "home"
var _joy_lock := false
var _btn_was := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	ThemeLib.apply(self)
	if _has("--settings-test"):
		return
	if _has("--sound-sample"):
		var sample_script: Script = load("res://scripts/motor_sample.gd")
		var sample: Node = sample_script.new()
		add_child(sample)
		sample.call("start")
		return
	if _has("--race-test"):
		var race_data = preload("res://scripts/courses.gd")
		var race_ok: bool = race_data.self_test()
		print("RACE PASS" if race_ok else "RACE FAIL")
		get_tree().quit(0 if race_ok else 1)
		return
	if _has("--weather-test"):
		var weather_data = preload("res://scripts/weather.gd")
		var weather_ok: bool = weather_data.self_test()
		print("WEATHER PASS" if weather_ok else "WEATHER FAIL")
		get_tree().quit(0 if weather_ok else 1)
		return
	if _has("--osd-test"):
		var osd_data = preload("res://scripts/osd_layout.gd")
		var osd_ok: bool = osd_data.self_test()
		print("OSD PASS" if osd_ok else "OSD FAIL")
		get_tree().quit(0 if osd_ok else 1)
		return
	if not _has("--race-shot"):
		Settings.set_value("game", "race", "", false)
	var look := _arg_value("--look-shot")
	var osd_shot := _arg_value("--osd-shot")
	if not (_has("--self-test") or _has("--bench") or _has("--map-test") or _has("--compare-shots") or _has("--grass-shots") or _has("--trail-shot") or _has("--race-shot") or look != "" or osd_shot != ""):
		Stage.attach(self)
		_fill_lang()
	if _has("--shots"):
		var capture_script: Script = load("res://scripts/capture_ui.gd")
		var capture: Node = capture_script.new()
		add_child(capture)
		capture.call("start", self)
		return
	if _has("--race-shot"):
		Settings.set_value("game", "map", "yard", false)
		Settings.set_value("game", "laps", 3, false)
		Settings.set_value("game", "race", "yard_hall", false)
	if look != "":
		Settings.set_value("game", "map", "yard", false)
		Settings.set_value("game", "race", "", false)
		Settings.set_value("video", "noise", false, false)
		var sky := "day"
		if look == "sunset" or look == "overcast" or look == "rain" or look == "night":
			sky = look
		Settings.set_value("game", "weather", sky, false)
	if osd_shot != "":
		Settings.set_value("game", "map", "yard", false)
		Settings.set_value("game", "race", "", false)
		Settings.set_value("video", "noise", false, false)
		Settings.set_value("video", "analog", false, false)
		Settings.set_value("game", "weather", "day", false)
	if _has("--self-test") or _has("--bench") or _has("--map-test") or _has("--compare-shots") or _has("--grass-shots") or _has("--trail-shot") or _has("--race-shot") or look != "" or osd_shot != "":
		call_deferred("_go_flight")
		return
	if _has("--map-shot"):
		var map_capture: Script = load("res://scripts/capture_ui.gd")
		var map_node: Node = map_capture.new()
		add_child(map_node)
		map_node.call("start_maps", self)
		return
	if _has("--trail-menu"):
		var trail_capture: Script = load("res://scripts/capture_trail.gd")
		var trail_node: Node = trail_capture.new()
		trail_node.add_to_group("capture")
		add_child(trail_node)
		trail_node.call("start_menu", self)
		return
	if _has("--audio-shot"):
		var audio_capture: Script = load("res://scripts/capture_menu.gd")
		var audio_node: Node = audio_capture.new()
		audio_node.add_to_group("capture")
		add_child(audio_node)
		audio_node.call("start_audio", self)
		return
	if _has("--menu-shots"):
		var menu_capture: Script = load("res://scripts/capture_menu.gd")
		var menu_node: Node = menu_capture.new()
		menu_node.add_to_group("capture")
		add_child(menu_node)
		menu_node.call("start", self)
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
	match page:
		"home":
			_home()
		"drones":
			_drones()
		"maps":
			_maps()
		"race":
			_race()
		"weather":
			_weather()
		"settings":
			_settings()
	for child in get_children():
		if child.is_in_group("capture") or child.is_in_group("chrome"):
			continue
		if child is CanvasItem:
			_animate_in(child)
	_sync_lang()
	_glitch()
	_raise_chrome()

func _home() -> void:
	var logo := Control.new()
	logo.name = "Logo"
	logo.position = Vector2(88, 42)
	logo.custom_minimum_size = Vector2(520, 72)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	_logo_ghost(logo, "LogoR", Vector2(3, 0), Color(1.0, 0.22, 0.12, 0.9))
	_logo_ghost(logo, "LogoB", Vector2(-3, 1), Color(0.2, 0.72, 1.0, 0.82))
	var front := _label("LainFpv", 52, Vector2.ZERO, logo)
	front.name = "LogoFront"
	var rule := ColorRect.new()
	rule.color = Color(0.62, 0.95, 0.55, 0.85)
	rule.position = Vector2(96, 118)
	rule.size = Vector2(210, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)
	var sub := _label(tr("menu_sub"), 18, Vector2(96, 128))
	sub.modulate = Color(0.7, 0.86, 0.68)
	var items := [
		["Fly", "menu_fly", _fly_free],
		["Drone", "menu_drone", func(): call_deferred("show_page", "drones")],
		["Map", "menu_map", func(): call_deferred("show_page", "maps")],
		["Weather", "menu_weather", func(): call_deferred("show_page", "weather")],
		["Race", "menu_race", func(): call_deferred("show_page", "race")],
		["Settings", "menu_settings", func(): call_deferred("show_page", "settings")],
		["Quit", "menu_quit", func(): get_tree().quit()],
	]
	var previous: Button = null
	for i in items.size():
		var button := _action(items[i][0], tr(items[i][1]), Vector2(88, 176 + i * 60), Vector2(420, 50), items[i][2])
		if previous != null:
			previous.focus_neighbor_bottom = button.get_path()
			button.focus_neighbor_top = previous.get_path()
		previous = button
	var hint := _label(tr("menu_nav"), 14, Vector2(96, 176 + items.size() * 60 + 8))
	hint.modulate = Color(0.62, 0.78, 0.6)
	hint.custom_minimum_size = Vector2(460, 40)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	var back := _action("Back", tr("menu_back"), Vector2(96, 160 + index * 76 + 12), Vector2(280, 50), func(): show_page("home"))
	if previous != null:
		previous.focus_neighbor_bottom = back.get_path()
		back.focus_neighbor_top = previous.get_path()
	var first_drone := get_node_or_null("Drone0") as Button
	if first_drone != null:
		first_drone.call_deferred("grab_focus")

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
			var desc := _label(tr(desc_key), 16, Vector2(100, y + 60))
			desc.modulate = Color(0.68, 0.82, 0.66)
			desc.custom_minimum_size = Vector2(520, 40)
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	var back := _action("Back", tr("menu_back"), Vector2(96, 160 + index * 160), Vector2(280, 50), func(): show_page("home"))
	if previous != null:
		previous.focus_neighbor_bottom = back.get_path()
		back.focus_neighbor_top = previous.get_path()
	var first_map := get_node_or_null("Map0") as Button
	if first_map != null:
		first_map.call_deferred("grab_focus")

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

func _weather() -> void:
	_label(tr("weather_title"), 40, Vector2(96, 48))
	var note := _label(tr("weather_note"), 16, Vector2(96, 108))
	note.custom_minimum_size = Vector2(760, 40)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.modulate = Color(0.68, 0.84, 0.66)
	var now := str(Settings.get_value("game", "weather", "day"))
	var ids: Array[String] = ["day", "sunset", "overcast", "rain", "night"]
	var previous: Button = null
	for index in ids.size():
		var id := ids[index]
		var mark := "●  " if id == now else ""
		var button := _action("Sky%d" % index, mark + tr("weather_" + id), Vector2(96, 168 + index * 64), Vector2(420, 52), _pick_weather.bind(id))
		if previous != null:
			previous.focus_neighbor_bottom = button.get_path()
			button.focus_neighbor_top = previous.get_path()
		previous = button
	var back := _action("Back", tr("menu_back"), Vector2(96, 168 + ids.size() * 64 + 8), Vector2(280, 50), func(): show_page("home"))
	if previous != null:
		previous.focus_neighbor_bottom = back.get_path()
		back.focus_neighbor_top = previous.get_path()
	var first := get_node_or_null("Sky0") as Button
	if first != null:
		first.call_deferred("grab_focus")

func _pick_weather(id: String) -> void:
	Settings.set_value("game", "weather", id)
	call_deferred("show_page", "weather")

func _fly_free() -> void:
	Settings.set_value("game", "race", "", false)
	_go_flight()

func _race() -> void:
	var data = preload("res://scripts/courses.gd")
	_label(tr("race_title"), 40, Vector2(96, 48))
	var rule := _label(tr("race_back_rule"), 16, Vector2(96, 108))
	rule.custom_minimum_size = Vector2(720, 44)
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.modulate = Color(0.68, 0.84, 0.66)
	var laps_now := int(Settings.get_value("game", "laps", 3))
	var previous: Button = null
	for i in [1, 3, 5]:
		var mark := "●  " if i == laps_now else ""
		var button := _action("Laps%d" % i, "%s%s %d" % [mark, tr("race_laps"), i], Vector2(96 + int(i / 2) * 220, 168), Vector2(200, 48), _pick_laps.bind(i))
		if previous != null:
			previous.focus_neighbor_right = button.get_path()
			button.focus_neighbor_left = previous.get_path()
		previous = button
	var map_id := str(Settings.get_value("game", "map", "yard"))
	var tracks: Array = data.for_map(map_id)
	var above: Button = previous
	for index in tracks.size():
		var id := str(tracks[index])
		var spec: Dictionary = data.track(id)
		var button := _action("Track%d" % index, tr(str(spec.get("label", ""))), Vector2(96, 240 + index * 64), Vector2(560, 52), _launch_race.bind(id))
		if above != null:
			above.focus_neighbor_bottom = button.get_path()
			button.focus_neighbor_top = above.get_path()
		above = button
	var back := _action("Back", tr("menu_back"), Vector2(96, 240 + tracks.size() * 64 + 12), Vector2(280, 50), func(): show_page("home"))
	if above != null:
		above.focus_neighbor_bottom = back.get_path()
		back.focus_neighbor_top = above.get_path()
	var first := get_node_or_null("Track0") as Button
	if first != null:
		first.call_deferred("grab_focus")
	else:
		back.call_deferred("grab_focus")

func _pick_laps(count: int) -> void:
	Settings.set_value("game", "laps", count)
	call_deferred("show_page", "race")

func _launch_race(id: String) -> void:
	Settings.set_value("game", "race", id, false)
	_go_flight()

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

func _glitch() -> void:
	var audio := get_node_or_null("/root/UiAudio")
	if audio != null and audio.has_method("burst"):
		audio.call("burst")
	var rig := get_node_or_null("BackdropRig")
	if rig != null and rig.has_method("punch"):
		rig.call("punch")
	var rect := get_node_or_null("Glitch") as ColorRect
	if rect == null or not (rect.material is ShaderMaterial):
		return
	rect.move_to_front()
	var mat := rect.material as ShaderMaterial
	mat.set_shader_parameter("amount", 1.0)
	var tw := create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("amount", v), 1.0, 0.0, 0.16)

func _animate_in(node: CanvasItem) -> void:
	var target_alpha := node.modulate.a
	node.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(node, "modulate:a", target_alpha, 0.12)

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
			button.add_theme_color_override("font_color", Color(0.62, 0.95, 0.55))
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
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 20)
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(on_press)
	ThemeLib.react(button)
	add_child(button)
	return button

func _logo_ghost(parent: Control, node_name: String, pos: Vector2, tint: Color) -> void:
	var label := _label("LainFpv", 52, pos, parent)
	label.name = node_name
	label.modulate = tint

func _label(text: String, font_size: int, pos: Vector2, parent: Node = null) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	if parent == null:
		add_child(label)
	else:
		parent.add_child(label)
	return label

func _mass_grams(path: String) -> int:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return 0
	return int(round(float(parsed.get("mass_kg", 0.0)) * 1000.0))

func _process(_delta: float) -> void:
	_place_cursor()
	_jitter_logo()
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

func _place_cursor() -> void:
	var cursor := get_node_or_null("Cursor") as Label
	if cursor == null:
		return
	var focus := get_viewport().gui_get_focus_owner()
	var blink := int(Time.get_ticks_msec()) % 640 < 380
	if focus == null or not (focus is Control) or not is_ancestor_of(focus):
		cursor.visible = false
		return
	var rect := (focus as Control).get_global_rect()
	cursor.global_position = rect.position + Vector2(-26, rect.size.y * 0.5 - 14)
	cursor.visible = blink

func _jitter_logo() -> void:
	var red := get_node_or_null("Logo/LogoR") as Label
	if red == null:
		return
	var kick := 0.0
	if int(Time.get_ticks_msec()) % 1900 < 80:
		kick = 4.0
	red.position.x = 3.0 + kick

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

func _arg_value(flag: String) -> String:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if str(args[i]) == flag and i + 1 < args.size():
			return str(args[i + 1])
	return ""

func _has(flag: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == flag:
			return true
	for arg in OS.get_cmdline_args():
		if arg == flag:
			return true
	return false
