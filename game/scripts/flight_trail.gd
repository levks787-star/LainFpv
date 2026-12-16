extends Node3D

const SPACING := 0.28
const MAX_POINTS := 1600
const HALF := 0.08

var _points := PackedVector3Array()
var _mesh := ArrayMesh.new()
var _view: MeshInstance3D

func _ready() -> void:
	process_physics_priority = 15
	_view = MeshInstance3D.new()
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.55, 1.0, 0.62, 1.0)
	_view.material_override = mat
	_view.mesh = _mesh
	add_child(_view)

func _physics_process(_delta: float) -> void:
	if not Settings.on("osd", "trail", true):
		if not _points.is_empty():
			_points = PackedVector3Array()
			_mesh.clear_surfaces()
		return
	var drone := get_tree().get_first_node_in_group("drone") as Node3D
	if drone == null:
		return
	var pos := drone.global_position
	if not _points.is_empty() and _points[_points.size() - 1].distance_to(pos) < SPACING:
		return
	_points.append(pos)
	if _points.size() > MAX_POINTS:
		_points = _points.slice(_points.size() - MAX_POINTS)
	_rebuild()

func _rebuild() -> void:
	_mesh.clear_surfaces()
	if _points.size() < 2:
		return
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var count := _points.size()
	for i in count:
		var fade := float(i + 1) / float(count)
		var tint := Color(0.45, 1.0, 0.55, 0.12 + 0.72 * fade)
		verts.append(_points[i] + Vector3(0.0, -HALF, 0.0))
		verts.append(_points[i] + Vector3(0.0, HALF, 0.0))
		colors.append(tint)
		colors.append(tint)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
