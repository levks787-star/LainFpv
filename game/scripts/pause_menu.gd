extends CanvasLayer

const ThemeLib = preload("res://scripts/ui_theme.gd")

var _sim: Node
var _root: Control
var _settings: Control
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
	dim.color = Color(0.03, 0.04, 0.05, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var box := VBoxContainer.new()
	box.position = Vector2(96, 180)
	box.custom_minimum_size = Vector2(420, 0)
	_root.add_child(box)
	var title := Label.new()
	title.text = tr("pause_title")
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)
	_button(box, tr("pause_resume"), _resume)
	_button(box, tr("pause_restart"), _restart)
	_button(box, tr("pause_settings"), _open_settings)
	_button(box, tr("pause_menu"), _to_menu)
	var hint := Label.new()
	hint.text = tr("pause_hint")
	box.add_child(hint)
	var panel_script: Script = load("res://scripts/settings_ui.gd")
	_settings = panel_script.new()
	_settings.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings.visible = false
	_settings.closed.connect(func():
		_settings.visible = false
		_root.visible = true
	)
	add_child(_settings)

func open() -> void:
	if _settings != null:
		_settings.visible = false
	if _root != null:
		_root.visible = true
	visible = true
	get_tree().paused = true

func _resume() -> void:
	visible = false
	get_tree().paused = false

func _restart() -> void:
	get_tree().paused = false
	visible = false
	if _sim != null and _sim.get("drone") != null:
		_sim.drone.reset_to_spawn()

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
	button.custom_minimum_size = Vector2(420, 52)
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(on_press)
	parent.add_child(button)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if key.physical_keycode == KEY_ESCAPE:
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
	var device := Settings.connected_device()
	if device < 0:
		return
	var button := int(Settings.get_value("radio", "pause_button", 1))
	var down := Input.is_joy_button_pressed(device, button)
	if down and not _held:
		if visible and (_settings == null or not _settings.visible):
			_resume()
		elif not visible:
			open()
	_held = down
