extends Control

var kind := ""
var ink := Color.WHITE
var accent := Color.WHITE
var warn := Color.ORANGE
var levels := PackedFloat32Array()
var motors := PackedFloat32Array()
var roll_deg := 0.0
var pitch_deg := 0.0
var heading_deg := 0.0
var style := "wave"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	match kind:
		"crosshair":
			_cross()
		"horizon":
			_horizon()
		"heading":
			_heading()
		"rpm":
			_rpm()
		"cava_bars":
			_bars()
		"cava_wave":
			if style == "circle":
				_circle()
			else:
				_wave()

func _cross() -> void:
	var center := size * 0.5
	var arm := minf(size.x, size.y) * 0.42
	var gap := minf(8.0, arm * 0.28)
	var col := accent
	draw_line(center + Vector2(gap, 0), center + Vector2(arm, 0), col, 2.0, true)
	draw_line(center - Vector2(gap, 0), center - Vector2(arm, 0), col, 2.0, true)
	draw_line(center + Vector2(0, gap), center + Vector2(0, arm), col, 2.0, true)
	draw_line(center - Vector2(0, gap), center - Vector2(0, arm), col, 2.0, true)
	draw_rect(Rect2(center - Vector2(1, 1), Vector2(2, 2)), col, true)

func _horizon() -> void:
	var center := size * 0.5
	var shift := clampf(pitch_deg / 35.0, -1.0, 1.0) * size.y * 0.35
	var ang := deg_to_rad(-roll_deg)
	var reach := Vector2(size.x * 0.46, 0).rotated(ang)
	var mid := center + Vector2(0, shift).rotated(ang)
	draw_line(mid - reach, mid + reach, accent, 2.0, true)
	draw_line(mid - reach.rotated(deg_to_rad(90)) * 0.08, mid + reach.rotated(deg_to_rad(90)) * 0.08, ink, 2.0, true)
	for step in [10, 20]:
		var dy := (float(step) / 35.0) * size.y * 0.35
		var up := mid + Vector2(0, -dy).rotated(ang)
		var down := mid + Vector2(0, dy).rotated(ang)
		var tick := Vector2(size.x * 0.12, 0).rotated(ang)
		draw_line(up - tick, up + tick, ink.lerp(accent, 0.4), 1.5, true)
		draw_line(down - tick, down + tick, warn.lerp(ink, 0.5), 1.5, true)

func _heading() -> void:
	var letters: Array[String] = ["N", "E", "S", "W"]
	var mid_x := size.x * 0.5
	draw_line(Vector2(8, size.y - 4), Vector2(size.x - 8, size.y - 4), ink, 1.5, true)
	draw_line(Vector2(mid_x, 2), Vector2(mid_x, size.y - 2), accent, 2.0, true)
	var font := ThemeDB.fallback_font
	var loaded = load("res://assets/fonts/DejaVuSansMono.ttf")
	if loaded is Font:
		font = loaded
	for i in 8:
		var deg := float(i) * 45.0
		var delta := wrapf(deg - heading_deg, -180.0, 180.0)
		var x := mid_x + delta / 180.0 * size.x
		if x < 0.0 or x > size.x:
			continue
		draw_line(Vector2(x, size.y - 10), Vector2(x, size.y - 4), ink, 1.5, true)
		if i % 2 == 0:
			var label := letters[i / 2]
			var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(font, Vector2(x - width * 0.5, 16), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, accent if label == "N" else ink)

func _rpm() -> void:
	var count := maxi(motors.size(), 4)
	var gap := 4.0
	var bw := (size.x - gap * float(count + 1)) / float(count)
	for i in count:
		var level := 0.0
		if i < motors.size():
			level = clampf(motors[i], 0.0, 1.0)
		var h := maxf(2.0, level * (size.y - 16.0))
		var x := gap + float(i) * (bw + gap)
		var col := accent.lerp(warn, level)
		draw_rect(Rect2(x, size.y - h, bw, h), col, true)
	var font = load("res://assets/fonts/DejaVuSansMono.ttf")
	if font is Font:
		draw_string(font, Vector2(2, 12), "RPM", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)

func _bars() -> void:
	var count := levels.size()
	if count < 2:
		return
	var gap := 2.0
	var bw := maxf(2.0, (size.x - gap * float(count + 1)) / float(count))
	for i in count:
		var level := clampf(levels[i], 0.0, 1.0)
		var h := maxf(1.0, level * size.y)
		var x := gap + float(i) * (bw + gap)
		draw_rect(Rect2(x, size.y - h, bw, h), accent.lerp(warn, level), true)

func _wave() -> void:
	var count := levels.size()
	if count < 2:
		return
	var mid := size.y * 0.5
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in count:
		var x := size.x * float(i) / float(count - 1)
		var amp := clampf(levels[i], 0.0, 1.0) * mid
		top.append(Vector2(x, mid - amp))
		bottom.append(Vector2(x, mid + amp))
	var fill := PackedVector2Array()
	for i in count:
		fill.append(top[i])
	for i in range(count - 1, -1, -1):
		fill.append(bottom[i])
	draw_colored_polygon(fill, Color(accent.r, accent.g, accent.b, 0.28))
	draw_polyline(top, accent, 2.0, true)
	draw_polyline(bottom, warn, 2.0, true)

func _circle() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.28
	var count := levels.size()
	if count < 2:
		return
	draw_arc(center, radius * 0.45, 0.0, TAU, 40, ink, 1.2, true)
	for i in count:
		var ang := TAU * float(i) / float(count)
		var level := clampf(levels[i], 0.0, 1.0)
		var dir := Vector2(cos(ang), sin(ang))
		var inner := center + dir * radius * 0.45
		var outer := center + dir * radius * (0.55 + level)
		draw_line(inner, outer, accent.lerp(warn, level), 2.5, true)
