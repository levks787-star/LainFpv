extends Camera3D

var _points := PackedVector3Array()
var _looks := PackedVector3Array()
var _duration := 22.0
var _t := 0.0

func set_path(points: Array, looks: Array) -> void:
	_points = PackedVector3Array()
	_looks = PackedVector3Array()
	for point in points:
		_points.append(point as Vector3)
	for point in looks:
		_looks.append(point as Vector3)
	_t = 0.0
	_apply(0.0)

func _process(delta: float) -> void:
	if _duration <= 0.0:
		return
	_t += delta
	_apply(fmod(_t, _duration) / _duration)

func _apply(u: float) -> void:
	if _points.size() < 2:
		return
	var span := float(_points.size() - 1)
	var x := clampf(u, 0.0, 0.999) * span
	var i := int(floor(x))
	if i > _points.size() - 2:
		i = _points.size() - 2
	var f := x - float(i)
	f = f * f * (3.0 - 2.0 * f)
	global_position = _points[i].lerp(_points[i + 1], f)
	var look := global_position + Vector3(0.0, -1.2, -10.0)
	if _looks.size() > i + 1:
		look = _looks[i].lerp(_looks[i + 1], f)
	elif _looks.size() > i:
		look = _looks[i]
	if global_position.distance_squared_to(look) > 0.04:
		look_at(look, Vector3.UP)
