extends Control

const Layout = preload("res://scripts/osd_layout.gd")
const Widget = preload("res://scripts/osd_widget.gd")
const FONT_PATH := "res://assets/fonts/DejaVuSansMono.ttf"

var _flight := 0.0
var _crashes := 0
var _crash_cool := 0.0
var _prev_speed := 0.0
var _prev_vel := Vector3.ZERO
var _have_vel := false
var _g := 1.0
var _nodes := {}
var _levels := {}
var _font: Font

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_to_group("osd_view")
	var loaded = load(FONT_PATH)
	if loaded is Font:
		_font = loaded

func _process(delta: float) -> void:
	var layout: Dictionary = Layout.current()
	var view := get_viewport_rect().size
	var safe := Layout.safe_rect(view)
	var theme: Dictionary = Layout.colors_for(layout)
	var global_opacity := clampf(float(layout.get("opacity", 1.0)), 0.0, 1.0)
	var global_scale := clampf(float(layout.get("scale", 1.0)), 0.5, 2.0)
	_sense(delta)
	_sync(layout)
	var elements: Array = layout.get("elements", [])
	for item in elements:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var el: Dictionary = item
		var id := str(el.get("id", ""))
		if not _nodes.has(id):
			continue
		var box: Control = _nodes[id]
		var rect := Layout.element_rect(safe, el, global_scale)
		box.position = rect.position
		box.size = rect.size
		box.visible = bool(el.get("visible", true))
		box.modulate.a = global_opacity * clampf(float(el.get("opacity", 1.0)), 0.0, 1.0)
		_fill(box, el, theme, global_scale, delta)

func _sense(delta: float) -> void:
	if get_tree() != null and get_tree().paused:
		return
	var drone := _drone()
	if drone == null:
		return
	_flight += delta
	_crash_cool = maxf(_crash_cool - delta, 0.0)
	var speed := drone.get_speed()
	var vel := drone.get_linear_velocity()
	if _have_vel:
		if _crash_cool <= 0.0 and _prev_speed > 6.0 and _prev_speed - speed > 7.0:
			_crashes += 1
			_crash_cool = 0.5
		var acc := (vel - _prev_vel) / maxf(delta, 0.001)
		_g = (acc - Vector3(0, -9.81, 0)).length() / 9.81
	_prev_speed = speed
	_prev_vel = vel
	_have_vel = true

func _sync(layout: Dictionary) -> void:
	var keep := {}
	for item in layout.get("elements", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var el: Dictionary = item
		var id := str(el.get("id", ""))
		if id == "":
			continue
		keep[id] = true
		if _nodes.has(id):
			continue
		var box := Control.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var panel := ColorRect.new()
		panel.name = "Panel"
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(panel)
		if _drawn(str(el.get("kind", ""))):
			var widget: Control = Widget.new()
			widget.name = "Draw"
			widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(widget)
		else:
			var label := Label.new()
			label.name = "Text"
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if _font != null:
				label.add_theme_font_override("font", _font)
			box.add_child(label)
		add_child(box)
		_nodes[id] = box
	var stale: Array = []
	for id in _nodes.keys():
		if not keep.has(str(id)):
			stale.append(id)
	for id in stale:
		var node: Node = _nodes[id]
		_nodes.erase(id)
		_levels.erase(id)
		node.queue_free()

func _fill(box: Control, el: Dictionary, theme: Dictionary, global_scale: float, delta: float) -> void:
	var kind := str(el.get("kind", ""))
	var panel := box.get_node_or_null("Panel") as ColorRect
	if panel != null:
		panel.position = Vector2.ZERO
		panel.size = box.size
		var panel_col: Color = theme["panel"]
		panel_col.a = float(theme["panel_a"])
		panel.color = panel_col
		panel.visible = not _drawn(kind) and panel_col.a > 0.02
	var ink: Color = theme["text"]
	if str(el.get("color", "")) != "":
		ink = Color.html(str(el["color"]))
	var shadow: Color = theme["shadow"]
	var accent: Color = theme["accent"]
	var warning: Color = theme["warning"]
	var font_px := int(round(float(el.get("font", 18)) * float(el.get("scale", 1.0)) * global_scale))
	font_px = clampi(font_px, 10, 64)
	if _drawn(kind):
		var widget = box.get_node_or_null("Draw")
		if widget == null:
			return
		widget.position = Vector2.ZERO
		widget.size = box.size
		widget.kind = kind
		widget.ink = ink
		widget.accent = accent
		widget.warn = warning
		widget.roll_deg = _roll()
		widget.pitch_deg = _pitch()
		widget.heading_deg = _heading()
		widget.style = str(el.get("style", "wave"))
		widget.motors = _motors()
		if kind == "cava_bars" or kind == "cava_wave":
			widget.levels = _spectrum(str(el.get("id", "")), el, delta)
		widget.queue_redraw()
		return
	var label := box.get_node_or_null("Text") as Label
	if label == null:
		return
	label.position = Vector2.ZERO
	label.size = box.size
	label.add_theme_font_size_override("font_size", font_px)
	var text_col := ink
	if kind == "back" and _back_active():
		text_col = warning
	elif kind == "crashes" and _crashes > 0:
		text_col = warning
	label.add_theme_color_override("font_color", text_col)
	label.add_theme_color_override("font_shadow_color", shadow)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_color_override("font_outline_color", shadow)
	label.add_theme_constant_override("outline_size", int(theme["outline"]))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if kind == "back" or kind == "clock" else HORIZONTAL_ALIGNMENT_LEFT
	label.text = _text(kind, el)

func _text(kind: String, el: Dictionary) -> String:
	var sim := _sim()
	var drone := _drone()
	match kind:
		"name":
			if sim != null:
				return tr(str(sim.preset_key))
			return tr("preset_5inch")
		"sticks":
			return _stick_text(sim)
		"throttle":
			return "%s %.2f" % [tr("osd_thr"), _throttle(sim, drone)]
		"speed":
			var speed := 0.0
			if drone != null:
				speed = drone.get_speed()
			return "%s %.1f m/s" % [tr("osd_spd"), speed]
		"altitude":
			var alt := 0.0
			if drone != null:
				alt = drone.get_altitude()
			return "%s %.1f m" % [tr("osd_alt"), alt]
		"timer":
			return "%s %s" % [tr("osd_timer"), _clock_s(_flight)]
		"crashes":
			return "%s %d" % [tr("osd_crash"), _crashes]
		"angle":
			var tilt := 35.0
			if sim != null:
				tilt = float(sim.cam_uptilt)
			return "%s %.0f°" % [tr("osd_cam"), tilt]
		"gforce":
			return "%s %.1f" % [tr("osd_g"), _g]
		"race":
			return _race_text()
		"chase":
			return _chase_text()
		"back":
			return tr("osd_back")
		"clock":
			return Time.get_time_string_from_system()
		"fps":
			return "%s %d" % [tr("osd_fps"), Engine.get_frames_per_second()]
		"debug":
			return _debug_text(sim)
		"label":
			var custom := str(el.get("text", ""))
			return custom if custom != "" else "LainFpv"
		"hint":
			return tr("hint")
		_:
			return ""

func _stick_text(sim: Node) -> String:
	if sim == null:
		return "%s\n%s %+0.2f  %s %+0.2f  %s %+0.2f" % [tr("osd_notx"), tr("axis_roll"), 0.0, tr("axis_pitch"), 0.0, tr("axis_yaw"), 0.0]
	var head := tr("osd_notx")
	if sim.joy_connected:
		head = tr("osd_tx") + " " + str(sim.joy_name)
	return "%s\n%s %+0.2f  %s %+0.2f  %s %+0.2f" % [
		head,
		tr("axis_roll"), sim.mapped_roll,
		tr("axis_pitch"), sim.mapped_pitch,
		tr("axis_yaw"), sim.mapped_yaw,
	]

func _debug_text(sim: Node) -> String:
	if sim == null:
		return "A0 +0.00"
	var lines: PackedStringArray = []
	var axes: PackedFloat32Array = sim.raw_axes
	var row := ""
	for i in axes.size():
		row += "A%d %+0.2f  " % [i, axes[i]]
		if i == 3:
			lines.append(row)
			row = ""
	if not row.is_empty():
		lines.append(row)
	var bits := ""
	var buttons: PackedByteArray = sim.raw_buttons
	for i in buttons.size():
		bits += "1" if buttons[i] != 0 else "0"
	if not bits.is_empty():
		lines.append(bits)
	return "\n".join(lines)

func _race_text() -> String:
	var race := _race()
	if race == null or str(race.get("track_id")) == "":
		return "%s --" % tr("osd_lap")
	var state = race.get("_state")
	if typeof(state) != TYPE_DICTIONARY:
		return "%s --" % tr("osd_lap")
	var laps := maxi(int(state.get("laps", 1)), 1)
	var lap_now := mini(int(state.get("done", 0)) + 1, laps)
	var shown := 0
	if bool(state.get("started", false)):
		if bool(state.get("finished", false)):
			shown = int(state.get("total", 0))
		else:
			shown = Time.get_ticks_msec() - int(state.get("t0", Time.get_ticks_msec()))
	return "%s %d/%d\n%s %s\n%s %d" % [
		tr("osd_lap"), lap_now, laps,
		tr("osd_time"), _clock_ms(shown),
		tr("osd_next"), int(state.get("next", 0)) + 1,
	]

func _spectrum(id: String, el: Dictionary, delta: float) -> PackedFloat32Array:
	var count := clampi(int(el.get("bars", 16)), 8, 40)
	var target := _read_bins(count, float(el.get("sens", 1.0)))
	var prev: PackedFloat32Array = _levels.get(id, PackedFloat32Array())
	if prev.size() != count:
		prev = target.duplicate()
	var smooth := clampf(float(el.get("smooth", 0.45)), 0.0, 0.95)
	var gravity := clampf(float(el.get("gravity", 0.85)), 0.05, 4.0)
	var shown := PackedFloat32Array()
	shown.resize(count)
	for i in count:
		var goal := target[i]
		if goal >= prev[i]:
			shown[i] = lerpf(prev[i], goal, clampf(1.0 - smooth, 0.12, 1.0))
		else:
			shown[i] = maxf(goal, prev[i] - gravity * delta)
	_levels[id] = shown
	return shown

func _read_bins(count: int, sens: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(count)
	var inst = Layout.analyzer()
	if Layout.force_demo:
		if inst != null:
			inst.get_magnitude_for_frequency_range(40.0, 120.0, AudioEffectSpectrumAnalyzerInstance.MAGNITUDE_AVERAGE)
		return _demo_bins(count)
	if inst == null:
		return out
	var min_hz := 40.0
	var max_hz := 7000.0
	for i in count:
		var f0: float = min_hz * pow(max_hz / min_hz, float(i) / float(count))
		var f1: float = min_hz * pow(max_hz / min_hz, float(i + 1) / float(count))
		var mag: Vector2 = inst.get_magnitude_for_frequency_range(f0, f1, AudioEffectSpectrumAnalyzerInstance.MAGNITUDE_AVERAGE)
		out[i] = clampf(mag.length() * 12.0 * sens, 0.0, 1.0)
	return out

func _demo_bins(count: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(count)
	var t := Time.get_ticks_msec() / 1000.0
	for i in count:
		var n := float(i) / float(count)
		var wave := 0.55 + 0.45 * sin(t * 2.4 + n * 9.0)
		var body := pow(sin(n * PI), 0.65)
		out[i] = clampf(wave * body, 0.04, 1.0)
	return out

func _throttle(sim: Node, drone: DroneBody) -> float:
	if drone != null:
		return drone.get_throttle()
	if sim != null:
		return float(sim.mapped_throttle)
	return 0.39

func _motors() -> PackedFloat32Array:
	var drone := _drone()
	if drone == null:
		return PackedFloat32Array([0.35, 0.48, 0.42, 0.55])
	return drone.get_motor_outputs()

func _roll() -> float:
	var drone := _drone()
	if drone == null:
		return 0.0
	var right := drone.global_transform.basis.x
	var up := drone.global_transform.basis.y
	return rad_to_deg(atan2(right.y, up.y))

func _pitch() -> float:
	var drone := _drone()
	if drone == null:
		return 0.0
	var nose := -drone.global_transform.basis.z
	return rad_to_deg(asin(clampf(nose.y, -1.0, 1.0)))

func _heading() -> float:
	var drone := _drone()
	if drone == null:
		return 0.0
	var nose := -drone.global_transform.basis.z
	return rad_to_deg(atan2(nose.x, -nose.z))

func _back_active() -> bool:
	var race := _race()
	if race == null:
		return false
	return Time.get_ticks_msec() < int(race.get("_wrong_until"))

func _sim() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("sim")

func _drone() -> DroneBody:
	var sim := _sim()
	if sim != null:
		var body = sim.get("drone")
		if body is DroneBody:
			return body
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("drone") as DroneBody

func _chase_text() -> String:
	var chase := _chase()
	if chase == null or str(chase.get("route_id")) == "":
		return ""
	if chase.has_method("osd_line"):
		return str(chase.call("osd_line"))
	return ""

func _chase() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("chase")

func _race() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("race")

func _drawn(kind: String) -> bool:
	return kind == "crosshair" or kind == "horizon" or kind == "heading" or kind == "rpm" or kind == "cava_bars" or kind == "cava_wave"

func _clock_s(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]

func _clock_ms(ms: int) -> String:
	var safe := maxi(ms, 0)
	var seconds := safe / 1000
	return "%d:%02d.%02d" % [seconds / 60, seconds % 60, (safe % 1000) / 10]
