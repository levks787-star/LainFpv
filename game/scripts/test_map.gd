extends Node3D

func _ready() -> void:
	var grass := Color(0.34, 0.40, 0.30)
	var concrete := Color(0.48, 0.50, 0.52)
	var concrete_dark := Color(0.40, 0.42, 0.40)
	var pillar := Color(0.55, 0.56, 0.58)
	var gate := Color(0.93, 0.42, 0.08)
	_body(Vector3(0, -0.5, 0), Vector3(100, 1, 100), grass)
	_body(Vector3(-2.4, 0.45, -4.0), Vector3(1.1, 0.9, 1.1), concrete)
	_body(Vector3(3.2, 0.6, -6.5), Vector3(1.4, 1.2, 1.0), concrete_dark)
	_body(Vector3(1.2, 0.35, -8.0), Vector3(0.7, 0.7, 0.7), concrete)
	_body(Vector3(-5.0, 1.4, -14.0), Vector3(0.45, 2.8, 0.45), pillar)
	_body(Vector3(4.6, 1.5, -16.5), Vector3(0.4, 3.0, 0.4), pillar)
	_body(Vector3(-0.95, 0.8, -11.0), Vector3(0.16, 1.6, 0.16), gate)
	_body(Vector3(0.95, 0.8, -11.0), Vector3(0.16, 1.6, 0.16), gate)
	_body(Vector3(0.0, 1.68, -11.0), Vector3(2.06, 0.16, 0.16), gate)

func _body(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mesh.material = mat
	mesh_inst.mesh = mesh
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(mesh_inst)
	body.add_child(shape_node)
	add_child(body)
