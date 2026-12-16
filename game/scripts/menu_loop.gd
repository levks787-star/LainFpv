extends Node3D

var props: Array[Node3D] = []
var _signs: Array[float] = [1.0, -1.0, 1.0, -1.0]

func _process(delta: float) -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var angle := t * 0.28
	position = Vector3(0.58 + cos(angle) * 0.36, 0.25 + sin(t * 0.65) * 0.03, sin(angle) * 0.28)
	rotation = Vector3(sin(t * 0.55) * 0.09, PI - angle, sin(t * 0.4) * 0.14)
	for i in props.size():
		var sign := 1.0
		if i < _signs.size():
			sign = _signs[i]
		props[i].rotate_y(sign * delta * 26.0)
