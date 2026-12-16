extends Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	call_deferred("queue_redraw")

func _draw() -> void:
	var col := Color(0.62, 0.95, 0.55, 0.8)
	var margin := 16.0
	var arm := 26.0
	var width := 2.0
	var rect := size
	_corner(Vector2(margin, margin), Vector2(1, 1), arm, width, col)
	_corner(Vector2(rect.x - margin, margin), Vector2(-1, 1), arm, width, col)
	_corner(Vector2(margin, rect.y - margin), Vector2(1, -1), arm, width, col)
	_corner(Vector2(rect.x - margin, rect.y - margin), Vector2(-1, -1), arm, width, col)

func _corner(origin: Vector2, sign: Vector2, arm: float, width: float, col: Color) -> void:
	draw_line(origin, origin + Vector2(sign.x * arm, 0.0), col, width, true)
	draw_line(origin, origin + Vector2(0.0, sign.y * arm), col, width, true)
