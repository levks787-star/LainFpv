extends CanvasLayer

const ThemeLib = preload("res://scripts/ui_theme.gd")

var _sim: Node
var _root: Control
var _settings: Control
var _cursor: Label
var _prev: Button
var _held := false

func setup(sim: Node) -> void:
	_sim = sim
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.process_mode = Node.PROCESS_MODE_ALWAYS
	ThemeLib.apply(_root)
	add_child(_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim_mat := ShaderMaterial.new()
	dim_mat.shader = load("res://shaders/menu_dim.gdshader")
	dim.material = dim_mat
	_root.add_child(dim)
	var frame := Control.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_script(load("res://scripts/osd_frame.gd"))
	_root.add_child(frame)
	var box := VBoxContainer.new()
	box.position = Vector2(88, 150)
	box.custom_minimum_size = Vector2(440, 0)
	box.add_theme_constant_override("separation", 10)
	_root.add_child(box)
	var mark := Label.new()
	mark.text = "LainFpv"
	mark.add_theme_font_size_override("font_size", 18)
	mark.add_theme_color_override("font_color", Color(0.62, 0.95, 0.55))
	mark.add_theme_constant_override("outline_size", 3)
	mark.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	box.add_child(mark)
	var title := Label.new()
	title.text = tr("pause_title")
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	box.add_child(title)
	_prev = null
	_button(box, tr("pause_resume"), _resume)
	_button(box, tr("pause_restart"), _restart)
	_button(box, tr("osd_pause_edit"), _open_osd)
	_button(box, tr("pause_settings"), _open_settings)
	_button(box, tr("pause_menu"), _to_menu)
	var hint := Label.new()
	hint.text = tr("pause_hint")
	hint.add_theme_constant_override("outline_size", 2)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	box.add_child(hint)
	_cursor = Label.new()
	_cursor.text = ">"
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.add_theme_font_size_override("font_size", 22)
	_cursor.add_theme_color_override("font_color", Color(0.64, 1.0, 0.55))
	_cursor.add_theme_constant_override("outline_size", 3)
	_cursor.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	_root.add_child(_cursor)
	var panel_script: Script = load("res://scripts/settings_ui.gd")
	_settings = panel_script.new()
	_settings.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings.visible = false
	_settings.closed.connect(func():
		_settings.visible = false
		_root.visible = true
	)
	add_child(_settings)

func open(pause_tree: bool = true) -> void:
	if _settings != null:
		_settings.visible = false
	if _root != null:
		_root.visible = true
	visible = true
	for child in _root.find_children("*", "Button", true, false):
		if child is Button:
			child.call_deferred("grab_focus")
			break
	if pause_tree:
		get_tree().paused = true

func _resume() -> void:
	visible = false
	get_tree().paused = false

func _race_results() -> bool:
	var race := get_tree().get_first_node_in_group("race")
	if race != null and bool(race.get("results_open")):
		return true
	var chase := get_tree().get_first_node_in_group("chase")
	return chase != null and bool(chase.get("results_open"))

func _restart() -> void:
	get_tree().paused = false
	visible = false
	var race := get_tree().get_first_node_in_group("race")
	if race != null and str(race.get("track_id")) != "" and race.has_method("restart"):
		race.call("restart")
		return
	var chase := get_tree().get_first_node_in_group("chase")
	if chase != null and str(chase.get("route_id")) != "" and chase.has_method("restart"):
		chase.call("restart")
		return
	if _sim != null and _sim.get("drone") != null:
		_sim.drone.reset_to_spawn()

func _open_osd() -> void:
	if _root != null:
		_root.visible = false
	if _settings != null:
		_settings.visible = false
	visible = true
	get_tree().paused = true
	if get_node_or_null("OsdEditor") != null:
		return
	var editor_script: Script = load("res://scripts/osd_editor.gd")
	var editor: Node = editor_script.new()
	editor.name = "OsdEditor"
	editor.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(editor)
	editor.call("open", _root)

func _open_settings() -> void:
	_root.visible = false
	_settings.visible = true
	if _settings.has_method("rebuild"):
		_settings.rebuild()

func _to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _button(parent: Node, text: String, on_press: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(420, 48)
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(on_press)
	ThemeLib.react(button)
	parent.add_child(button)
	if _prev != null:
		_prev.focus_neighbor_bottom = button.get_path()
		button.focus_neighbor_top = _prev.get_path()
	_prev = button

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if key.physical_keycode == KEY_ESCAPE:
		if _race_results():
			return
		if get_node_or_null("OsdEditor") != null:
			get_node("OsdEditor").call("close")
			get_viewport().set_input_as_handled()
			return
		if visible and _settings != null and _settings.visible:
			_settings.visible = false
			_root.visible = true
		elif visible:
			_resume()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_R and visible:
		_restart()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	_place_cursor()
	if get_node_or_null("OsdEditor") != null:
		return
	var device := Settings.connected_device()
	if device < 0:
		return
	var button := int(Settings.get_value("radio", "pause_button", 1))
	var down := Input.is_joy_button_pressed(device, button)
	if down and not _held and not _race_results():
		if visible and (_settings == null or not _settings.visible):
			_resume()
		elif not visible:
			open()
	_held = down

func _place_cursor() -> void:
	if _cursor == null or _root == null:
		return
	if not visible or not _root.visible:
		_cursor.visible = false
		return
	var focus := get_viewport().gui_get_focus_owner()
	var blink := int(Time.get_ticks_msec()) % 640 < 380
	if focus == null or not (focus is Control) or not _root.is_ancestor_of(focus):
		_cursor.visible = false
		return
	var rect := (focus as Control).get_global_rect()
	_cursor.global_position = rect.position + Vector2(-26, rect.size.y * 0.5 - 14)
	_cursor.visible = blink
