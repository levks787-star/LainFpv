extends ColorRect

var preview_roll_dps := 0.0

func _ready() -> void:
	add_to_group("fpv_post")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader: Shader = load("res://shaders/fpv_post.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = shader
	material = mat

func _process(_delta: float) -> void:
	var view := get_viewport_rect().size
	position = Vector2.ZERO
	size = view
	var fpv := get_tree().get_first_node_in_group("fpv_camera") as Camera3D
	var noise := Settings.on("video", "noise", true)
	var analog := Settings.on("video", "analog", false)
	var shutter := Settings.on("video", "shutter", true)
	var show := fpv != null and fpv.current and (noise or analog or shutter)
	visible = show
	if not show:
		return
	var mat := material as ShaderMaterial
	if mat == null:
		return
	var skew := 0.0
	if shutter:
		var roll := preview_roll_dps
		var drone := get_tree().get_first_node_in_group("drone") as DroneBody
		if drone != null and absf(preview_roll_dps) < 0.01:
			roll = drone.get_pilot_rate_deg().x
		skew = clampf(roll / 900.0, -1.0, 1.0) * 0.018
	mat.set_shader_parameter("skew", skew)
	mat.set_shader_parameter("noise_amt", 0.04 if noise else 0.0)
	mat.set_shader_parameter("analog", 1.0 if analog else 0.0)
	mat.set_shader_parameter("time_s", float(Time.get_ticks_msec()) / 1000.0)
