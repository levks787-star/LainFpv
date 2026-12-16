extends Node3D

var walls: Array = []
var hum_points: Array[Vector3] = []
var tree_points: Array[Vector3] = []
var creak_points: Array[Vector3] = []

func _ready() -> void:
	add_to_group("map")
	var grass := Color(0.34, 0.40, 0.30)
	var concrete := Color(0.48, 0.50, 0.52)
	var concrete_dark := Color(0.40, 0.42, 0.40)
	var pillar := Color(0.55, 0.56, 0.58)
	var gate := Color(0.93, 0.42, 0.08)
	var metal := Color(0.45, 0.47, 0.50)
	_body(Vector3(0, -0.5, 0), Vector3(100, 1, 100), grass, false)
	_body(Vector3(-2.4, 0.45, -4.0), Vector3(1.1, 0.9, 1.1), concrete, true)
	_body(Vector3(3.2, 0.6, -6.5), Vector3(1.4, 1.2, 1.0), concrete_dark, true)
	_body(Vector3(1.2, 0.35, -8.0), Vector3(0.7, 0.7, 0.7), concrete, true)
	_body(Vector3(-5.0, 1.4, -14.0), Vector3(0.45, 2.8, 0.45), pillar, true)
	_body(Vector3(4.6, 1.5, -16.5), Vector3(0.4, 3.0, 0.4), pillar, true)
	_body(Vector3(-0.95, 0.8, -11.0), Vector3(0.16, 1.6, 0.16), gate, true)
	_body(Vector3(0.95, 0.8, -11.0), Vector3(0.16, 1.6, 0.16), gate, true)
	_body(Vector3(0.0, 1.68, -11.0), Vector3(2.06, 0.16, 0.16), gate, true)
	creak_points = [
		Vector3(-5.0, 1.4, -14.0),
		Vector3(4.6, 1.5, -16.5),
		Vector3(0.0, 1.68, -11.0),
		Vector3(1.12, 1.4, -5.7),
	]
	_lamp(Vector3(-2.4, 1.05, -4.0), true)
	_lamp(Vector3(3.2, 1.32, -6.5), false)
	_tree(Vector3(6.2, 0.0, -3.2), 3.4)
	_tree(Vector3(-7.0, 0.0, -7.5), 4.1)
	_tree(Vector3(1.5, 0.0, -18.0), 3.6)
	_bush(Vector3(-2.4, 0.0, -3.6))
	_bush(Vector3(5.2, 0.0, -9.2))
	_bush(Vector3(-4.2, 0.0, -2.2))
	_bush(Vector3(7.4, 0.0, -12.0))
	_props()
	_scaffold(metal)

func _props() -> void:
	_rigid(Vector3(-1.15, 0.08, -5.15), 0.034, 0.11, 0.05, Color(0.72, 0.18, 0.14))
	_rigid(Vector3(-0.9, 0.08, -5.35), 0.032, 0.10, 0.045, Color(0.75, 0.76, 0.78))
	_rigid(Vector3(-0.65, 0.08, -5.1), 0.03, 0.12, 0.04, Color(0.18, 0.32, 0.62))
	_rigid(Vector3(-0.4, 0.12, -5.4), 0.02, 0.2, 0.03, Color(0.25, 0.48, 0.28))
	_rigid(Vector3(-0.15, 0.12, -5.15), 0.018, 0.18, 0.025, Color(0.62, 0.78, 0.7))

func _scaffold(metal: Color) -> void:
	_body(Vector3(0.55, 0.7, -5.7), Vector3(0.06, 1.4, 0.06), metal, true)
	_body(Vector3(1.7, 0.7, -5.7), Vector3(0.06, 1.4, 0.06), metal, true)
	_body(Vector3(1.12, 1.42, -5.7), Vector3(1.25, 0.05, 0.05), metal, true)
	var film := MeshInstance3D.new()
	film.name = "Film"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.05, 1.15)
	plane.subdivide_width = 8
	plane.subdivide_depth = 6
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/film.gdshader")
	plane.material = mat
	film.mesh = plane
	film.position = Vector3(1.12, 0.82, -5.55)
	film.rotation_degrees = Vector3(90, 0, 0)
	film.set_script(load("res://scripts/film_flutter.gd"))
	add_child(film)

func _lamp(pos: Vector3, with_light: bool) -> void:
	_body(pos, Vector3(0.26, 0.18, 0.16), Color(0.12, 0.12, 0.13), false)
	var bulb := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.09
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.86, 0.45)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.3)
	mat.emission_energy_multiplier = 1.6
	mat.roughness = 1.0
	mesh.material = mat
	bulb.mesh = mesh
	bulb.position = pos + Vector3(0, 0.14, 0)
	add_child(bulb)
	hum_points.append(pos)
	if with_light:
		var light := OmniLight3D.new()
		light.position = bulb.position
		light.light_color = Color(1.0, 0.9, 0.7)
		light.light_energy = 0.4
		light.omni_range = 4.5
		light.shadow_enabled = false
		add_child(light)

func _tree(pos: Vector3, tall: float) -> void:
	var trunk_h := tall * 0.42
	_cylinder(pos + Vector3(0, trunk_h * 0.5, 0), 0.07, trunk_h, Color(0.36, 0.26, 0.16), false)
	_sphere(pos + Vector3(0, trunk_h + tall * 0.22, 0), tall * 0.22, Color(0.24, 0.40, 0.22))
	tree_points.append(pos + Vector3(0, trunk_h, 0))

func _bush(pos: Vector3) -> void:
	_sphere(pos + Vector3(0, 0.28, 0), 0.32, Color(0.28, 0.42, 0.2))
	tree_points.append(pos + Vector3(0, 0.28, 0))

func _rigid(pos: Vector3, radius: float, height: float, mass: float, color: Color) -> void:
	var body := RigidBody3D.new()
	body.position = pos
	body.mass = mass
	body.linear_damp = 0.2
	body.angular_damp = 0.45
	body.collision_layer = 1
	body.collision_mask = 1
	body.contact_monitor = true
	body.max_contacts_reported = 1
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	var mat := _mat(color)
	mesh.material = mat
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	body.add_child(inst)
	body.add_child(shape)
	body.set_script(load("res://scripts/knock_prop.gd"))
	add_child(body)

func _body(pos: Vector3, size: Vector3, color: Color, echo: bool) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	mesh_inst.mesh = mesh
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(mesh_inst)
	body.add_child(shape_node)
	add_child(body)
	if echo:
		walls.append({"center": pos, "half": size * 0.5})

func _cylinder(pos: Vector3, radius: float, height: float, color: Color, collide: bool) -> void:
	var inst := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	mesh.material = _mat(color)
	inst.mesh = mesh
	inst.position = pos
	add_child(inst)
	if collide:
		var body := StaticBody3D.new()
		body.position = pos
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = radius
		cyl.height = height
		shape.shape = cyl
		body.add_child(shape)
		add_child(body)

func _sphere(pos: Vector3, radius: float, color: Color) -> void:
	var inst := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = _mat(color)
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
