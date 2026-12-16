extends RefCounted

# Applies the saved graphics preset to the live world. Leaves the sky, sun
# colour and fog colour alone so each map can set its own mood.

static func apply_world() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var env_node := tree.root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var sun := tree.root.find_child("Sun", true, false) as DirectionalLight3D
	if env_node == null or env_node.environment == null:
		return
	var env := env_node.environment
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.ssao_enabled = Settings.on("graphics", "ssao", true)
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.35
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.35
	env.glow_enabled = Settings.on("graphics", "glow", true)
	env.glow_intensity = 0.4
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.05
	env.fog_enabled = Settings.on("graphics", "fog", true)
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.011
	env.fog_aerial_perspective = 0.45
	env.fog_sky_affect = 0.8
	var shadows: bool = Settings.on("graphics", "shadows", true)
	var splits := int(Settings.get_value("graphics", "splits", 2))
	var distance := float(Settings.get_value("graphics", "distance", 80.0))
	if sun != null:
		sun.shadow_enabled = shadows
		sun.directional_shadow_blend_splits = true
		sun.directional_shadow_fade_start = 0.82
		sun.directional_shadow_max_distance = distance
		sun.light_angular_distance = 0.55
		sun.shadow_bias = 0.03
		sun.shadow_normal_bias = 0.8
		if splits >= 4:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		elif splits >= 2:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		else:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	var method := RenderingServer.get_current_rendering_method()
	var want_gi: bool = Settings.on("graphics", "sdfgi", false) and method == "forward_plus"
	env.sdfgi_enabled = want_gi
	if want_gi:
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.5
		env.sdfgi_energy = 0.55
		env.sdfgi_use_occlusion = true
