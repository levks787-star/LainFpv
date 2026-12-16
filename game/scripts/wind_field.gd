extends Node

# One wind vector for grass and leaf sway. Visual only.

var _angle := 0.4

func _process(delta: float) -> void:
	_angle += delta * 0.045
	var t := float(Time.get_ticks_msec()) * 0.001
	var slow := 0.5 + 0.5 * sin(t * 0.23)
	var gust := 0.5 + 0.5 * sin(t * 0.71 + 1.4)
	var strength := 0.22 + slow * 0.28 + gust * gust * 0.38
	var dir := Vector2(cos(_angle), sin(_angle * 0.65)).normalized()
	RenderingServer.global_shader_parameter_set("wind_dir", dir)
	RenderingServer.global_shader_parameter_set("wind_strength", strength)
	RenderingServer.global_shader_parameter_set("wind_time", t)
