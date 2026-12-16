extends RefCounted

const FONT_PATH := "res://assets/fonts/DejaVuSansMono.ttf"
const INK := Color(0.90, 0.96, 0.88)
const GREEN := Color(0.62, 0.95, 0.55)
const MUTED := Color(0.62, 0.72, 0.60)

static func apply(node: Control) -> void:
	node.theme = make()

static func react(button: BaseButton) -> void:
	button.pressed.connect(func():
		var audio := button.get_node_or_null("/root/UiAudio")
		if audio != null and audio.has_method("click"):
			audio.call("click")
	)

static func make() -> Theme:
	var theme := Theme.new()
	if ResourceLoader.exists(FONT_PATH):
		theme.default_font = load(FONT_PATH)
	var outline := Color(0.0, 0.0, 0.0, 0.92)
	for kind in ["Label", "Button", "CheckBox", "CheckButton", "LineEdit"]:
		theme.set_color("font_color", kind, INK)
		theme.set_color("font_outline_color", kind, outline)
		theme.set_constant("outline_size", kind, 2)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", GREEN)
	theme.set_color("font_focus_color", "Button", GREEN)
	theme.set_color("font_hover_color", "CheckBox", Color.WHITE)
	theme.set_color("font_hover_color", "CheckButton", Color.WHITE)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_font_size("font_size", "Label", 18)
	theme.set_font_size("font_size", "Button", 18)
	theme.set_font_size("font_size", "CheckBox", 16)
	theme.set_font_size("font_size", "CheckButton", 16)
	for state in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
		theme.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "CheckBox", _box(Color(0.04, 0.08, 0.05, 0.35), GREEN, 3))
	theme.set_stylebox("focus", "CheckButton", _box(Color(0.04, 0.08, 0.05, 0.35), GREEN, 3))
	theme.set_stylebox("normal", "Button", _box(Color(0.02, 0.04, 0.03, 0.55), Color(0.35, 0.48, 0.34, 0.7), 1))
	theme.set_stylebox("hover", "Button", _box(Color(0.04, 0.08, 0.05, 0.72), GREEN, 1))
	theme.set_stylebox("pressed", "Button", _box(Color(0.03, 0.07, 0.04, 0.8), GREEN, 3))
	theme.set_stylebox("focus", "Button", _box(Color(0.04, 0.09, 0.05, 0.78), GREEN, 3))
	theme.set_stylebox("disabled", "Button", _box(Color(0.02, 0.02, 0.02, 0.4), Color(0.2, 0.22, 0.2, 0.4), 1))
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.02, 0.04, 0.03, 0.85)
	track.set_corner_radius_all(0)
	track.set_border_width_all(1)
	track.border_color = Color(0.35, 0.5, 0.34, 0.8)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := StyleBoxFlat.new()
	fill.bg_color = GREEN
	fill.set_corner_radius_all(0)
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var edit := _box(Color(0.02, 0.04, 0.03, 0.8), Color(0.35, 0.48, 0.34, 0.8), 1)
	theme.set_stylebox("normal", "LineEdit", edit)
	theme.set_stylebox("focus", "LineEdit", _box(Color(0.02, 0.04, 0.03, 0.9), GREEN, 1))
	theme.set_constant("separation", "VBoxContainer", 8)
	theme.set_constant("separation", "HBoxContainer", 12)
	return theme

static func _box(bg: Color, border: Color, left: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.border_width_left = left
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 1
	box.set_corner_radius_all(0)
	box.content_margin_left = 16
	box.content_margin_right = 12
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box
