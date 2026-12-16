extends Control

const Layout = preload("res://scripts/osd_layout.gd")
const ThemeLib = preload("res://scripts/ui_theme.gd")

var _return_to: Node
var _layout: Dictionary = {}
var _selected := ""
var _column: PanelContainer
var _box: VBoxContainer
var _stage: Control
var _theme: OptionButton
var _picks := {}
var _panel_alpha: HSlider
var _snap: CheckBox
var _glob_op: HSlider
var _glob_sc: HSlider
var _list: VBoxContainer
var _inspector: VBoxContainer
var _kind_label: Label
var _el_op: HSlider
var _el_font: HSlider
var _el_scale: HSlider
var _el_color: ColorPickerButton
var _show: CheckBox
var _text_edit: LineEdit
var _cava_box: VBoxContainer
var _bars: HSlider
var _smooth: HSlider
var _gravity: HSlider
var _sens: HSlider
var _style: OptionButton
var _theme_name: LineEdit
var _layout_name: LineEdit
var _load_pick: OptionButton
var _io: TextEdit
var _quiet := false
var _closing := false
var _drag := ""
var _drag_last := Vector2.ZERO

func open(return_to: Node = null) -> void:
	_return_to = return_to
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_layout = Layout.current()
	var elements: Array = _layout.get("elements", [])
	if _selected == "" and not elements.is_empty():
		var first: Dictionary = elements[0]
		_selected = str(first.get("id", ""))
	ThemeLib.apply(self)
	_build()

func close() -> void:
	if _closing:
		return
	_closing = true
	var back := _return_to
	if back != null and is_instance_valid(back):
		back.visible = true
		if back.has_method("rebuild"):
			back.call_deferred("rebuild")
	queue_free()

func _build() -> void:
	for child in get_children():
		child.free()
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.11, 0.14, 0.16, 1)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.visible = not _world()
	add_child(backdrop)
	_stage = Stage.new()
	_stage.host = self
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_stage)
	if not _world():
		var preview_script: Script = load("res://scripts/osd.gd")
		var preview: Control = preview_script.new()
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(preview)
		move_child(preview, 1)
	_column = PanelContainer.new()
	_column.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.028, 0.024, 0.94)
	style.border_color = Color(0.45, 0.72, 0.48, 0.9)
	style.set_border_width_all(1)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_column.add_theme_stylebox_override("panel", style)
	add_child(_column)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_column.add_child(scroll)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(348, 0)
	_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_box)
	_header()
	_theme_block()
	_global_block()
	_library()
	_screen_list()
	_inspector_block()
	_files_block()
	_place_column()
	_sync_theme_controls()
	_refresh_list()
	_refresh_inspector()

func _process(_delta: float) -> void:
	_place_column()

func _place_column() -> void:
	if _column == null:
		return
	var view := get_viewport_rect().size
	_column.position = Vector2(view.x - 404.0, 10.0)
	_column.size = Vector2(384.0, maxf(view.y - 20.0, 200.0))

func _header() -> void:
	var row := HBoxContainer.new()
	var title := Label.new()
	title.text = tr("osd_edit")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	var close_btn := Button.new()
	close_btn.text = tr("osd_close")
	close_btn.focus_mode = Control.FOCUS_ALL
	close_btn.pressed.connect(close)
	ThemeLib.react(close_btn)
	row.add_child(title)
	row.add_child(close_btn)
	_box.add_child(row)

func _theme_block() -> void:
	_box.add_child(_caption("osd_theme"))
	_theme = OptionButton.new()
	_theme.focus_mode = Control.FOCUS_ALL
	_fill_themes()
	_theme.item_selected.connect(_on_theme)
	_box.add_child(_theme)
	var row := HBoxContainer.new()
	for key in ["text", "shadow", "accent", "warning", "panel"]:
		var pick := ColorPickerButton.new()
		pick.custom_minimum_size = Vector2(62, 28)
		pick.edit_alpha = true
		pick.focus_mode = Control.FOCUS_ALL
		pick.tooltip_text = tr("osd_theme_" + key)
		pick.color_changed.connect(_on_theme_color.bind(key))
		if pick.has_signal("popup_closed"):
			pick.popup_closed.connect(_save_live)
		row.add_child(pick)
		_picks[key] = pick
	_box.add_child(row)
	_panel_alpha = _slider("osd_theme_panel", 0, 100, 1, _on_panel_alpha)
	_theme_name = LineEdit.new()
	_theme_name.placeholder_text = tr("osd_custom_theme")
	_theme_name.focus_mode = Control.FOCUS_ALL
	var save_theme := Button.new()
	save_theme.text = tr("osd_save_theme")
	save_theme.focus_mode = Control.FOCUS_ALL
	save_theme.pressed.connect(_on_save_theme)
	ThemeLib.react(save_theme)
	_box.add_child(_theme_name)
	_box.add_child(save_theme)
	var face := Label.new()
	face.text = tr("osd_font_face") + "  " + Layout.FONT_NAME
	_box.add_child(face)

func _global_block() -> void:
	_snap = CheckBox.new()
	_snap.text = tr("osd_snap")
	_snap.focus_mode = Control.FOCUS_ALL
	_snap.toggled.connect(_on_snap)
	_box.add_child(_snap)
	_glob_op = _slider("osd_opacity", 0, 100, 1, _on_glob_op)
	_glob_sc = _slider("osd_scale", 50, 200, 1, _on_glob_sc)

func _library() -> void:
	_box.add_child(_caption("osd_library"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	for kind in Layout.ORDER:
		var button := Button.new()
		button.text = tr("osd_kind_" + kind)
		button.custom_minimum_size = Vector2(164, 26)
		button.add_theme_font_size_override("font_size", 13)
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(_add.bind(kind))
		ThemeLib.react(button)
		grid.add_child(button)
	_box.add_child(grid)

func _screen_list() -> void:
	_box.add_child(_caption("osd_on_screen"))
	_list = VBoxContainer.new()
	_box.add_child(_list)

func _inspector_block() -> void:
	_inspector = VBoxContainer.new()
	_inspector.add_theme_constant_override("separation", 4)
	_box.add_child(_inspector)
	_kind_label = Label.new()
	_kind_label.add_theme_font_size_override("font_size", 18)
	_inspector.add_child(_kind_label)
	_el_op = _slider_into(_inspector, "osd_opacity", 0, 100, 1, _on_el_op)
	_el_font = _slider_into(_inspector, "osd_font", 10, 48, 1, _on_el_font)
	_el_scale = _slider_into(_inspector, "osd_elem_scale", 40, 250, 1, _on_el_scale)
	var color_row := HBoxContainer.new()
	var color_label := Label.new()
	color_label.text = tr("osd_color")
	color_label.custom_minimum_size = Vector2(120, 0)
	_el_color = ColorPickerButton.new()
	_el_color.custom_minimum_size = Vector2(80, 28)
	_el_color.edit_alpha = true
	_el_color.color_changed.connect(_on_el_color)
	if _el_color.has_signal("popup_closed"):
		_el_color.popup_closed.connect(_save_live)
	var clear := Button.new()
	clear.text = tr("osd_theme_color")
	clear.focus_mode = Control.FOCUS_ALL
	clear.pressed.connect(_clear_color)
	ThemeLib.react(clear)
	color_row.add_child(color_label)
	color_row.add_child(_el_color)
	color_row.add_child(clear)
	_inspector.add_child(color_row)
	_show = CheckBox.new()
	_show.text = tr("osd_show")
	_show.focus_mode = Control.FOCUS_ALL
	_show.toggled.connect(_on_show)
	_inspector.add_child(_show)
	_text_edit = LineEdit.new()
	_text_edit.placeholder_text = tr("osd_text_label")
	_text_edit.focus_mode = Control.FOCUS_ALL
	_text_edit.text_submitted.connect(func(_t): _on_text())
	_text_edit.focus_exited.connect(_on_text)
	_inspector.add_child(_text_edit)
	_cava_box = VBoxContainer.new()
	_inspector.add_child(_cava_box)
	_bars = _slider_into(_cava_box, "osd_bars", 8, 40, 1, _on_bars)
	_smooth = _slider_into(_cava_box, "osd_smooth", 0, 95, 1, _on_smooth)
	_gravity = _slider_into(_cava_box, "osd_gravity", 5, 400, 1, _on_gravity)
	_sens = _slider_into(_cava_box, "osd_sens", 10, 400, 1, _on_sens)
	_style = OptionButton.new()
	_style.add_item(tr("osd_style_wave"))
	_style.set_item_metadata(0, "wave")
	_style.add_item(tr("osd_style_circle"))
	_style.set_item_metadata(1, "circle")
	_style.focus_mode = Control.FOCUS_ALL
	_style.item_selected.connect(_on_style)
	_cava_box.add_child(_style)
	var nudge := HBoxContainer.new()
	for item in [["osd_nudge_left", -1, 0], ["osd_nudge_right", 1, 0], ["osd_nudge_up", 0, -1], ["osd_nudge_down", 0, 1]]:
		var button := Button.new()
		button.text = tr(str(item[0]))
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(_nudge.bind(int(item[1]), int(item[2])))
		ThemeLib.react(button)
		nudge.add_child(button)
	_inspector.add_child(nudge)
	var actions := HBoxContainer.new()
	var reset := Button.new()
	reset.text = tr("osd_reset")
	reset.focus_mode = Control.FOCUS_ALL
	reset.pressed.connect(_reset_el)
	ThemeLib.react(reset)
	var remove := Button.new()
	remove.text = tr("osd_remove")
	remove.focus_mode = Control.FOCUS_ALL
	remove.pressed.connect(_remove)
	ThemeLib.react(remove)
	actions.add_child(reset)
	actions.add_child(remove)
	_inspector.add_child(actions)

func _files_block() -> void:
	_layout_name = LineEdit.new()
	_layout_name.placeholder_text = tr("osd_layout_name")
	_layout_name.focus_mode = Control.FOCUS_ALL
	var save := Button.new()
	save.text = tr("osd_save_layout")
	save.focus_mode = Control.FOCUS_ALL
	save.pressed.connect(_save_layout)
	ThemeLib.react(save)
	_load_pick = OptionButton.new()
	_load_pick.focus_mode = Control.FOCUS_ALL
	_fill_layouts()
	var load_btn := Button.new()
	load_btn.text = tr("osd_load_layout")
	load_btn.focus_mode = Control.FOCUS_ALL
	load_btn.pressed.connect(_load_layout)
	ThemeLib.react(load_btn)
	var reset_all := Button.new()
	reset_all.text = tr("osd_reset_layout")
	reset_all.focus_mode = Control.FOCUS_ALL
	reset_all.pressed.connect(_reset_layout)
	ThemeLib.react(reset_all)
	_io = TextEdit.new()
	_io.custom_minimum_size = Vector2(0, 72)
	_io.placeholder_text = tr("osd_io")
	_io.focus_mode = Control.FOCUS_ALL
	var io_row := HBoxContainer.new()
	var exp := Button.new()
	exp.text = tr("osd_export")
	exp.focus_mode = Control.FOCUS_ALL
	exp.pressed.connect(func(): _io.text = Layout.export_text(_layout))
	ThemeLib.react(exp)
	var imp := Button.new()
	imp.text = tr("osd_import")
	imp.focus_mode = Control.FOCUS_ALL
	imp.pressed.connect(_import)
	ThemeLib.react(imp)
	io_row.add_child(exp)
	io_row.add_child(imp)
	_box.add_child(_layout_name)
	_box.add_child(save)
	_box.add_child(_load_pick)
	_box.add_child(load_btn)
	_box.add_child(reset_all)
	_box.add_child(io_row)
	_box.add_child(_io)

func _stage_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		var screen := _point(mouse.position)
		if mouse.pressed:
			var hit := _hit(screen)
			_selected = hit
			_drag = ""
			if hit != "":
				var rect := _rect(_el(hit))
				if screen.x >= rect.end.x - 16.0 and screen.y >= rect.end.y - 16.0:
					_drag = "size"
				else:
					_drag = "move"
				_drag_last = screen
			_refresh_inspector()
			_refresh_list()
			_stage.queue_redraw()
		else:
			if _drag != "":
				_save_live()
			_drag = ""
		_stage.accept_event()
	elif event is InputEventMouseMotion and _drag != "":
		var motion := event as InputEventMouseMotion
		var screen := _point(motion.position)
		var delta := screen - _drag_last
		_drag_last = screen
		var el := _el(_selected)
		if el.is_empty():
			return
		var safe := Layout.safe_rect(get_viewport_rect().size)
		var scale := maxf(float(_layout.get("scale", 1.0)) * float(el.get("scale", 1.0)), 0.2)
		if _drag == "move":
			el["x"] = float(el["x"]) + delta.x / safe.size.x
			el["y"] = float(el["y"]) + delta.y / safe.size.y
			if bool(_layout.get("snap", true)):
				el["x"] = Layout.snap_value(float(el["x"]), true)
				el["y"] = Layout.snap_value(float(el["y"]), true)
			el["x"] = clampf(float(el["x"]), -0.05, 0.98)
			el["y"] = clampf(float(el["y"]), -0.05, 0.98)
		else:
			el["w"] = clampf(float(el["w"]) + delta.x / (safe.size.x * scale), 0.04, 1.2)
			el["h"] = clampf(float(el["h"]) + delta.y / (safe.size.y * scale), 0.025, 0.9)
		_stage.queue_redraw()

func _paint(canvas: Control) -> void:
	var safe := Layout.safe_rect(get_viewport_rect().size)
	var origin: Vector2 = _stage.get_global_transform_with_canvas().origin
	var local := Rect2(safe.position - origin, safe.size)
	if not _world():
		canvas.draw_rect(Rect2(Vector2.ZERO, _stage.size), Color(0.45, 0.58, 0.72, 0.35), true)
		canvas.draw_rect(Rect2(0, _stage.size.y * 0.62, _stage.size.x, _stage.size.y), Color(0.28, 0.27, 0.22, 0.55), true)
		canvas.draw_rect(Rect2(local.position + Vector2(80, local.size.y * 0.42), Vector2(180, 70)), Color(0.45, 0.32, 0.22, 0.8), true)
	var grid := Color(0.75, 0.95, 0.72, 0.22)
	for i in 17:
		var t := float(i) / 16.0
		var x := local.position.x + local.size.x * t
		var y := local.position.y + local.size.y * t
		canvas.draw_line(Vector2(x, local.position.y), Vector2(x, local.end.y), grid, 1.0, true)
		canvas.draw_line(Vector2(local.position.x, y), Vector2(local.end.x, y), grid, 1.0, true)
	canvas.draw_rect(local, Color(0.72, 0.95, 0.62, 0.9), false, 2.0)
	for item in _layout.get("elements", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var el: Dictionary = item
		var rect := _rect(el)
		var box := Rect2(rect.position - origin, rect.size)
		var selected := str(el.get("id", "")) == _selected
		var col := Color(0.65, 1.0, 0.55, 0.95) if selected else Color(1, 1, 1, 0.4)
		if not bool(el.get("visible", true)):
			col.a *= 0.4
		canvas.draw_rect(box, col, false, 2.0 if selected else 1.0)
		if selected:
			canvas.draw_rect(Rect2(box.end - Vector2(12, 12), Vector2(12, 12)), col, true)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.physical_keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()

func _on_theme(index: int) -> void:
	if _quiet:
		return
	_layout["theme"] = str(_theme.get_item_metadata(index))
	_layout["colors"] = {}
	_save_live()
	_sync_theme_controls()

func _on_theme_color(color: Color, key: String) -> void:
	if _quiet:
		return
	_ensure_colors()
	var colors: Dictionary = _layout["colors"]
	colors[key] = "#" + color.to_html(true)
	Layout.revision += 1

func _on_panel_alpha(value: float) -> void:
	if _quiet:
		return
	_ensure_colors()
	var colors: Dictionary = _layout["colors"]
	colors["panel_a"] = value / 100.0
	Layout.revision += 1
	_save_live()

func _on_save_theme() -> void:
	if Layout.save_named_theme(_theme_name.text, _layout):
		_layout = Layout.current()
		_fill_themes()
		_sync_theme_controls()

func _on_snap(on: bool) -> void:
	if _quiet:
		return
	_layout["snap"] = on
	_save_live()

func _on_glob_op(value: float) -> void:
	if _quiet:
		return
	_layout["opacity"] = value / 100.0
	Layout.revision += 1

func _on_glob_sc(value: float) -> void:
	if _quiet:
		return
	_layout["scale"] = value / 100.0
	Layout.revision += 1
	if _stage != null:
		_stage.queue_redraw()

func _add(kind: String) -> void:
	var el := Layout.make(kind)
	el["y"] = clampf(float(el["y"]) + 0.015 * float(_layout["elements"].size() % 4), 0.0, 0.9)
	_layout["elements"].append(el)
	_selected = str(el["id"])
	_save_live()
	_refresh_list()
	_refresh_inspector()
	if _stage != null:
		_stage.queue_redraw()

func _on_el_op(value: float) -> void:
	_set_el("opacity", value / 100.0)

func _on_el_font(value: float) -> void:
	_set_el("font", int(value))

func _on_el_scale(value: float) -> void:
	_set_el("scale", value / 100.0)
	if _stage != null:
		_stage.queue_redraw()

func _on_el_color(color: Color) -> void:
	if _quiet:
		return
	var el := _el(_selected)
	if el.is_empty():
		return
	el["color"] = "#" + color.to_html(true)

func _clear_color() -> void:
	var el := _el(_selected)
	if el.is_empty():
		return
	el["color"] = ""
	_save_live()
	_refresh_inspector()

func _on_show(on: bool) -> void:
	if _quiet:
		return
	var el := _el(_selected)
	if el.is_empty():
		return
	el["visible"] = on
	_save_live()
	_refresh_list()
	if _stage != null:
		_stage.queue_redraw()

func _on_text() -> void:
	if _quiet or _text_edit == null:
		return
	var el := _el(_selected)
	if el.is_empty():
		return
	el["text"] = _text_edit.text

func _on_bars(value: float) -> void:
	_set_el("bars", int(value))

func _on_smooth(value: float) -> void:
	_set_el("smooth", value / 100.0)

func _on_gravity(value: float) -> void:
	_set_el("gravity", value / 100.0)

func _on_sens(value: float) -> void:
	_set_el("sens", value / 100.0)

func _on_style(index: int) -> void:
	if _quiet:
		return
	var el := _el(_selected)
	if el.is_empty():
		return
	el["style"] = str(_style.get_item_metadata(index))
	_save_live()

func _nudge(dx: int, dy: int) -> void:
	var el := _el(_selected)
	if el.is_empty():
		return
	var step := (1.0 / 32.0) if bool(_layout.get("snap", true)) else 0.008
	el["x"] = clampf(float(el["x"]) + float(dx) * step, -0.05, 0.98)
	el["y"] = clampf(float(el["y"]) + float(dy) * step, -0.05, 0.98)
	_save_live()
	if _stage != null:
		_stage.queue_redraw()

func _reset_el() -> void:
	var el := _el(_selected)
	if el.is_empty():
		return
	var box := Layout.spec(str(el.get("kind", "")))
	el["x"] = float(box.get("x", 0.0))
	el["y"] = float(box.get("y", 0.0))
	el["w"] = float(box.get("w", 0.3))
	el["h"] = float(box.get("h", 0.04))
	el["font"] = int(box.get("font", 18))
	el["scale"] = 1.0
	el["opacity"] = 1.0
	el["color"] = ""
	_save_live()
	_refresh_inspector()
	if _stage != null:
		_stage.queue_redraw()

func _remove() -> void:
	var kept: Array = []
	for item in _layout.get("elements", []):
		var el: Dictionary = item
		if str(el.get("id", "")) != _selected:
			kept.append(el)
	_layout["elements"] = kept
	_selected = ""
	if not kept.is_empty():
		var first: Dictionary = kept[0]
		_selected = str(first.get("id", ""))
	_save_live()
	_refresh_list()
	_refresh_inspector()
	if _stage != null:
		_stage.queue_redraw()

func _save_layout() -> void:
	var layout_name := ""
	if _layout_name != null:
		layout_name = _layout_name.text
	if layout_name.strip_edges() == "":
		layout_name = str(_layout.get("name", "default"))
	Layout.save_named(_layout, layout_name)
	_layout = Layout.current()
	_fill_layouts()

func _load_layout() -> void:
	if _load_pick == null or _load_pick.item_count == 0:
		return
	var layout_name := str(_load_pick.get_item_text(_load_pick.selected))
	var loaded := Layout.load_named(layout_name)
	if loaded.is_empty():
		return
	_layout = loaded
	_selected = ""
	var elements: Array = _layout.get("elements", [])
	if not elements.is_empty():
		var first: Dictionary = elements[0]
		_selected = str(first.get("id", ""))
	_fill_themes()
	_sync_theme_controls()
	_refresh_list()
	_refresh_inspector()

func _reset_layout() -> void:
	var fresh := Layout.with_flags()
	Layout.live = fresh
	Layout.save_active(fresh)
	_layout = Layout.current()
	_selected = "name"
	_fill_themes()
	_sync_theme_controls()
	_refresh_list()
	_refresh_inspector()
	if _stage != null:
		_stage.queue_redraw()

func _import() -> void:
	if _io == null:
		return
	var loaded := Layout.import_text(_io.text)
	if loaded.is_empty():
		return
	Layout.live = loaded
	Layout.save_active(loaded)
	_layout = Layout.current()
	_fill_themes()
	_sync_theme_controls()
	_refresh_list()
	_refresh_inspector()

func _save_live() -> void:
	Layout.live = _layout
	Layout.save_active(_layout)

func _set_el(key: String, value) -> void:
	if _quiet:
		return
	var el := _el(_selected)
	if el.is_empty():
		return
	el[key] = value

func _sync_theme_controls() -> void:
	_quiet = true
	var colors: Dictionary = Layout.colors_for(_layout)
	for key in _picks.keys():
		var pick: ColorPickerButton = _picks[key]
		pick.color = colors[key]
	if _panel_alpha != null:
		_panel_alpha.value = float(colors["panel_a"]) * 100.0
	if _snap != null:
		_snap.button_pressed = bool(_layout.get("snap", true))
	if _glob_op != null:
		_glob_op.value = float(_layout.get("opacity", 1.0)) * 100.0
	if _glob_sc != null:
		_glob_sc.value = float(_layout.get("scale", 1.0)) * 100.0
	_select_theme_item(str(_layout.get("theme", "betaflight")))
	_quiet = false

func _refresh_inspector() -> void:
	if _inspector == null:
		return
	var el := _el(_selected)
	_inspector.visible = not el.is_empty()
	if el.is_empty():
		return
	_quiet = true
	var kind := str(el.get("kind", ""))
	_kind_label.text = tr("osd_kind_" + kind)
	_el_op.value = float(el.get("opacity", 1.0)) * 100.0
	_el_font.value = float(el.get("font", 18))
	_el_scale.value = float(el.get("scale", 1.0)) * 100.0
	_show.button_pressed = bool(el.get("visible", true))
	var hex := str(el.get("color", ""))
	_el_color.color = Color.html(hex) if hex != "" else Layout.colors_for(_layout)["text"]
	_text_edit.visible = kind == "label"
	_text_edit.text = str(el.get("text", ""))
	var cava := kind == "cava_bars" or kind == "cava_wave"
	_cava_box.visible = cava
	if cava:
		_bars.value = float(el.get("bars", 16))
		_smooth.value = float(el.get("smooth", 0.45)) * 100.0
		_gravity.value = float(el.get("gravity", 0.85)) * 100.0
		_sens.value = float(el.get("sens", 1.0)) * 100.0
		_style.visible = kind == "cava_wave"
		_style.select(1 if str(el.get("style", "wave")) == "circle" else 0)
	_quiet = false

func _refresh_list() -> void:
	if _list == null:
		return
	while _list.get_child_count() > 0:
		var child := _list.get_child(0)
		_list.remove_child(child)
		child.free()
	for item in _layout.get("elements", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var el: Dictionary = item
		var button := Button.new()
		button.text = tr("osd_kind_" + str(el.get("kind", "")))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_ALL
		button.add_theme_font_size_override("font_size", 14)
		if str(el.get("id", "")) == _selected:
			button.add_theme_color_override("font_color", Color(0.62, 0.95, 0.55))
		if not bool(el.get("visible", true)):
			button.modulate.a = 0.45
		button.pressed.connect(_pick_list.bind(str(el.get("id", ""))))
		ThemeLib.react(button)
		_list.add_child(button)

func _pick_list(id: String) -> void:
	_selected = id
	_refresh_inspector()
	_refresh_list()
	if _stage != null:
		_stage.queue_redraw()

func _fill_themes() -> void:
	if _theme == null:
		return
	_theme.clear()
	for id in Layout.THEME_ORDER:
		_theme.add_item(tr("osd_theme_" + id))
		_theme.set_item_metadata(_theme.item_count - 1, id)
	var catalog := Layout.theme_catalog()
	var extra: Array = catalog.keys()
	extra.sort()
	for key in extra:
		var id := str(key)
		if Layout.THEME_ORDER.has(id):
			continue
		_theme.add_item(id)
		_theme.set_item_metadata(_theme.item_count - 1, id)

func _fill_layouts() -> void:
	if _load_pick == null:
		return
	_load_pick.clear()
	for layout_name in Layout.list_layouts():
		_load_pick.add_item(layout_name)

func _select_theme_item(id: String) -> void:
	if _theme == null:
		return
	for i in _theme.item_count:
		if str(_theme.get_item_metadata(i)) == id:
			_theme.select(i)
			return

func _ensure_colors() -> void:
	if typeof(_layout.get("colors", {})) != TYPE_DICTIONARY:
		_layout["colors"] = {}

func _el(id: String) -> Dictionary:
	for item in _layout.get("elements", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var el: Dictionary = item
		if str(el.get("id", "")) == id:
			return el
	return {}

func _rect(el: Dictionary) -> Rect2:
	var safe := Layout.safe_rect(get_viewport_rect().size)
	return Layout.element_rect(safe, el, float(_layout.get("scale", 1.0)))

func _hit(screen: Vector2) -> String:
	var elements: Array = _layout.get("elements", [])
	for i in range(elements.size() - 1, -1, -1):
		if typeof(elements[i]) != TYPE_DICTIONARY:
			continue
		var el: Dictionary = elements[i]
		if _rect(el).grow(4.0).has_point(screen):
			return str(el.get("id", ""))
	return ""

func _point(local: Vector2) -> Vector2:
	return _stage.get_global_transform_with_canvas() * local

func _world() -> bool:
	var tree := get_tree()
	return tree != null and tree.get_first_node_in_group("drone") != null

func _caption(key: String) -> Label:
	var label := Label.new()
	label.text = tr(key)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.62, 0.95, 0.55))
	return label

func _slider(key: String, mn: float, mx: float, step: float, on_change: Callable) -> HSlider:
	return _slider_into(_box, key, mn, mx, step, on_change)

func _slider_into(parent: Node, key: String, mn: float, mx: float, step: float, on_change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = tr(key)
	label.custom_minimum_size = Vector2(132, 0)
	var slider := HSlider.new()
	slider.min_value = mn
	slider.max_value = mx
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(120, 20)
	slider.focus_mode = Control.FOCUS_ALL
	slider.value_changed.connect(on_change)
	slider.drag_ended.connect(func(_changed: bool): _save_live())
	row.add_child(label)
	row.add_child(slider)
	parent.add_child(row)
	return slider

class Stage extends Control:
	var host: Control

	func _gui_input(event: InputEvent) -> void:
		if host != null and host.has_method("_stage_input"):
			host.call("_stage_input", event)

	func _draw() -> void:
		if host != null and host.has_method("_paint"):
			host.call("_paint", self)
