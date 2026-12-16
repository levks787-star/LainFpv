extends Node3D

# Primitives only. Whoop ducts are low-poly toruses. Well under 20k triangles.
var _props: Array[Node3D] = []
var _signs: Array[float] = [1.0, -1.0, 1.0, -1.0]

func _ready() -> void:
	rebuild("inch5")

func rebuild(style: String) -> void:
	for child in get_children():
		child.free()
	_props.clear()
	if style == "whoop":
		_build_whoop()
	elif style == "inch3":
		_build_open(0.050, 0.076, Color(0.22, 0.32, 0.48), Color(0.90, 0.55, 0.12), Color(0.10, 0.12, 0.16))
	else:
		_build_open(0.078, 0.120, Color(0.15, 0.15, 0.17), Color(0.75, 0.16, 0.12), Color(0.04, 0.04, 0.05))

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

func _build_open(arm: float, prop: float, frame_color: Color, nose_color: Color, pack_color: Color) -> void:
	var frame := _mat(frame_color)
	var dark := _mat(Color(0.07, 0.07, 0.08))
	var nose := _mat(nose_color)
	var pack := _mat(pack_color)
	var blade_a := _mat(Color(0.88, 0.88, 0.90))
	var blade_b := _mat(Color(0.12, 0.45, 0.85))
	var body := arm * 0.72
	_mesh_box(self, Vector3.ZERO, Vector3(body, arm * 0.20, body), frame)
	_mesh_box(self, Vector3(0, arm * 0.22, arm * 0.05), Vector3(body * 0.55, arm * 0.16, body * 0.95), pack)
	_mesh_box(self, Vector3(0, arm * 0.20, -body * 0.72), Vector3(body * 0.28, arm * 0.14, body * 0.42), nose)
	_motors(arm, prop * 0.5, arm * 0.16, dark, blade_a, blade_b, frame)

func _build_whoop() -> void:
	var guard := _mat(Color(0.82, 0.84, 0.86))
	var dark := _mat(Color(0.08, 0.08, 0.09))
	var canopy := _mat(Color(0.15, 0.16, 0.18))
	var blade_a := _mat(Color(0.95, 0.95, 0.97))
	var blade_b := _mat(Color(0.20, 0.55, 0.95))
	_mesh_box(self, Vector3(0, 0.004, 0), Vector3(0.022, 0.010, 0.022), canopy)
	_mesh_box(self, Vector3(0, 0.010, -0.006), Vector3(0.014, 0.008, 0.016), _mat(Color(0.95, 0.35, 0.15)))
	_motors(0.016, 0.017, 0.010, dark, blade_a, blade_b, guard, true)

func _motors(arm: float, prop_radius: float, motor_h: float, dark: Material, blade_a: Material, blade_b: Material, arm_mat: Material, ducts: bool = false) -> void:
	var mounts: Array[Vector3] = [
		Vector3(-arm, 0.0, -arm),
		Vector3(arm, 0.0, -arm),
		Vector3(arm, 0.0, arm),
		Vector3(-arm, 0.0, arm),
	]
	for i in mounts.size():
		var mount := mounts[i]
		var thick := maxf(arm * 0.18, 0.004)
		var arm_mesh := _mesh_box(self, mount * 0.5, Vector3(thick, thick * 0.65, mount.length()), arm_mat)
		arm_mesh.rotation.y = atan2(mount.x, mount.z)
		_cylinder(mount + Vector3(0, motor_h * 0.5, 0), arm * 0.22, motor_h, dark)
		if ducts:
			_duct(mount + Vector3(0, motor_h + 0.004, 0), prop_radius + 0.0015, prop_radius + 0.0055, arm_mat)
		var prop := Node3D.new()
		prop.name = "Prop%d" % i
		prop.position = mount + Vector3(0, motor_h + 0.004, 0)
		add_child(prop)
		var span := prop_radius * 2.0
		_mesh_box(prop, Vector3.ZERO, Vector3(span, 0.002, prop_radius * 0.22), blade_a)
		_mesh_box(prop, Vector3.ZERO, Vector3(prop_radius * 0.22, 0.002, span), blade_b)
		_props.append(prop)

func _duct(pos: Vector3, inner: float, outer: float, mat: Material) -> void:
	var inst := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 16
	mesh.ring_segments = 8
	mesh.material = mat
	inst.mesh = mesh
	inst.position = pos
	add_child(inst)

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
