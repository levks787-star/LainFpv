extends RefCounted

# Distance and angle pop-in. Full-map mode leaves only Godot's frustum culling.

static func enabled() -> bool:
	return Settings.on("graphics", "full_map", true)

static func refresh(root: Node) -> void:
	if root == null:
		return
	var whole := enabled()
	_walk(root, whole)

static func hidden_by_distance(root: Node) -> int:
	var count := 0
	_count(root, count)
	return _count_value

static var _count_value := 0

static func _count(node: Node, _acc: int) -> void:
	if node is GeometryInstance3D:
		var geo := node as GeometryInstance3D
		var end := geo.visibility_range_end
		var grass := bool(geo.get_meta("yard_grass", false))
		if end > 0.0 and not (grass and end >= 40.0):
			_count_value += 1
	for child in node.get_children():
		_count(child, 0)

static func count_distance_culled(root: Node) -> int:
	_count_value = 0
	_count(root, 0)
	return _count_value

static func _walk(node: Node, whole: bool) -> void:
	if node is GeometryInstance3D:
		var geo := node as GeometryInstance3D
		if not geo.has_meta("yard_saved_end"):
			geo.set_meta("yard_saved_end", geo.visibility_range_end)
			geo.set_meta("yard_saved_begin", geo.visibility_range_begin)
			geo.set_meta("yard_saved_fade", int(geo.visibility_range_fade_mode))
		var saved_end := float(geo.get_meta("yard_saved_end"))
		var grass := str(node.name).begins_with("Grass") or bool(geo.get_meta("yard_grass", false))
		if whole:
			# Grass may keep a long smooth fade. Short ranges pop, so drop them.
			if grass and saved_end >= 40.0:
				geo.visibility_range_begin = float(geo.get_meta("yard_saved_begin"))
				geo.visibility_range_end = saved_end
				geo.visibility_range_fade_mode = int(geo.get_meta("yard_saved_fade"))
			else:
				geo.visibility_range_begin = 0.0
				geo.visibility_range_end = 0.0
				geo.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			geo.lod_bias = 128.0
			geo.ignore_occlusion_culling = true
		else:
			geo.visibility_range_begin = float(geo.get_meta("yard_saved_begin"))
			geo.visibility_range_end = saved_end
			geo.visibility_range_fade_mode = int(geo.get_meta("yard_saved_fade"))
			geo.lod_bias = 1.0
			geo.ignore_occlusion_culling = false
	for child in node.get_children():
		_walk(child, whole)
