extends RefCounted

static func attach(host: Control) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var rig := Node.new()
	rig.name = "BackdropRig"
	rig.set_script(load("res://scripts/menu_backdrop.gd"))
	rig.add_to_group("chrome")
	host.add_child(rig)
	_overlay(host, "res://shaders/menu_scrim.gdshader", "ScrimPlate")
	_overlay(host, "res://shaders/menu_vignette.gdshader", "Vignette")
	var frame := Control.new()
	frame.name = "OsdFrame"
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_script(load("res://scripts/osd_frame.gd"))
	frame.add_to_group("chrome")
	host.add_child(frame)
	_overlay(host, "res://shaders/menu_glitch.gdshader", "Glitch")
	var cursor := Label.new()
	cursor.name = "Cursor"
	cursor.text = ">"
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor.add_theme_font_size_override("font_size", 22)
	cursor.add_theme_color_override("font_color", Color(0.64, 1.0, 0.55))
	cursor.add_theme_constant_override("outline_size", 3)
	cursor.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	cursor.add_to_group("chrome")
	cursor.visible = false
	host.add_child(cursor)
	_language(host)
	var fade := ColorRect.new()
	fade.name = "FlightFade"
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.add_to_group("chrome")
	host.add_child(fade)

static func _overlay(host: Control, path: String, node_name: String) -> void:
	var rect := ColorRect.new()
	rect.name = node_name
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.add_to_group("chrome")
	var mat := ShaderMaterial.new()
	mat.shader = load(path)
	rect.material = mat
	host.add_child(rect)

static func _language(host: Control) -> void:
	var row := HBoxContainer.new()
	row.name = "LangSwitch"
	row.add_to_group("chrome")
	row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	row.offset_left = -250.0
	row.offset_top = -78.0
	row.offset_right = -40.0
	row.offset_bottom = -28.0
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_END
	host.add_child(row)
