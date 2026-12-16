extends Camera3D

var _phase := 0.0
var _lag_pitch := 0.0
var _lag_roll := 0.0

func _process(delta: float) -> void:
	_phase += delta
	var drone := _drone()
	var rpm := _rpm(drone)
	var rate := Vector3.ZERO
	if drone != null:
		rate = drone.get_pilot_rate_deg()
	var size := _size_scale()
	if Settings.on("video", "jitter", true):
		var amp := 0.00055 * size * rpm
		position = Vector3(sin(_phase * 190.0) * amp, cos(_phase * 230.0) * amp * 0.65, sin(_phase * 160.0) * amp * 0.35)
	else:
		position = Vector3.ZERO
	if Settings.on("video", "wobble", true):
		var target_pitch := clampf(-rate.y * 0.0045, -3.0, 3.0)
		var target_roll := clampf(rate.x * 0.0035, -3.0, 3.0)
		var follow := 1.0 - exp(-delta / 0.045)
		_lag_pitch = lerpf(_lag_pitch, target_pitch, follow)
		_lag_roll = lerpf(_lag_roll, target_roll, follow)
		rotation_degrees = Vector3(_lag_pitch, 0.0, -_lag_roll)
	else:
		_lag_pitch = 0.0
		_lag_roll = 0.0
		rotation_degrees = Vector3.ZERO
	_apply_exposure()

func _apply_exposure() -> void:
	if Settings.on("video", "exposure", true):
		if attributes == null or not (attributes is CameraAttributesPractical):
			var attrs := CameraAttributesPractical.new()
			attrs.exposure_sensitivity = 100.0
			attrs.auto_exposure_scale = 0.85
			attrs.auto_exposure_speed = 1.6
			attrs.auto_exposure_enabled = true
			attributes = attrs
		else:
			attributes.auto_exposure_enabled = true
	else:
		attributes = null

func _drone() -> DroneBody:
	var node := get_tree().get_first_node_in_group("drone")
	return node as DroneBody

func _rpm(drone: DroneBody) -> float:
	if drone == null:
		return 0.0
	var motors := drone.get_motor_outputs()
	if motors.is_empty():
		return 0.0
	var sum := 0.0
	for value in motors:
		sum += float(value)
	return sum / float(motors.size())

func _size_scale() -> float:
	var sim := get_tree().get_first_node_in_group("sim")
	var key := ""
	if sim != null:
		key = str(sim.get("preset_key"))
	if key == "preset_whoop":
		return 1.65
	if key == "preset_3inch":
		return 1.05
	return 0.72
