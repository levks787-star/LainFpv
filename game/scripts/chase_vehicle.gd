extends Node3D

const Routes = preload("res://scripts/chase_routes.gd")
const SynthLib = preload("res://scripts/synth.gd")
const CAR_SCENE := "res://assets/cc0/kenney/race-future.glb"

var route_id := ""
var kind := "car"
var kmh := 80.0
var broken := false
var piece_count := 0
var respawned := false
var distance_m := 0.0
var _s := 0.0
var _spin := 0.0
var _length := 1.0
var _visual: Node3D
var _pivot: Node3D
var _wheels: Array[Node3D] = []
var _wheel_radius := 0.45
var _head: SpotLight3D
var _tail: OmniLight3D
var _dust: CPUParticles3D
var _engine: AudioStreamPlayer3D
var _boom: AudioStreamPlayer3D
var _parts: Array[MeshInstance3D] = []
var _debris: Array[Node] = []
var _debris_left: Array[float] = []
var _respawn_in := -1.0
var _prev_speed := 0.0

func setup(route: String, vehicle: String, speed_kmh: float) -> void:
	route_id = route
	kind = "stroller" if vehicle == "stroller" else "car"
	kmh = clampf(speed_kmh, 40.0, 160.0)
	_length = maxf(Routes.length(route_id), 0.01)
	_build()
	_place(0.0, 0.0)

func _physics_process(delta: float) -> void:
	if route_id == "":
		return
	if _shot_freeze() and not broken:
		return
	var speed := Routes.speed_mps(route_id, _s, kmh, kind)
	_s = fposmod(_s + speed * delta, _length)
	distance_m = _s
	if not broken:
		_place(_s, delta)
		_spin_wheels(speed, delta)
		_audio(speed)
		_dust.emitting = speed > 4.0
		_touch_drone()
	else:
		_engine.volume_db = -80.0
		_dust.emitting = false
		_respawn_in -= delta
		if _respawn_in <= 0.0:
			_respawn()
	_age_debris(delta)
	_prev_speed = speed

func _shot_freeze() -> bool:
	return get_tree() != null and get_tree().get_first_node_in_group("chase_shot_freeze") != null

func notify_hit(from: Vector3, impulse: Vector3) -> void:
	if kind != "stroller" or broken:
		return
	_break(from, impulse)

func set_lights(night: bool) -> void:
	if _head != null:
		_head.light_energy = 7.5 if night else 0.0
		_head.visible = night
	if _tail != null:
		_tail.light_energy = 1.4 if night else 0.35

func _place(dist: float, delta: float) -> void:
	var point := Routes.sample(route_id, dist)
	var forward := Routes.tangent(route_id, dist)
	var hy := point.y
	var world := get_world_3d()
	if world != null:
		var hit := Routes.snap_hit(world.direct_space_state, point)
		if not hit.is_empty():
			hy = float((hit.get("position", point) as Vector3).y)
	global_position = Vector3(point.x, hy, point.z)
	var curve := Routes.curvature(route_id, dist)
	var speed := Routes.speed_mps(route_id, dist, kmh, kind)
	var accel := (speed - _prev_speed) / maxf(delta, 0.001)
	var roll := clampf(-curve * speed * 0.09, -0.28, 0.28)
	var pitch := clampf(-accel * 0.012, -0.1, 0.12)
	if kind == "stroller":
		roll += sin(dist * 3.4) * 0.28
		pitch += sin(dist * 7.0) * 0.08
		global_position.y += absf(sin(dist * 9.0)) * 0.05
	if _pivot != null:
		_pivot.transform.basis = Basis(Vector3.FORWARD, roll) * Basis(Vector3.RIGHT, pitch)
	global_transform.basis = Routes.basis_along(forward, 0.0, 0.0)

func _spin_wheels(speed: float, delta: float) -> void:
	_spin += speed / _wheel_radius * delta
	for wheel in _wheels:
		if is_instance_valid(wheel):
			wheel.rotation.x = _spin

func _audio(speed: float) -> void:
	var cap := 160.0 / 3.6 * (1.35 if kind == "stroller" else 1.0)
	var t := clampf(speed / cap, 0.0, 1.0)
	if kind == "stroller":
		_engine.pitch_scale = lerpf(1.15, 2.15, t) + sin(_s * 6.0) * 0.08
		_engine.volume_db = lerpf(-10.0, -2.0, t)
	else:
		_engine.pitch_scale = lerpf(0.62, 1.65, t)
		_engine.volume_db = lerpf(-6.0, 1.0, t)

func _touch_drone() -> void:
	if kind != "stroller":
		return
	var drone := get_tree().get_first_node_in_group("drone") as Node3D
	if drone == null:
		return
	var rel := global_position - drone.global_position
	if rel.length() > 1.7:
		return
	if absf(rel.y) > 1.05:
		return
	var push := rel
	if push.length() < 0.05:
		push = Vector3(0.2, 0.4, 1.0)
	notify_hit(drone.global_position, push.normalized() * 7.5 + Vector3.UP * 3.0)

func _break(from: Vector3, impulse: Vector3) -> void:
	broken = true
	respawned = false
	_respawn_in = 3.0
	piece_count = 0
	if _visual != null:
		_visual.visible = false
	if _head != null:
		_head.visible = false
	var host := get_parent() if get_parent() != null else self
	for part in _parts:
		if not is_instance_valid(part):
			continue
		var body := RigidBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 1
		body.mass = float(part.get_meta("mass", 1.0))
		body.add_to_group("chase_debris")
		var mesh := MeshInstance3D.new()
		mesh.mesh = part.mesh
		mesh.material_override = part.material_override
		body.add_child(mesh)
		var shape_node := CollisionShape3D.new()
		shape_node.shape = _shape_for(part)
		body.add_child(shape_node)
		host.add_child(body)
		body.global_transform = part.global_transform
		var dir := impulse.normalized() if impulse.length() > 0.01 else Vector3.UP
		var side := dir.cross(Vector3.UP).normalized()
		var kick := dir * randf_range(2.2, 4.4) + Vector3.UP * randf_range(2.0, 4.5) + side * randf_range(-1.5, 1.5)
		kick += (part.global_position - from).normalized() * 1.5
		body.apply_central_impulse(kick * body.mass)
		body.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * body.mass)
		_debris.append(body)
		_debris_left.append(4.0)
		piece_count += 1
	if _boom != null:
		_boom.play()

func _respawn() -> void:
	broken = false
	respawned = true
	_respawn_in = -1.0
	if _visual != null:
		_visual.visible = true
	if _head != null:
		_head.visible = _head.light_energy > 0.05

func _age_debris(delta: float) -> void:
	var i := _debris.size() - 1
	while i >= 0:
		_debris_left[i] -= delta
		if _debris_left[i] <= 0.0:
			var node := _debris[i]
			if is_instance_valid(node):
				node.queue_free()
			_debris.remove_at(i)
			_debris_left.remove_at(i)
		i -= 1

func _build() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	_visual = Node3D.new()
	_visual.name = "Visual"
	_pivot.add_child(_visual)
	if kind == "stroller":
		_build_stroller()
		_visual.scale = Vector3.ONE * 1.75
		_wheel_radius = 0.18 * 1.75
	else:
		_build_car()
		_wheel_radius = 0.3 * (4.35 / 2.66)
	_head = SpotLight3D.new()
	_head.position = Vector3(0, 0.55, -1.3)
	_head.rotation_degrees = Vector3(-8, 180, 0)
	_head.spot_range = 28.0
	_head.spot_angle = 28.0
	_head.light_color = Color(1.0, 0.95, 0.82)
	_head.shadow_enabled = false
	_head.visible = false
	_pivot.add_child(_head)
	_tail = OmniLight3D.new()
	_tail.position = Vector3(0, 0.45, 1.35)
	_tail.omni_range = 3.5
	_tail.light_color = Color(1.0, 0.16, 0.08)
	_tail.light_energy = 0.35
	_pivot.add_child(_tail)
	_dust = CPUParticles3D.new()
	_dust.position = Vector3(0, 0.15, 1.1)
	_dust.amount = 28
	_dust.lifetime = 0.7
	_dust.explosiveness = 0.05
	_dust.direction = Vector3(0, 0.35, 1)
	_dust.spread = 28.0
	_dust.initial_velocity_min = 0.4
	_dust.initial_velocity_max = 1.8
	_dust.gravity = Vector3(0, -1.2, 0)
	_dust.scale_amount_min = 0.15
	_dust.scale_amount_max = 0.45
	var dust_mat := StandardMaterial3D.new()
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.albedo_color = Color(0.62, 0.52, 0.38, 0.35)
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	quad.material = dust_mat
	_dust.mesh = quad
	_dust.emitting = false
	_pivot.add_child(_dust)
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = SynthLib.engine()
	_engine.autoplay = true
	_engine.max_distance = 70.0
	_engine.unit_size = 10.0
	_engine.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	_engine.bus = "Master"
	add_child(_engine)
	_boom = AudioStreamPlayer3D.new()
	_boom.stream = SynthLib.boing()
	_boom.max_distance = 40.0
	_boom.unit_size = 8.0
	_boom.bus = "Master"
	add_child(_boom)

func _build_car() -> void:
	var packed := load(CAR_SCENE) as PackedScene
	if packed == null:
		push_error("LainFpv chase car missing")
		return
	var model := packed.instantiate()
	var fit := 4.35 / 2.66
	model.scale = Vector3.ONE * fit
	model.rotation_degrees = Vector3(0, 180, 0)
	_visual.add_child(model)
	_collect_wheels(model)

func _collect_wheels(node: Node) -> void:
	if str(node.name).to_lower().find("wheel") >= 0 and node is Node3D:
		_wheels.append(node)
	for child in node.get_children():
		_collect_wheels(child)

func _build_stroller() -> void:
	_part(Vector3(0, 0.42, 0.05), Vector3(0.46, 0.08, 0.72), Color(0.22, 0.23, 0.26), 2.2, "frame")
	_part(Vector3(0, 0.62, 0.12), Vector3(0.5, 0.28, 0.48), Color(0.86, 0.78, 0.62), 1.1, "basket")
	_part(Vector3(0, 0.92, -0.02), Vector3(0.52, 0.28, 0.42), Color(0.55, 0.78, 0.92), 0.6, "canopy")
	_part(Vector3(0, 0.78, 0.42), Vector3(0.06, 0.46, 0.06), Color(0.72, 0.74, 0.78), 0.4, "handle")
	for x in [-0.22, 0.22]:
		for z in [-0.22, 0.18]:
			_wheel_part(Vector3(x, 0.18, z))

func _part(pos: Vector3, size: Vector3, color: Color, mass: float, piece_name: String) -> void:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	mesh_inst.name = piece_name
	mesh_inst.material_override = _paint(color, 0.15)
	mesh_inst.set_meta("mass", mass)
	mesh_inst.set_meta("shape", "box")
	_visual.add_child(mesh_inst)
	_parts.append(mesh_inst)

func _wheel_part(pos: Vector3) -> void:
	var pivot := Node3D.new()
	pivot.position = pos
	pivot.name = "wheel"
	_visual.add_child(pivot)
	_wheels.append(pivot)
	var mesh_inst := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.18
	cyl.bottom_radius = 0.18
	cyl.height = 0.08
	mesh_inst.mesh = cyl
	mesh_inst.rotation_degrees = Vector3(0, 0, 90)
	mesh_inst.material_override = _paint(Color(0.08, 0.08, 0.09), 0.05)
	mesh_inst.set_meta("mass", 0.35)
	mesh_inst.set_meta("shape", "wheel")
	pivot.add_child(mesh_inst)
	_parts.append(mesh_inst)

func _paint(color: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	return mat

func _shape_for(part: MeshInstance3D) -> Shape3D:
	if str(part.get_meta("shape", "")) == "wheel":
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.18
		cyl.height = 0.08
		return cyl
	var box := BoxShape3D.new()
	if part.mesh is BoxMesh:
		box.size = (part.mesh as BoxMesh).size
	else:
		box.size = Vector3(0.2, 0.2, 0.2)
	return box
