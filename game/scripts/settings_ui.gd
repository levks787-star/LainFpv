extends Control

signal closed

const ThemeLib = preload("res://scripts/ui_theme.gd")
const Layout = preload("res://scripts/osd_layout.gd")

var _cat := "radio"
var _cal_active := false
var _cal_left := 0.0
var _seen_min := {}
var _seen_max := {}
var _content: VBoxContainer
var _preview: Label
var _joy_lock := false
var _warm := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ThemeLib.apply(self)
	rebuild()

func rebuild() -> void:
	for child in get_children():
		child.free()
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.015, 0.5)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var side := VBoxContainer.new()
	side.position = Vector2(48, 28)
	side.size = Vector2(280, 840)
	side.custom_minimum_size = Vector2(280, 0)
	add_child(side)
	var title := Label.new()
	title.text = tr("menu_settings")
	title.add_theme_font_size_override("font_size", 32)
	side.add_child(title)
	var cats := [
		["radio", "set_radio"],
		["rates", "set_rates"],
		["camera", "set_camera"],
		["osd", "set_osd"],
		["video", "set_video"],
		["audio", "set_audio"],
		["graphics", "set_graphics"],
		["language", "set_language"],
	]
	for item in cats:
		var button := Button.new()
		button.text = tr(item[1])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_ALL
		var cat_name: String = str(item[0])
		button.set_meta("cat", cat_name)
		if cat_name == _cat:
			button.add_theme_color_override("font_color", Color(0.62, 0.95, 0.55))
		button.pressed.connect(_select_cat.bind(cat_name))
		ThemeLib.react(button)
		side.add_child(button)
	var back := Button.new()
	back.text = tr("menu_back")
	back.focus_mode = Control.FOCUS_ALL
	back.pressed.connect(func(): closed.emit())
	ThemeLib.react(back)
	side.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(360, 28)
	scroll.size = Vector2(1180, 840)
	scroll.custom_minimum_size = Vector2(1180, 840)
	add_child(scroll)
	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(1100, 0)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	_build_cat()
	if _warm:
		modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD)
	_warm = true
	var frame := Control.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_script(load("res://scripts/osd_frame.gd"))
	add_child(frame)
	var focus_btn: Control = null
	for child in side.get_children():
		if child is Button and child.has_meta("cat") and str(child.get_meta("cat")) == _cat:
			focus_btn = child
	if focus_btn == null and side.get_child_count() > 1:
		var fallback := side.get_child(1)
		if fallback is Control:
			focus_btn = fallback
	if focus_btn != null:
		focus_btn.call_deferred("grab_focus")

func _select_cat(cat: String) -> void:
	_cat = cat
	_cal_active = false
	call_deferred("rebuild")

func _build_cat() -> void:
	match _cat:
		"radio":
			_build_radio()
		"rates":
			_build_rates()
		"camera":
			_build_camera()
		"osd":
			_build_osd()
		"video":
			_build_video()
		"audio":
			_build_audio()
		"graphics":
			_build_graphics()
		"language":
			_build_language()

func _build_radio() -> void:
	_heading("set_radio")
	var detected := Label.new()
	detected.name = "RadioName"
	var shown := str(Settings.get_value("radio", "device_name", ""))
	if shown == "":
		shown = tr("no_radio")
	detected.text = tr("radio_detected") % shown
	detected.add_theme_font_size_override("font_size", 20)
	_content.add_child(detected)
	_check("render_full", "graphics", "full_map", true)
	for axis_name in ["roll", "pitch", "yaw", "throttle"]:
		_radio_row(axis_name)
	_slider(tr("deadband"), float(Settings.get_value("radio", "deadband", 0.04)), 0.0, 0.2, 0.005, func(v): Settings.set_value("radio", "deadband", v))
	var pause_row := HBoxContainer.new()
	var pause_label := Label.new()
	pause_label.text = tr("pause_button")
	pause_label.custom_minimum_size = Vector2(220, 0)
	var pause_spin := SpinBox.new()
	pause_spin.min_value = 0
	pause_spin.max_value = 15
	pause_spin.step = 1
	pause_spin.rounded = true
	pause_spin.value = int(Settings.get_value("radio", "pause_button", 1))
	pause_spin.value_changed.connect(func(v): Settings.set_value("radio", "pause_button", int(v)))
	pause_row.add_child(pause_label)
	pause_row.add_child(pause_spin)
	_content.add_child(pause_row)
	var hint := Label.new()
	hint.text = tr("calibrate_hint")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(hint)
	var cal := Button.new()
	cal.text = tr("calibrate")
	cal.pressed.connect(_start_cal)
	ThemeLib.react(cal)
	_content.add_child(cal)
	var factory := Button.new()
	factory.text = tr("radio_factory")
	factory.pressed.connect(func():
		Settings.reset_radio()
		call_deferred("rebuild")
	)
	ThemeLib.react(factory)
	_content.add_child(factory)
	_preview = Label.new()
	_preview.text = tr("no_radio")
	_content.add_child(_preview)

func _build_rates() -> void:
	_heading("set_rates")
	var path := Settings.preset_path()
	var who := Label.new()
	who.text = tr(_label_for(path))
	_content.add_child(who)
	var id := path.get_file().get_basename()
	for axis_name in ["roll", "pitch", "yaw"]:
		var block := Label.new()
		block.text = tr("axis_" + axis_name)
		block.add_theme_font_size_override("font_size", 22)
		_content.add_child(block)
		var readout := Label.new()
		_content.add_child(readout)
		var fields := {"rc": [0.2, 2.2, 0.01], "super": [0.0, 0.95, 0.01], "expo": [0.0, 1.0, 0.01]}
		for field in ["rc", "super", "expo"]:
			var field_name: String = str(field)
			var limits: Array = fields[field_name]
			var current := Settings.rate_of(path, axis_name, field_name)
			var section := "rates_" + id
			var key: String = axis_name + "_" + field_name
			_slider(tr("rate_" + field_name), current, float(limits[0]), float(limits[1]), float(limits[2]), _on_rate.bind(section, key, readout, path, axis_name))
		_show_rate(readout, path, axis_name)

func _show_rate(label: Label, path: String, axis_name: String) -> void:
	var dps := DroneBody.preview_full_stick_dps(
		Settings.rate_of(path, axis_name, "rc"),
		Settings.rate_of(path, axis_name, "super"),
		Settings.rate_of(path, axis_name, "expo"))
	label.text = "%s  %.0f °/s" % [tr("rate_max"), dps]

func _build_camera() -> void:
	_heading("set_camera")
	_slider(tr("cam_fov"), float(Settings.get_value("camera", "fov", 115.0)), 90.0, 160.0, 1.0, func(v): Settings.set_value("camera", "fov", v))
	_slider(tr("cam_uptilt"), float(Settings.get_value("camera", "uptilt", 35.0)), 0.0, 60.0, 1.0, func(v): Settings.set_value("camera", "uptilt", v))

func _build_osd() -> void:
	_heading("set_osd")
	var edit := Button.new()
	edit.text = tr("osd_edit")
	edit.focus_mode = Control.FOCUS_ALL
	edit.pressed.connect(_open_osd_editor)
	ThemeLib.react(edit)
	_content.add_child(edit)
	_osd_flag("osd_name", "name", "name", true)
	_osd_flag("osd_sticks", "sticks", "sticks", true)
	_osd_flag("osd_speed", "speed", "speed", true)
	_osd_flag("osd_angle", "angle", "angle", true)
	_check("osd_trail", "osd", "trail", true)
	_osd_flag("osd_debug", "debug", "debug", false)

func _osd_flag(label_key: String, settings_key: String, kind: String, fallback: bool) -> void:
	var box := CheckBox.new()
	box.text = tr(label_key)
	box.button_pressed = Layout.kind_visible(kind, Settings.on("osd", settings_key, fallback))
	box.focus_mode = Control.FOCUS_ALL
	box.toggled.connect(func(on: bool):
		Settings.set_value("osd", settings_key, on)
		Layout.set_kind_visible(kind, on)
	)
	_content.add_child(box)

func _open_osd_editor() -> void:
	var host: Node = get_parent()
	if host == null:
		host = self
	var tree := get_tree()
	if tree != null:
		var sim := tree.get_first_node_in_group("sim")
		if sim != null:
			var pause := sim.find_child("PauseMenu", true, false)
			if pause != null:
				host = pause
				pause.visible = true
				var root = pause.get("_root")
				if root is CanvasItem:
					root.visible = false
	if host.get_node_or_null("OsdEditor") != null:
		return
	visible = false
	var editor_script: Script = load("res://scripts/osd_editor.gd")
	var editor: Node = editor_script.new()
	editor.name = "OsdEditor"
	editor.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(editor)
	editor.call("open", self)

func _build_video() -> void:
	_heading("set_video")
	_check("fx_jitter", "video", "jitter", true)
	_check("fx_wobble", "video", "wobble", true)
	_check("fx_shutter", "video", "shutter", true)
	_check("fx_exposure", "video", "exposure", true)
	_check("fx_noise", "video", "noise", true)
	_check("fx_analog", "video", "analog", false)

func _build_audio() -> void:
	_heading("set_audio")
	_slider(tr("vol_master"), float(Settings.get_value("audio", "master", 0.8)), 0.0, 1.0, 0.01, func(v): Settings.set_value("audio", "master", v))
	_slider(tr("vol_motors"), float(Settings.get_value("audio", "motors", 0.7)), 0.0, 1.0, 0.01, func(v): Settings.set_value("audio", "motors", v))
	var motor_note := Label.new()
	motor_note.text = tr("audio_motors")
	motor_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	motor_note.custom_minimum_size = Vector2(720, 0)
	_content.add_child(motor_note)
	_slider(tr("vol_ambient"), float(Settings.get_value("audio", "ambient", 0.5)), 0.0, 1.0, 0.01, func(v): Settings.set_value("audio", "ambient", v))
	_slider(tr("vol_ui"), float(Settings.get_value("audio", "ui", 0.55)), 0.0, 1.0, 0.01, func(v): Settings.set_value("audio", "ui", v))

func _build_graphics() -> void:
	_heading("set_graphics")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var current := str(Settings.get_value("graphics", "preset", "medium"))
	for id in ["low", "medium", "high", "ultra"]:
		var button := Button.new()
		var preset_id: String = str(id)
		button.name = "Gfx" + preset_id.capitalize()
		button.text = ("> " if current == preset_id else "") + tr("gfx_" + preset_id)
		button.focus_mode = Control.FOCUS_ALL
		button.custom_minimum_size = Vector2(148, 44)
		if current == preset_id:
			button.add_theme_color_override("font_color", Color(0.62, 0.95, 0.55))
		button.pressed.connect(_on_gfx_preset.bind(preset_id))
		ThemeLib.react(button)
		row.add_child(button)
	_content.add_child(row)
	_slider(tr("gfx_scale"), float(Settings.get_value("graphics", "scale", 1.0)), 0.5, 1.0, 0.05, func(v): Settings.set_value("graphics", "scale", v))
	_check("gfx_shadows", "graphics", "shadows", true)
	_check("gfx_ssao", "graphics", "ssao", true)
	_check("gfx_glow", "graphics", "glow", true)
	_check("gfx_fog", "graphics", "fog", true)
	_check("gfx_vsync", "graphics", "vsync", true)
	_check("render_full", "graphics", "full_map", true)
	var cap := int(Settings.get_value("graphics", "fps_cap", 0))
	_slider(tr("gfx_fps"), float(cap), 0.0, 240.0, 10.0, func(v): Settings.set_value("graphics", "fps_cap", int(v)))
	var note := Label.new()
	note.text = tr("gfx_fps_off")
	_content.add_child(note)

func _on_gfx_preset(id: String) -> void:
	Settings.apply_graphics_preset(id)
	call_deferred("rebuild")

func _build_language() -> void:
	_heading("set_language")
	var en := Button.new()
	en.text = tr("lang_en")
	en.pressed.connect(func():
		Settings.set_value("game", "locale", "en")
		call_deferred("rebuild")
	)
	ThemeLib.react(en)
	var ru := Button.new()
	ru.text = tr("lang_ru")
	ru.pressed.connect(func():
		Settings.set_value("game", "locale", "ru")
		call_deferred("rebuild")
	)
	ThemeLib.react(ru)
	_content.add_child(en)
	_content.add_child(ru)

func _radio_row(axis_name: String) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = tr("axis_" + axis_name)
	label.custom_minimum_size = Vector2(120, 0)
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.max_value = 7
	spin.step = 1
	spin.rounded = true
	spin.value = int(Settings.get_value("radio", "axis_" + axis_name, 0))
	spin.custom_minimum_size = Vector2(120, 0)
	spin.value_changed.connect(_on_axis.bind(axis_name))
	var invert := CheckBox.new()
	invert.text = tr("invert")
	invert.button_pressed = Settings.on("radio", "invert_" + axis_name, false)
	invert.toggled.connect(_on_invert.bind(axis_name))
	row.add_child(label)
	row.add_child(spin)
	row.add_child(invert)
	_content.add_child(row)

func _on_axis(value: float, axis_name: String) -> void:
	Settings.set_value("radio", "axis_" + axis_name, int(value))

func _on_invert(value: bool, axis_name: String) -> void:
	Settings.set_value("radio", "invert_" + axis_name, value)

func _on_rate(value: float, section: String, key: String, readout: Label, path: String, axis_name: String) -> void:
	Settings.set_value(section, key, value)
	_show_rate(readout, path, axis_name)

func _on_flag(value: bool, section: String, key: String) -> void:
	Settings.set_value(section, key, value)

func _heading(key: String) -> void:
	var label := Label.new()
	label.text = tr(key)
	label.add_theme_font_size_override("font_size", 28)
	_content.add_child(label)

func _check(label_key: String, section: String, key: String, fallback: bool) -> void:
	var box := CheckBox.new()
	box.text = tr(label_key)
	box.button_pressed = Settings.on(section, key, fallback)
	box.toggled.connect(_on_flag.bind(section, key))
	_content.add_child(box)

func _slider(label_text: String, value: float, mn: float, mx: float, step: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(220, 0)
	var slider := HSlider.new()
	slider.min_value = mn
	slider.max_value = mx
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(220, 24)
	var readout := Label.new()
	readout.custom_minimum_size = Vector2(72, 0)
	readout.text = _fmt(value, step)
	slider.value_changed.connect(func(v):
		readout.text = _fmt(v, step)
		on_change.call(v)
	)
	row.add_child(label)
	row.add_child(slider)
	row.add_child(readout)
	_content.add_child(row)

func _fmt(value: float, step: float) -> String:
	if step >= 1.0:
		return str(int(round(value)))
	return "%.2f" % value

func _label_for(path: String) -> String:
	for item in Settings.drone_list():
		if typeof(item) == TYPE_DICTIONARY and str(item.get("file", "")) == path:
			return str(item.get("label_key", "preset_5inch"))
	return "preset_5inch"

func _start_cal() -> void:
	if get_node_or_null("RadioWizard") != null:
		return
	var wizard: Node = load("res://scripts/radio_wizard.gd").new()
	wizard.name = "RadioWizard"
	add_child(wizard)
	wizard.saved.connect(func(): call_deferred("rebuild"))

func _process(delta: float) -> void:
	if _cat != "radio" or _preview == null:
		return
	var device := Settings.connected_device()
	if device < 0:
		_preview.text = tr("no_radio")
		_cal_active = false
		return
	if _cal_active:
		_cal_left -= delta
		for axis_name in ["roll", "pitch", "yaw", "throttle"]:
			var idx := int(Settings.get_value("radio", "axis_" + axis_name, 0))
			var raw := Input.get_joy_axis(device, idx)
			_seen_min[axis_name] = minf(float(_seen_min.get(axis_name, raw)), raw)
			_seen_max[axis_name] = maxf(float(_seen_max.get(axis_name, raw)), raw)
		_preview.text = tr("calibrate") + "  %.1f" % maxf(_cal_left, 0.0)
		if _cal_left <= 0.0:
			_finish_cal(device)
			return
	var parts := PackedStringArray()
	for axis_name in ["roll", "pitch", "yaw", "throttle"]:
		var idx := int(Settings.get_value("radio", "axis_" + axis_name, 0))
		var raw := Input.get_joy_axis(device, idx)
		var mapped := Settings.map_stick(axis_name, raw, axis_name == "throttle")
		parts.append("%s %+.2f" % [tr("axis_" + axis_name), mapped])
	if not _cal_active:
		_preview.text = tr("preview") + "  " + "   ".join(parts)

func _finish_cal(device: int) -> void:
	_cal_active = false
	for axis_name in ["roll", "pitch", "yaw", "throttle"]:
		var idx := int(Settings.get_value("radio", "axis_" + axis_name, 0))
		var center := Input.get_joy_axis(device, idx)
		Settings.set_value("cal_" + axis_name, "min", float(_seen_min.get(axis_name, -1.0)), false)
		Settings.set_value("cal_" + axis_name, "max", float(_seen_max.get(axis_name, 1.0)), false)
		Settings.set_value("cal_" + axis_name, "center", center, false)
	Settings.set_value("radio", "device", int(Settings.get_value("radio", "device", -1)))
	_preview.text = tr("cal_save")
