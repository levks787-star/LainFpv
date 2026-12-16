extends OmniLight3D

var _base := 1.0
var _phase := 0.0

func _ready() -> void:
	_base = light_energy
	_phase = randf() * TAU

func _process(delta: float) -> void:
	var wobble := 0.9 + 0.1 * sin(float(Time.get_ticks_msec()) * 0.0016 + _phase)
	if randf() < delta * 0.35:
		wobble *= randf_range(0.45, 0.75)
	light_energy = _base * wobble
