extends RefCounted

# Backdrop for the menu. One low-res 3D view, two dust layers, a vignette.
# Headless runs skip it so the menu tests stay a layout check.

static func attach(host: Control) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_view(host)
	_motes(host, 34, 0.55, 14.0, 0.22)
	_motes(host, 18, 1.0, 32.0, 0.4)
	_overlay(host, "res://shaders/menu_vignette.gdshader", "Vignette")
	_language(host)
	var fade := ColorRect.new()
	fade.name = "FlightFade"
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.add_to_group("chrome")
	host.add_child(fade)

static func _view(host: Control) -> void:
	var box := SubViewportContainer.new()
	box.name = "Backdrop"
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_to_group("chrome")
	var viewport := SubViewport.new()
	viewport.name = "View"
	viewport.size = Vector2i(800, 450)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	box.add_child(viewport)
	host.add_child(box)
	var world := Node3D.new()
	viewport.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.18, 0.2)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.62)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.035
	env.fog_light_color = Color(0.45, 0.5, 0.55)
	var sky_path := "res://assets/hdri/kloofendal_48d_partly_cloudy_puresky.hdr"
	if ResourceLoader.exists(sky_path):
		var sky_mat := PanoramaSkyMaterial.new()
		sky_mat.panorama = load(sky_path)
		sky_mat.energy_multiplier = 0.55
		var sky := Sky.new()
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.7
	var env_node := WorldEnvironment.new()
	env_node.environment = env
	world.add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	world.add_child(sun)
	_ground(world)
	_silhouette(world)
	_dust(world)
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(-0.05, 0.4, 1.22)
	world.add_child(cam)
	cam.look_at(Vector3(0.58, 0.24, 0.0))
	var holder := Node3D.new()
	holder.set_script(load("res://scripts/menu_loop.gd"))
	var packed := load("res://assets/models/inch5.glb") as PackedScene
	if packed != null:
		var drone := packed.instantiate()
		holder.add_child(drone)
		var props: Array[Node3D] = []
		for node in drone.find_children("*", "Node3D", true, false):
			if str(node.name).begins_with("Prop") and node is Node3D:
				props.append(node)
		props.sort_custom(func(a: Node3D, b: Node3D) -> bool: return str(a.name) < str(b.name))
		holder.props = props
	world.add_child(holder)

static func _ground(world: Node3D) -> void:
	var mesh_inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(28, 28)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.4, 0.37)
	mat.roughness = 0.95
	if ResourceLoader.exists("res://assets/textures/concrete_diff.jpg"):
		mat.albedo_texture = load("res://assets/textures/concrete_diff.jpg")
		mat.uv1_scale = Vector3(7, 7, 1)
	plane.material = mat
	mesh_inst.mesh = plane
	mesh_inst.position = Vector3(0, 0, -2)
	world.add_child(mesh_inst)

static func _silhouette(world: Node3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.27, 0.25)
	mat.roughness = 1.0
	if ResourceLoader.exists("res://assets/textures/blocks_diff.jpg"):
		mat.albedo_texture = load("res://assets/textures/blocks_diff.jpg")
		mat.uv1_scale = Vector3(0.4, 0.4, 1)
	_box(world, Vector3(-2.2, 1.6, -8.5), Vector3(3.2, 3.2, 2.4), mat)
	_box(world, Vector3(1.4, 2.4, -11), Vector3(6.5, 4.8, 4.0), mat)
	_box(world, Vector3(4.8, 3.2, -9), Vector3(0.5, 6.4, 0.5), mat)
	_box(world, Vector3(3.2, 0.7, -6.5), Vector3(2.4, 1.4, 5.5), mat)

static func _box(world: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mesh_inst.mesh = mesh
	mesh_inst.position = pos
	world.add_child(mesh_inst)

static func _dust(world: Node3D) -> void:
	var dust := GPUParticles3D.new()
	dust.amount = 40
	dust.lifetime = 7.0
	dust.preprocess = 3.0
	dust.position = Vector3(0.7, 0.45, 0.3)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.018, 0.018)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(1.0, 0.94, 0.82, 0.45)
	quad.material = mat
	dust.draw_pass_1 = quad
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(1.6, 0.7, 1.1)
	process.direction = Vector3(0.15, 0.2, 0.02)
	process.spread = 35.0
	process.initial_velocity_min = 0.02
	process.initial_velocity_max = 0.1
	process.gravity = Vector3(0.02, 0.03, 0)
	dust.process_material = process
	world.add_child(dust)

static func _motes(host: Control, amount: int, scale: float, speed: float, alpha: float) -> void:
	var motes := GPUParticles2D.new()
	motes.amount = amount
	motes.lifetime = 9.0
	motes.preprocess = 4.0
	motes.position = Vector2(800, 450)
	motes.visibility_rect = Rect2(-900, -600, 1800, 1200)
	motes.texture = _dot()
	motes.add_to_group("chrome")
	var process := ParticleProcessMaterial.new()
	process.particle_flag_disable_z = true
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(860, 500, 1)
	process.direction = Vector3(1, -0.15, 0)
	process.spread = 18.0
	process.initial_velocity_min = speed * 0.6
	process.initial_velocity_max = speed
	process.gravity = Vector3(speed * 0.15, speed * 0.05, 0)
	process.scale_min = 0.35 * scale
	process.scale_max = scale
	process.color = Color(1.0, 0.94, 0.82, alpha)
	motes.process_material = process
	host.add_child(motes)

static func _dot() -> Texture2D:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length() / 7.5
			var t := clampf((d - 0.2) / 0.8, 0.0, 1.0)
			var fade := t * t * (3.0 - 2.0 * t)
			var a := clampf(1.0 - fade, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(image)

static func _overlay(host: Control, path: String, node_name: String) -> void:
	var rect := ColorRect.new()
	rect.name = node_name
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.add_to_group("chrome")
	var mat := ShaderMaterial.new()
	mat.shader = load(path)
	rect.material = mat
	host.add_child(rect)

static func _language(host: Control) -> void:
	var row := HBoxContainer.new()
	row.name = "LangSwitch"
	row.add_to_group("chrome")
	row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	row.offset_left = -250.0
	row.offset_top = -78.0
	row.offset_right = -40.0
	row.offset_bottom = -28.0
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_END
	host.add_child(row)
