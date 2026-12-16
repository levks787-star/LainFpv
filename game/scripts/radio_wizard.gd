extends Control

const RadioLib = preload("res://scripts/radio.gd")
const ThemeLib = preload("res://scripts/ui_theme.gd")

const STEP_IDS: Array[String] = [
	"center", "throttle", "yaw", "pitch", "roll", "circle", "dead", "arm", "mode", "done",
]

var step := 0
var centers := PackedFloat32Array()
var draft := {}
var _stable := 0.0
var _held := -1
var _hold_t := 0.0
var _demo := false
var _demo_axes := PackedFloat32Array()
var _buttons_seen := {}

signal saved
signal cancelled

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	ThemeLib.apply(self)
	centers.resize(8)
	_demo_axes.resize(8)
	_reset_draft()
	_build()

func show_demo(which: String) -> void:
	_demo = true
	_demo_axes = PackedFloat32Array([0.15, -0.72, 0.05, 0.4, 0, 0, 0, 0])
	centers = PackedFloat32Array([0.02, 0.0, 0.01, -0.03, 0, 0, 0, 0])
	draft["axis_roll"] = 0
	draft["axis_pitch"] = 1
	draft["axis_throttle"] = 2
	draft["axis_yaw"] = 3
	draft["invert_throttle"] = true
	draft["min_roll"] = -0.9
	draft["max_roll"] = 0.92
	draft["center_roll"] = 0.02
	if which == "result":
		step = STEP_IDS.size() - 1
	elif which == "throttle":
		step = 1
	else:
		step = 0
	_build()

func _reset_draft() -> void:
	draft = RadioLib.default_axes("aetr")
	draft["order"] = "aetr"
	draft["deadband"] = float(Settings.get_value("radio", "deadband", 0.04))
	draft["arm_button"] = int(Settings.get_value("radio", "reset_button", 0))
	draft["mode_button"] = int(Settings.get_value("radio", "pause_button", 1))
	for channel in RadioLib.CHANNELS:
		draft["axis_" + channel] = int(draft.get(channel, 0))
		draft["invert_" + channel] = Settings.on("radio", "invert_" + channel, false)
		draft["min_" + channel] = -1.0
		draft["center_" + channel] = 0.0
		draft["max_" + channel] = 1.0

func _build() -> void:
	for child in get_children():
		child.free()
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.015, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var title := _label(tr("calib_title"), 36, Vector2(80, 36))
	title.name = "WizardTitle"
	var which := _label(tr("calib_" + STEP_IDS[step]), 22, Vector2(80, 96))
	which.name = "WizardStep"
	which.custom_minimum_size = Vector2(900, 70)
	which.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var device := _label(_device_line(), 18, Vector2(80, 170))
	device.name = "WizardDevice"
	_bars()
	if step >= STEP_IDS.size() - 1:
		_manual()
	var row := HBoxContainer.new()
	row.position = Vector2(80, 760)
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	_button(row, tr("calib_back"), _back)
	_button(row, tr("calib_next"), _advance)
	_button(row, tr("calib_save"), _save)
	_button(row, tr("calib_cancel"), _cancel)
	_button(row, tr("calib_reset"), _factory)

func _device_line() -> String:
	if _demo:
		return "Radiomaster Pocket (EdgeTX)"
	RadioLib.refresh()
	if RadioLib.active_name == "":
		return tr("no_radio")
	return RadioLib.active_name

func _bars() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(80, 230)
	box.custom_minimum_size = Vector2(520, 0)
	box.name = "WizardBars"
	add_child(box)
	for channel in RadioLib.CHANNELS:
		var raw := _channel_raw(channel)
		var line := Label.new()
		line.name = "Bar" + channel
		line.text = "%s  %+.2f" % [tr("axis_" + channel), raw]
		line.add_theme_font_size_override("font_size", 20)
		box.add_child(line)
		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(40 + clampf(absf(raw), 0.0, 1.0) * 280.0, 10)
		bar.color = Color(0.62, 0.95, 0.55)
		box.add_child(bar)
	var sticks := Label.new()
	sticks.name = "StickPreview"
	sticks.text = _stick_text()
	sticks.add_theme_font_size_override("font_size", 18)
	box.add_child(sticks)

func _manual() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(680, 230)
	box.name = "WizardManual"
	add_child(box)
	for channel in RadioLib.CHANNELS:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = tr("axis_" + channel)
		label.custom_minimum_size = Vector2(120, 0)
		var spin := SpinBox.new()
		spin.min_value = 0
		spin.max_value = 7
		spin.step = 1
		spin.rounded = true
		spin.value = int(draft.get("axis_" + channel, 0))
		var channel_name := channel
		spin.value_changed.connect(func(v): draft["axis_" + channel_name] = int(v))
		var invert := CheckBox.new()
		invert.text = tr("invert")
		invert.button_pressed = bool(draft.get("invert_" + channel, false))
		invert.toggled.connect(func(on): draft["invert_" + channel_name] = on)
		row.add_child(label)
		row.add_child(spin)
		row.add_child(invert)
		box.add_child(row)
	var order := HBoxContainer.new()
	_button(order, "AETR", func(): _set_order("aetr"))
	_button(order, "TAER", func(): _set_order("taer"))
	box.add_child(order)

func _set_order(order: String) -> void:
	var axes := RadioLib.default_axes(order)
	draft["order"] = order
	for channel in RadioLib.CHANNELS:
		draft["axis_" + channel] = int(axes[channel])
		draft["invert_" + channel] = false
	_build()

func _process(delta: float) -> void:
	if _demo:
		return
	var raw := _read_raw()
	var id := STEP_IDS[step]
	if id == "center":
		if _stable_axes(raw):
			_stable += delta
		else:
			_stable = 0.0
		if _stable > 0.7:
			centers = raw.duplicate()
			_remember_centers()
			_advance()
	elif id == "throttle" or id == "yaw" or id == "pitch" or id == "roll":
		_detect_axis(id, raw, delta)
	elif id == "circle":
		_expand(raw)
	elif id == "arm" or id == "mode":
		_detect_button(id)
	_paint_live()

func _detect_axis(channel: String, raw: PackedFloat32Array, delta: float) -> void:
	var best := -1
	var mag := 0.35
	for i in mini(raw.size(), centers.size()):
		var delta_axis := absf(raw[i] - centers[i])
		if delta_axis > mag:
			mag = delta_axis
			best = i
	if best < 0:
		_held = -1
		_hold_t = 0.0
		return
	if best != _held:
		_held = best
		_hold_t = 0.0
		return
	_hold_t += delta
	if _hold_t < 0.18:
		return
	draft["axis_" + channel] = best
	var signed := raw[best] - centers[best]
	draft["invert_" + channel] = signed < 0.0
	draft["min_" + channel] = minf(raw[best], centers[best])
	draft["max_" + channel] = maxf(raw[best], centers[best])
	_advance()

func _expand(raw: PackedFloat32Array) -> void:
	for channel in RadioLib.CHANNELS:
		var axis := int(draft.get("axis_" + channel, 0))
		if axis < 0 or axis >= raw.size():
			continue
		draft["min_" + channel] = minf(float(draft.get("min_" + channel, raw[axis])), raw[axis])
		draft["max_" + channel] = maxf(float(draft.get("max_" + channel, raw[axis])), raw[axis])

func _detect_button(which: String) -> void:
	var index := RadioLib.active_index
	if index < 0:
		return
	for button in 16:
		var down := Input.is_joy_button_pressed(index, button)
		var was := bool(_buttons_seen.get(button, false))
		if down and not was:
			if which == "arm":
				draft["arm_button"] = button
			else:
				draft["mode_button"] = button
			_advance()
			return
		_buttons_seen[button] = down

func _read_raw() -> PackedFloat32Array:
	if _demo:
		return _demo_axes
	var out := PackedFloat32Array()
	out.resize(8)
	var index := RadioLib.active_index
	for i in 8:
		out[i] = RadioLib.raw_axis(index, i)
	return out

func _channel_raw(channel: String) -> float:
	var axis := int(draft.get("axis_" + channel, 0))
	var raw := _read_raw()
	if axis < 0 or axis >= raw.size():
		return 0.0
	return RadioLib.normalize(
		raw[axis],
		float(draft.get("min_" + channel, -1.0)),
		float(draft.get("center_" + channel, 0.0)),
		float(draft.get("max_" + channel, 1.0)),
		bool(draft.get("invert_" + channel, false)),
		float(draft.get("deadband", 0.04)),
		channel == "throttle")

func _stick_text() -> String:
	return "R %+.2f   P %+.2f\nT %+.2f   Y %+.2f" % [
		_channel_raw("roll"), _channel_raw("pitch"), _channel_raw("throttle"), _channel_raw("yaw"),
	]

func _paint_live() -> void:
	var box := get_node_or_null("WizardBars")
	if box == null:
		return
	for channel in RadioLib.CHANNELS:
		var line := box.get_node_or_null("Bar" + channel) as Label
		if line != null:
			line.text = "%s  %+.2f" % [tr("axis_" + channel), _channel_raw(channel)]
	var sticks := box.get_node_or_null("StickPreview") as Label
	if sticks != null:
		sticks.text = _stick_text()

func _stable_axes(raw: PackedFloat32Array) -> bool:
	if centers.size() != raw.size():
		centers = raw.duplicate()
		return false
	for i in raw.size():
		if absf(raw[i] - centers[i]) > 0.08:
			centers = raw.duplicate()
			return false
	return true

func _remember_centers() -> void:
	for channel in RadioLib.CHANNELS:
		var axis := int(draft.get("axis_" + channel, 0))
		if axis >= 0 and axis < centers.size():
			draft["center_" + channel] = centers[axis]

func _advance() -> void:
	_stable = 0.0
	_hold_t = 0.0
	_held = -1
	_buttons_seen.clear()
	step = mini(step + 1, STEP_IDS.size() - 1)
	_build()

func _back() -> void:
	step = maxi(step - 1, 0)
	_build()

func _save() -> void:
	_write_settings()
	RadioLib.save_profile(RadioLib.active_guid if RadioLib.active_guid != "" else "demo", _device_line())
	saved.emit()
	queue_free()

func _cancel() -> void:
	RadioLib.offer_wizard = false
	cancelled.emit()
	queue_free()

func _factory() -> void:
	_reset_draft()
	_build()

func _write_settings() -> void:
	for channel in RadioLib.CHANNELS:
		Settings.set_value("radio", "axis_" + channel, int(draft.get("axis_" + channel, 0)), false)
		Settings.set_value("radio", "invert_" + channel, bool(draft.get("invert_" + channel, false)), false)
		Settings.set_value("cal_" + channel, "min", float(draft.get("min_" + channel, -1.0)), false)
		Settings.set_value("cal_" + channel, "center", float(draft.get("center_" + channel, 0.0)), false)
		Settings.set_value("cal_" + channel, "max", float(draft.get("max_" + channel, 1.0)), false)
	Settings.set_value("radio", "deadband", float(draft.get("deadband", 0.04)), false)
	Settings.set_value("radio", "reset_button", int(draft.get("arm_button", 0)), false)
	Settings.set_value("radio", "pause_button", int(draft.get("mode_button", 1)), false)
	Settings.set_value("radio", "device_name", _device_line(), false)

func _label(text: String, size: int, pos: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_child(label)
	return label

func _button(parent: Node, text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(160, 44)
	button.pressed.connect(on_press)
	ThemeLib.react(button)
	parent.add_child(button)
	return button
