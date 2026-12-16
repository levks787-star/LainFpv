extends RefCounted

static func apply(node: Control) -> void:
	node.theme = make()

static func react(button: BaseButton) -> void:
	button.mouse_entered.connect(func(): _pop(button, 1.045))
	button.mouse_exited.connect(func(): _pop(button, 1.0))
	button.focus_entered.connect(func(): _pop(button, 1.045))
	button.focus_exited.connect(func(): _pop(button, 1.0))
	button.button_down.connect(func(): _pop(button, 0.96))
	button.button_up.connect(func():
		var hot := button.is_hovered() or button.has_focus()
		_pop(button, 1.045 if hot else 1.0)
	)
	button.resized.connect(func(): button.pivot_offset = button.size * 0.5)

static func _pop(button: BaseButton, amount: float) -> void:
	if not is_instance_valid(button):
		return
	if button.has_meta("pop"):
		var existing = button.get_meta("pop")
		if existing is Tween and (existing as Tween).is_valid():
			(existing as Tween).kill()
	button.pivot_offset = button.size * 0.5
	var tw := button.create_tween()
	tw.tween_property(button, "scale", Vector2.ONE * amount, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	button.set_meta("pop", tw)

static func make() -> Theme:
	var theme := Theme.new()
	var text := Color(0.93, 0.94, 0.95)
	var muted := Color(0.70, 0.73, 0.76)
	var orange := Color(0.93, 0.50, 0.14)
	theme.set_color("font_color", "Label", text)
	theme.set_color("font_color", "Button", text)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", Color.WHITE)
	theme.set_color("font_color", "CheckBox", text)
	theme.set_color("font_hover_color", "CheckBox", Color.WHITE)
	theme.set_color("font_color", "CheckButton", text)
	theme.set_font_size("font_size", "Label", 18)
	theme.set_font_size("font_size", "Button", 20)
	theme.set_font_size("font_size", "CheckBox", 18)
	theme.set_stylebox("normal", "Button", _box(Color(0.15, 0.17, 0.20), Color(0.15, 0.17, 0.20)))
	theme.set_stylebox("hover", "Button", _box(Color(0.22, 0.25, 0.29), Color(0.40, 0.42, 0.46)))
	theme.set_stylebox("pressed", "Button", _box(Color(0.12, 0.13, 0.15), orange))
	theme.set_stylebox("focus", "Button", _box(Color(0.18, 0.20, 0.24), orange))
	theme.set_stylebox("disabled", "Button", _box(Color(0.12, 0.12, 0.13), Color(0.12, 0.12, 0.13)))
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.10, 0.11, 0.13)
	track.set_corner_radius_all(3)
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	var fill := StyleBoxFlat.new()
	fill.bg_color = orange
	fill.set_corner_radius_all(3)
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill)
	theme.set_color("font_color", "LineEdit", text)
	theme.set_color("font_placeholder_color", "LineEdit", muted)
	var edit := _box(Color(0.10, 0.11, 0.13), Color(0.28, 0.30, 0.34))
	theme.set_stylebox("normal", "LineEdit", edit)
	theme.set_stylebox("focus", "LineEdit", _box(Color(0.10, 0.11, 0.13), orange))
	theme.set_constant("separation", "VBoxContainer", 8)
	theme.set_constant("separation", "HBoxContainer", 12)
	return theme

static func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box
