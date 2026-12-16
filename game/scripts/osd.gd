extends Label

var _sim: Node

func _ready() -> void:
	_sim = get_node("../../SimInput")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 18)
	add_theme_color_override("font_color", Color(1, 1, 1))
	add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	add_theme_constant_override("shadow_offset_x", 1)
	add_theme_constant_override("shadow_offset_y", 1)

func _process(_delta: float) -> void:
	if _sim == null or _sim.get_script() == null:
		return
	var drone := _sim.get("drone") as DroneBody
	var lines: PackedStringArray = []
	if Settings.on("osd", "name", true):
		lines.append(tr(str(_sim.preset_key)))
	if Settings.on("osd", "sticks", true):
		if _sim.joy_connected:
			lines.append(tr("osd_tx") + " " + str(_sim.joy_name))
		else:
			lines.append(tr("osd_notx"))
		lines.append("%s %+0.2f  %s %+0.2f  %s %+0.2f" % [
			tr("axis_roll"), _sim.mapped_roll,
			tr("axis_pitch"), _sim.mapped_pitch,
			tr("axis_yaw"), _sim.mapped_yaw,
		])
		var thr: float = _sim.mapped_throttle
		if drone != null:
			thr = drone.get_throttle()
		lines.append("%s %.2f" % [tr("osd_thr"), thr])
	if Settings.on("osd", "debug", false):
		var axes: PackedFloat32Array = _sim.raw_axes
		var row := ""
		for i in axes.size():
			row += "A%d %+0.2f  " % [i, axes[i]]
			if i == 3:
				lines.append(row)
				row = ""
		if not row.is_empty():
			lines.append(row)
		var bits := ""
		var buttons: PackedByteArray = _sim.raw_buttons
		for i in buttons.size():
			bits += "1" if buttons[i] != 0 else "0"
		if not bits.is_empty():
			lines.append(bits)
	if Settings.on("osd", "speed", true):
		var speed := 0.0
		if drone != null:
			speed = drone.get_speed()
		lines.append("%s %.1f m/s" % [tr("osd_spd"), speed])
	if Settings.on("osd", "angle", true):
		lines.append("%s %.0f°" % [tr("osd_cam"), _sim.cam_uptilt])
	lines.append(tr("hint"))
	text = "\n".join(lines)
