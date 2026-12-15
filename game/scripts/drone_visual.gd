extends Node3D

# Built-in primitives only. About 300 triangles: 7 boxes, 4 arms,
# 4 motor cylinders (8 sides) and 8 prop blades.
var _props: Array[Node3D] = []
var _signs: Array[float] = [1.0, -1.0, 1.0, -1.0]

func _ready() -> void:
	var frame := _mat(Color(0.15, 0.15, 0.17))
	var dark := _mat(Color(0.07, 0.07, 0.08))
	var nose := _mat(Color(0.75, 0.16, 0.12))
	var battery := _mat(Color(0.04, 0.04, 0.05))
	var blade_a := _mat(Color(0.88, 0.88, 0.90))
	var blade_b := _mat(Color(0.12, 0.45, 0.85))
	_mesh_box(self, Vector3.ZERO, Vector3(0.056, 0.016, 0.056), frame)
	_mesh_box(self, Vector3(0, 0.018, 0.004), Vector3(0.032, 0.014, 0.060), battery)
	_mesh_box(self, Vector3(0, 0.018, -0.042), Vector3(0.018, 0.012, 0.026), nose)
	var mounts: Array[Vector3] = [
		Vector3(-0.078, 0.0, -0.078),
		Vector3(0.078, 0.0, -0.078),
		Vector3(0.078, 0.0, 0.078),
		Vector3(-0.078, 0.0, 0.078),
	]
	for i in mounts.size():
		var mount := mounts[i]
		var arm := _mesh_box(self, mount * 0.5, Vector3(0.012, 0.008, mount.length()), frame)
		arm.rotation.y = atan2(mount.x, mount.z)
		_cylinder(mount + Vector3(0, 0.014, 0), 0.014, 0.018, dark)
		var prop := Node3D.new()
		prop.name = "Prop%d" % i
		prop.position = mount + Vector3(0, 0.028, 0)
		add_child(prop)
		_mesh_box(prop, Vector3.ZERO, Vector3(0.120, 0.003, 0.016), blade_a)
		_mesh_box(prop, Vector3.ZERO, Vector3(0.016, 0.003, 0.120), blade_b)
		_props.append(prop)

func _process(delta: float) -> void:
	var drone := get_parent() as DroneBody
	if drone == null:
		return
	var motors := drone.get_motor_outputs()
	for i in _props.size():
		var command := 0.0
		if i < motors.size():
			command = motors[i]
		_props[i].rotate_y(_signs[i] * command * 90.0 * delta)

func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat

func _mesh_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	inst.mesh = mesh
	inst.position = pos
	parent.add_child(inst)
	return inst

func _cylinder(pos: Vector3, radius: float, height: float, mat: Material) -> void:
	var inst := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	mesh.material = mat
	inst.mesh = mesh
	inst.position = pos
	add_child(inst)
