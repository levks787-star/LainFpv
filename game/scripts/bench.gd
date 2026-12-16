extends Node

var _phase := 0
var _warm := 0
var _frames := 0
var _acc := 0.0

func _ready() -> void:
	Settings.set_effects(false)

func _process(delta: float) -> void:
	_warm += 1
	if _warm < 40:
		return
	_frames += 1
	_acc += delta
	if _frames < 120:
		return
	var ms := _acc / float(_frames) * 1000.0
	var fps := float(_frames) / _acc
	if _phase == 0:
		print("BENCH effects_off_ms=%.2f fps=%.1f" % [ms, fps])
		Settings.set_effects(true)
		_phase = 1
		_warm = 0
		_frames = 0
		_acc = 0.0
	else:
		print("BENCH effects_on_ms=%.2f fps=%.1f" % [ms, fps])
		print("BENCH PASS")
		get_tree().quit(0)
