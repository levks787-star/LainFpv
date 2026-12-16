extends Node

const SynthLib = preload("res://scripts/synth.gd")

var _motor: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _creak: AudioStreamPlayer3D
var _kind := ""
var _creak_wait := 4.0
var _echo := 0.0

func _ready() -> void:
	_motor = AudioStreamPlayer.new()
	_motor.bus = "Motors"
	_motor.stream = SynthLib.motor("inch5")
	_kind = "inch5"
	add_child(_motor)
	_motor.play()
	_wind = AudioStreamPlayer.new()
	_wind.bus = "Ambient"
	_wind.stream = SynthLib.wind()
	_wind.volume_db = -16.0
	add_child(_wind)
	_wind.play()
	_creak = AudioStreamPlayer3D.new()
	_creak.bus = "Ambient"
	_creak.stream = SynthLib.creak()
	_creak.max_distance = 22.0
	_creak.unit_size = 4.0
	add_child(_creak)
	var map := get_tree().get_first_node_in_group("map")
	if map == null:
		return
	for point in map.get("hum_points"):
		_loop_at(point, SynthLib.hum(), -18.0, 8.0)
	for point in map.get("tree_points"):
		_loop_at(point, SynthLib.rustle(), -16.0, 7.0)

func _process(delta: float) -> void:
	var drone := get_tree().get_first_node_in_group("drone") as DroneBody
	if drone == null:
		return
	_motors(drone, delta)
	_wind_for(drone)
	_echo_for(drone, delta)
	_maybe_creak(drone, delta)

func _motors(drone: DroneBody, delta: float) -> void:
	var sim := get_tree().get_first_node_in_group("sim")
	var key := ""
	if sim != null:
		key = str(sim.get("preset_key"))
	var kind := "inch5"
	var pitch_base := 0.78
	if key == "preset_whoop":
		kind = "whoop"
		pitch_base = 1.42
	elif key == "preset_3inch":
		kind = "inch3"
		pitch_base = 1.05
	if kind != _kind:
		_kind = kind
		_motor.stream = SynthLib.motor(kind)
		_motor.play()
	var motors := drone.get_motor_outputs()
	var rpm := 0.0
	var spread := 0.0
	if not motors.is_empty():
		for value in motors:
			rpm += float(value)
		rpm /= float(motors.size())
		for value in motors:
			spread += absf(float(value) - rpm)
		spread /= float(motors.size())
	var vy := drone.get_linear_velocity().y
	var upright := drone.global_transform.basis.y.y > 0.75
	var wash := 0.0
	if upright:
		wash = clampf((-vy - 1.2) / 8.0, 0.0, 1.0)
	var trem := 1.0 + wash * 0.32 * sin(float(Time.get_ticks_msec()) * 0.09)
	var level := clampf(rpm * rpm * trem, 0.0, 1.0)
	_motor.volume_db = linear_to_db(maxf(level, 0.0001))
	_motor.pitch_scale = clampf(pitch_base * lerpf(0.42, 1.05, rpm) * (1.0 + spread * 0.15 + wash * 0.04 * sin(delta + _echo)), 0.2, 3.0)

func _wind_for(drone: DroneBody) -> void:
	var amount := 0.18 + 0.82 * clampf(drone.get_speed() / 28.0, 0.0, 1.0)
	_wind.volume_db = linear_to_db(maxf(amount, 0.0001)) - 8.0

func _echo_for(drone: DroneBody, delta: float) -> void:
	if Settings.reverb == null:
		return
	var map := get_tree().get_first_node_in_group("map")
	var nearest := 8.0
	if map != null:
		for wall in map.get("walls"):
			if typeof(wall) != TYPE_DICTIONARY:
				continue
			var center: Vector3 = wall.get("center", Vector3.ZERO)
			var half: Vector3 = wall.get("half", Vector3.ONE)
			var dist := _aabb_distance(drone.global_position, center, half)
			nearest = minf(nearest, dist)
	var target := 0.0
	if nearest < 2.4:
		target = (1.0 - nearest / 2.4) * 0.26
	_echo = lerpf(_echo, target, 1.0 - exp(-delta / 0.2))
	Settings.reverb.wet = _echo

func _maybe_creak(drone: DroneBody, delta: float) -> void:
	_creak_wait -= delta
	if _creak_wait > 0.0:
		return
	_creak_wait = randf_range(5.0, 12.0)
	var map := get_tree().get_first_node_in_group("map")
	if map == null:
		return
	var points = map.get("creak_points")
	if typeof(points) != TYPE_ARRAY or points.is_empty():
		return
	var point: Vector3 = points[randi() % points.size()]
	if drone.global_position.distance_to(point) > 24.0:
		return
	_creak.global_position = point
	_creak.play()

func _loop_at(point: Vector3, stream: AudioStream, db: float, distance: float) -> void:
	var player := AudioStreamPlayer3D.new()
	player.bus = "Ambient"
	player.stream = stream
	player.volume_db = db
	player.max_distance = distance
	player.unit_size = 2.0
	add_child(player)
	player.global_position = point
	player.play()

func _aabb_distance(point: Vector3, center: Vector3, half: Vector3) -> float:
	var d := point - center
	var qx := maxf(absf(d.x) - half.x, 0.0)
	var qy := maxf(absf(d.y) - half.y, 0.0)
	var qz := maxf(absf(d.z) - half.z, 0.0)
	return Vector3(qx, qy, qz).length()
