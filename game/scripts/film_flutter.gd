extends MeshInstance3D

func _process(_delta: float) -> void:
	var mat := get_active_material(0) as ShaderMaterial
	if mat == null:
		return
	var wind := 0.28
	var flutter := 0.0
	var drone := get_tree().get_first_node_in_group("drone") as DroneBody
	if drone != null:
		var dist := global_position.distance_to(drone.global_position)
		var near := clampf(1.0 - dist / 4.0, 0.0, 1.0)
		var motors := drone.get_motor_outputs()
		var rpm := 0.0
		for value in motors:
			rpm += float(value)
		if not motors.is_empty():
			rpm /= float(motors.size())
		flutter = near * rpm * 0.35
		wind = 0.28 + clampf(drone.get_speed() / 28.0, 0.0, 1.0) * 0.55
	mat.set_shader_parameter("flutter", flutter)
	mat.set_shader_parameter("wind", wind)
