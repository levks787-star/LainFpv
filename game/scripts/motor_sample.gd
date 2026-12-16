extends Node

const SynthLib = preload("res://scripts/synth.gd")
const RATE := 22050

func start() -> void:
	var dir := "/tmp/lainfpv-sound"
	DirAccess.make_dir_recursive_absolute(dir)
	var motors := _pcm(SynthLib.motor_loop("inch5"))
	var whistle := _pcm(SynthLib.whistle())
	var wind := _pcm(SynthLib.wind())
	var hiss := _pcm(SynthLib.wind_hiss())
	var thud := _pcm(SynthLib.thud())
	var total := RATE * 10
	var mix := PackedFloat32Array()
	mix.resize(total)
	var heads := [0.0, 0.0, 0.0, 0.0]
	var whistle_heads := [0.0]
	var wind_heads := [0.0]
	var hiss_heads := [0.0]
	var thud_head := -1.0
	var step := 1.0 / 60.0
	var t := 0.0
	var i := 0
	while i < total:
		var story := _story(t)
		var rpms: Array = story[0]
		var speed: float = story[1]
		var vy: float = story[2]
		var rate: float = story[3]
		if t >= 7.1 and t < 7.1 + step:
			thud_head = 0.0
		var frame := int(step * float(RATE))
		for _n in frame:
			if i >= total:
				break
			var sample := 0.0
			for m in 4:
				var rpm: float = rpms[m]
				var pitch: float = clampf(0.78 * lerpf(0.36, 1.22, rpm), 0.2, 3.2)
				var level: float = pow(rpm, 1.35) * 0.28
				sample += _read(motors, heads, m, pitch) * level
			var dive: float = clampf((-vy - 2.0) / 14.0, 0.0, 1.0)
			var flip: float = clampf((rate - 280.0) / 650.0, 0.0, 1.0)
			var wash: float = maxf(dive, flip * 0.9)
			var wp: float = clampf(lerpf(0.72, 1.65, clampf(speed / 32.0, 0.0, 1.0)), 0.4, 2.6)
			sample += _read(whistle, whistle_heads, 0, wp) * wash * wash * 0.42
			var wind_lin: float = (0.14 + 0.86 * clampf(speed / 32.0, 0.0, 1.0)) * 0.42
			sample += _read(wind, wind_heads, 0, 1.0) * wind_lin
			var hiss_lin: float = pow(clampf(speed / 36.0, 0.0, 1.0), 1.35) * 0.38
			var hiss_pitch: float = lerpf(0.75, 1.45, clampf(speed / 30.0, 0.0, 1.0))
			sample += _read(hiss, hiss_heads, 0, hiss_pitch) * hiss_lin
			if thud_head >= 0.0 and int(thud_head) < thud.size():
				sample += thud[int(thud_head)] * 0.85
				thud_head += 1.0
			mix[i] = clampf(sample * 0.38, -1.0, 1.0)
			i += 1
		t += step
	_write(dir.path_join("flip-dive.wav"), mix)
	print("SOUND SAMPLE %s" % dir.path_join("flip-dive.wav"))
	get_tree().quit(0)

func _story(t: float) -> Array:
	if t < 1.2:
		var u := t / 1.2
		var rpm := lerpf(0.05, 0.42, u)
		return [[rpm, rpm, rpm, rpm], lerpf(0.0, 2.0, u), 0.2, 0.0]
	if t < 3.6:
		var u := (t - 1.2) / 2.4
		var rpm := lerpf(0.55, 0.98, u)
		return [[rpm, rpm, rpm, rpm], lerpf(2.0, 28.0, u), lerpf(-1.0, -16.0, u), 50.0]
	if t < 6.0:
		var u := (t - 3.6) / 2.4
		var wobble := sin(u * TAU * 2.5)
		var hi := lerpf(0.55, 0.98, 0.5 + 0.5 * wobble)
		var lo := lerpf(0.95, 0.16, 0.5 + 0.5 * wobble)
		return [[hi, lo, hi, lo], lerpf(26.0, 18.0, u), lerpf(-6.0, 3.0, u), lerpf(420.0, 980.0, u)]
	if t < 7.1:
		var u := (t - 6.0) / 1.1
		return [[0.62, 0.62, 0.62, 0.62], lerpf(16.0, 11.0, u), 1.5, 90.0]
	if t < 8.0:
		return [[0.18, 0.18, 0.18, 0.18], 1.2, -0.4, 0.0]
	var rpm := 0.12
	return [[rpm, rpm, rpm, rpm], 0.3, 0.0, 0.0]

func _pcm(stream: AudioStreamWAV) -> PackedFloat32Array:
	var data := stream.data
	var out := PackedFloat32Array()
	var n := int(data.size() / 2)
	out.resize(n)
	for i in n:
		var lo := int(data[i * 2])
		var hi := int(data[i * 2 + 1])
		var v := lo | (hi << 8)
		if v >= 32768:
			v -= 65536
		out[i] = float(v) / 32767.0
	return out

func _read(buffer: PackedFloat32Array, heads: Array, index: int, pitch: float) -> float:
	if buffer.is_empty():
		return 0.0
	var head: float = heads[index]
	var i0 := int(head) % buffer.size()
	var sample: float = buffer[i0]
	head += pitch
	if head >= float(buffer.size()):
		head = fmod(head, float(buffer.size()))
	heads[index] = head
	return sample

func _write(path: String, mix: PackedFloat32Array) -> void:
	var bytes := PackedByteArray()
	bytes.resize(mix.size() * 2)
	for i in mix.size():
		var v := int(clampf(mix[i], -1.0, 1.0) * 32767.0)
		bytes[i * 2] = v & 255
		bytes[i * 2 + 1] = (v >> 8) & 255
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("SOUND SAMPLE FAIL")
		get_tree().quit(1)
		return
	file.store_32(0x46464952)
	file.store_32(36 + bytes.size())
	file.store_32(0x45564157)
	file.store_32(0x20746d66)
	file.store_32(16)
	file.store_16(1)
	file.store_16(1)
	file.store_32(RATE)
	file.store_32(RATE * 2)
	file.store_16(2)
	file.store_16(16)
	file.store_32(0x61746164)
	file.store_32(bytes.size())
	file.store_buffer(bytes)
	file.close()
