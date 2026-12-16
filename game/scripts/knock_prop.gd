extends RigidBody3D

const SynthLib = preload("res://scripts/synth.gd")

var _cool := 0.5
var _click: AudioStreamPlayer3D

func _ready() -> void:
	_click = AudioStreamPlayer3D.new()
	_click.stream = SynthLib.click()
	_click.bus = "Ambient"
	_click.max_distance = 14.0
	_click.unit_size = 1.5
	add_child(_click)
	body_entered.connect(_on_body)

func _on_body(_other: Node) -> void:
	if _cool > 0.0 or linear_velocity.length() < 0.4:
		return
	_click.play()
	_cool = 0.18

func _physics_process(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	var drone := get_tree().get_first_node_in_group("drone") as DroneBody
	if drone == null:
		return
	var dist := global_position.distance_to(drone.global_position)
	if dist > 2.2:
		return
	var motors := drone.get_motor_outputs()
	if motors.is_empty():
		return
	var rpm := 0.0
	for value in motors:
		rpm += float(value)
	rpm /= float(motors.size())
	if rpm < 0.18:
		return
	var away := global_position - drone.global_position
	away.y = 0.0
	if away.length() < 0.05:
		away = Vector3.RIGHT
	else:
		away = away.normalized()
	var wash := (-drone.global_transform.basis.y * 0.8 + away * 0.35).normalized()
	var scale := 0.55
	var sim := get_tree().get_first_node_in_group("sim")
	var key := ""
	if sim != null:
		key = str(sim.get("preset_key"))
	if key == "preset_whoop":
		scale = 0.22
	elif key == "preset_3inch":
		scale = 0.38
	var strength := rpm * rpm * (1.0 - dist / 2.2) * scale
	apply_central_force(wash * strength)
