extends Node

const SynthLib = preload("res://scripts/synth.gd")

var _voices: Array[AudioStreamPlayer] = []
var _wind: AudioStreamPlayer
var _hiss: AudioStreamPlayer
var _whistle: AudioStreamPlayer
var _thud: AudioStreamPlayer
var _creak: AudioStreamPlayer3D
var _kind := ""
var _creak_wait := 4.0
var _echo := 0.0
var _prev_speed := 0.0
var _thud_cool := 0.4

func _ready() -> void:
	for _i in 4:
		var player := AudioStreamPlayer.new()
		player.bus = "Motors"
		player.stream = SynthLib.motor_loop("inch5")
		add_child(player)
		player.play()
		_voices.append(player)
	_kind = "inch5"
	_whistle = AudioStreamPlayer.new()
	_whistle.bus = "Motors"
	_whistle.stream = SynthLib.whistle()
	_whistle.volume_db = -80.0
	add_child(_whistle)
	_whistle.play()
	_thud = AudioStreamPlayer.new()
	_thud.bus = "Motors"
	_thud.stream = SynthLib.thud()
	add_child(_thud)
	_wind = AudioStreamPlayer.new()
	_wind.bus = "Ambient"
	_wind.stream = SynthLib.wind()
	_wind.volume_db = -16.0
	add_child(_wind)
	_wind.play()
	_hiss = AudioStreamPlayer.new()
	_hiss.bus = "Ambient"
	_hiss.stream = SynthLib.wind_hiss()
	_hiss.volume_db = -80.0
	add_child(_hiss)
	_hiss.play()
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
		pitch_base = 1.55
	elif key == "preset_3inch":
		kind = "inch3"
		pitch_base = 1.12
	if kind != _kind:
		_kind = kind
		var loop := SynthLib.motor_loop(kind)
		for player in _voices:
			player.stream = loop
			player.play()
	var outputs := drone.get_motor_outputs()
	var rate := drone.get_pilot_rate_deg().length()
	var speed := drone.get_speed()
	var vy := drone.get_linear_velocity().y
	_thud_cool = maxf(_thud_cool - delta, 0.0)
	var drop := _prev_speed - speed
	if _thud_cool <= 0.0 and _prev_speed > 6.0 and drop > 7.0:
		_thud.pitch_scale = randf_range(0.86, 1.12)
		_thud.volume_db = linear_to_db(clampf(drop / 16.0, 0.35, 1.0))
		_thud.play()
		_thud_cool = 0.5
	_prev_speed = speed
	var avg := 0.0
	for i in _voices.size():
		var rpm := 0.0
		if i < outputs.size():
			rpm = clampf(float(outputs[i]), 0.0, 1.0)
		avg += rpm
		var trem := 1.0 + 0.04 * sin(float(Time.get_ticks_msec()) * 0.017 + float(i))
		var level := pow(rpm, 1.35) * trem * 0.28
		_voices[i].pitch_scale = clampf(pitch_base * lerpf(0.36, 1.22, rpm), 0.2, 3.2)
		_voices[i].volume_db = linear_to_db(maxf(level, 0.0001))
	if _voices.size() > 0:
		avg /= float(_voices.size())
	var dive := clampf((-vy - 2.0) / 14.0, 0.0, 1.0)
	var flip := clampf((rate - 280.0) / 650.0, 0.0, 1.0)
	var wash := maxf(dive, flip * 0.9)
	_whistle.pitch_scale = clampf(lerpf(0.72, 1.65, clampf(speed / 32.0, 0.0, 1.0)) * lerpf(0.85, 1.25, avg), 0.4, 2.6)
	_whistle.volume_db = linear_to_db(maxf(wash * wash * 0.42, 0.0001))

func _wind_for(drone: DroneBody) -> void:
	var speed := drone.get_speed()
	var amount := 0.14 + 0.86 * clampf(speed / 32.0, 0.0, 1.0)
	_wind.volume_db = linear_to_db(maxf(amount * 0.42, 0.0001))
	var hiss := pow(clampf(speed / 36.0, 0.0, 1.0), 1.35)
	_hiss.pitch_scale = lerpf(0.75, 1.45, clampf(speed / 30.0, 0.0, 1.0))
	_hiss.volume_db = linear_to_db(maxf(hiss * 0.38, 0.0001))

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
