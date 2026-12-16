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
	var ultra := str(Settings.get_value("graphics", "preset", "medium")) == "ultra"
	var method := RenderingServer.get_current_rendering_method()
	var forward := method == "forward_plus"
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = Settings.on("graphics", "ssao", true)
	env.glow_enabled = Settings.on("graphics", "glow", true)
	env.fog_enabled = Settings.on("graphics", "fog", true)
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_aerial_perspective = 0.45
	env.fog_sky_affect = 0.8
	if ultra:
		env.tonemap_exposure = 0.92
		env.ssao_radius = 0.85
		env.ssao_intensity = 1.15
		env.ssao_power = 1.25
		env.ssao_light_affect = 0.28
		env.glow_intensity = 0.22
		env.glow_bloom = 0.08
		env.glow_hdr_threshold = 1.12
		env.fog_density = 0.008
		env.adjustment_enabled = true
		env.adjustment_brightness = 0.98
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 0.94
	else:
		env.tonemap_exposure = 1.05
		env.ssao_radius = 1.15
		env.ssao_intensity = 1.35
		env.ssao_power = 1.4
		env.ssao_light_affect = 0.35
		env.glow_intensity = 0.4
		env.glow_bloom = 0.14
		env.glow_hdr_threshold = 1.05
		env.fog_density = 0.011
		env.adjustment_enabled = false
	env.ssr_enabled = ultra and forward
	if ultra and forward:
		env.ssr_max_steps = 32
		env.ssr_fade_in = 0.12
		env.ssr_fade_out = 1.6
		env.ssr_depth_tolerance = 0.25
	env.ssil_enabled = ultra and forward
	if ultra and forward:
		env.ssil_radius = 2.4
		env.ssil_intensity = 0.55
		env.ssil_sharpness = 0.25
	env.volumetric_fog_enabled = ultra and forward and Settings.on("graphics", "fog", true)
	if ultra and forward:
		env.volumetric_fog_density = 0.012
		env.volumetric_fog_albedo = env.fog_light_color
		env.volumetric_fog_length = 90.0
		env.volumetric_fog_ambient_inject = 0.35
	var shadows: bool = Settings.on("graphics", "shadows", true)
	var splits := int(Settings.get_value("graphics", "splits", 2))
	var distance := float(Settings.get_value("graphics", "distance", 80.0))
	if sun != null:
		sun.shadow_enabled = shadows
		sun.directional_shadow_blend_splits = true
		sun.directional_shadow_fade_start = 0.82
		sun.directional_shadow_max_distance = distance
		sun.light_angular_distance = 0.85 if ultra else 0.55
		sun.shadow_bias = 0.03
		sun.shadow_normal_bias = 0.8
		if splits >= 4:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		elif splits >= 2:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		else:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	var want_gi: bool = Settings.on("graphics", "sdfgi", false) and forward
	env.sdfgi_enabled = want_gi
	if want_gi:
		if ultra:
			env.sdfgi_cascades = 6
			env.sdfgi_min_cell_size = 0.25
			env.sdfgi_energy = 0.7
		else:
			env.sdfgi_cascades = 4
			env.sdfgi_min_cell_size = 0.5
			env.sdfgi_energy = 0.55
		env.sdfgi_use_occlusion = true
	var vp := tree.root.get_viewport()
	if vp != null:
		vp.use_taa = false
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.msaa_3d = Viewport.MSAA_2X if ultra and forward else Viewport.MSAA_DISABLED
		vp.use_occlusion_culling = not Settings.on("graphics", "full_map", true)
	var policy = load("res://scripts/render_policy.gd")
	for node in tree.get_nodes_in_group("map"):
		if node.has_method("apply_look"):
			node.call("apply_look", ultra)
		policy.refresh(node)
