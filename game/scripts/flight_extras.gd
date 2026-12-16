extends Node

const Gfx = preload("res://scripts/graphics.gd")

func setup(sim: Node) -> void:
	var drone := sim.get_node("../Drone") as DroneBody
	if drone != null:
		drone.add_to_group("drone")
	sim.add_to_group("sim")
	var camera := sim.get_node("../Drone/FpvMount/FpvCamera") as Camera3D
	if camera != null:
		camera.add_to_group("fpv_camera")
		camera.set_script(load("res://scripts/fpv_feel.gd"))
	var post_layer := CanvasLayer.new()
	post_layer.layer = 2
	var post_script: Script = load("res://scripts/fpv_post.gd")
	var post: ColorRect = post_script.new()
	post_layer.add_child(post)
	add_child(post_layer)
	var race_script: Script = load("res://scripts/race_run.gd")
	var race: Node3D = race_script.new()
	add_child(race)
	var chase_script: Script = load("res://scripts/chase_run.gd")
	var chase: Node3D = chase_script.new()
	add_child(chase)
	var trail_script: Script = load("res://scripts/flight_trail.gd")
	var trail: Node3D = trail_script.new()
	add_child(trail)
	var air_script: Script = load("res://scripts/atmosphere.gd")
	var air: Node = air_script.new()
	add_child(air)
	var pause_script: Script = load("res://scripts/pause_menu.gd")
	var pause: Node = pause_script.new()
	pause.name = "PauseMenu"
	add_child(pause)
	pause.call("setup", sim)
	var weather_script: Script = load("res://scripts/weather.gd")
	var weather: Node = weather_script.new()
	weather.name = "Weather"
	add_child(weather)
	_shadows()
	if not Settings.changed.is_connected(_on_settings):
		Settings.changed.connect(_on_settings)

func _on_settings(section: String) -> void:
	if section == "graphics":
		_shadows()

func _shadows() -> void:
	Gfx.apply_world()
	var weather := get_node_or_null("Weather")
	if weather != null and weather.has_method("apply"):
		weather.call("apply")
