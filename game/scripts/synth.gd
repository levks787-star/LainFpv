extends RefCounted

# Short original waveforms. No sampled libraries.

const RATE := 22050

static func motor(kind: String) -> AudioStreamWAV:
	if kind == "whoop":
		return _tone(210.0, [0.22, 0.42, 0.32, 0.18, 0.1], true)
	if kind == "inch3":
		return _tone(140.0, [0.48, 0.32, 0.16, 0.08], true)
	return _tone(92.0, [0.72, 0.22, 0.08, 0.04], true)

static func wind() -> AudioStreamWAV:
	return _noise(1.4, 380.0, 70.0, 11, true)

static func hum() -> AudioStreamWAV:
	return _tone(100.0, [0.7, 0.28, 0.06], true)

static func rustle() -> AudioStreamWAV:
	return _noise(0.8, 2200.0, 500.0, 29, true)

static func creak() -> AudioStreamWAV:
	var count := int(0.6 * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(320.0, 80.0, t)
		phase += TAU * freq / float(RATE)
		var env := sin(t * PI) * (1.0 - t)
		samples[i] = (sin(phase) + 0.28 * sin(phase * 2.4)) * env * 0.65
	return _pack(samples, false)

static func motor_loop(kind: String) -> AudioStreamWAV:
	if kind == "whoop":
		return _tone(260.0, [0.12, 0.48, 0.42, 0.28, 0.16], true)
	if kind == "inch3":
		return _tone(168.0, [0.42, 0.36, 0.22, 0.12], true)
	return _tone(92.0, [0.8, 0.26, 0.1, 0.04], true)

static func whistle() -> AudioStreamWAV:
	return _tone(1680.0, [0.72, 0.2, 0.08], true)

static func wind_hiss() -> AudioStreamWAV:
	return _noise(1.1, 4800.0, 1100.0, 41, true)

static func thud() -> AudioStreamWAV:
	var count := int(0.42 * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 53
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := exp(-t * 7.5)
		phase += TAU * lerpf(90.0, 38.0, t) / float(RATE)
		var noise := rng.randf_range(-1.0, 1.0) * exp(-t * 14.0)
		samples[i] = (sin(phase) * 0.85 + noise * 0.55) * env
	return _pack(samples, false)

static func engine() -> AudioStreamWAV:
	return _tone(58.0, [0.62, 0.28, 0.16, 0.08, 0.05], true)

static func boing() -> AudioStreamWAV:
	var count := int(0.42 * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(220.0, 90.0, t) + sin(t * TAU * 3.0) * 40.0
		phase += TAU * freq / float(RATE)
		var env := sin(t * PI) * exp(-t * 2.4)
		samples[i] = sin(phase) * env * 0.8
	return _pack(samples, false)

static func beep() -> AudioStreamWAV:
	var count := int(0.055 * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / float(RATE)
		samples[i] = sin(TAU * 988.0 * t) * exp(-t * 46.0) * 0.55
	return _pack(samples, false)

static func static_burst() -> AudioStreamWAV:
	var count := int(0.16 * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	for i in count:
		var t := float(i) / float(count)
		var env := sin(t * PI)
		var noise := rng.randf_range(-1.0, 1.0)
		var tone := sin(TAU * 140.0 * float(i) / float(RATE))
		samples[i] = (noise * 0.62 + tone * 0.22) * env * 0.7
	return _pack(samples, false)

static func click() -> AudioStreamWAV:
	var count := int(0.045 * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in count:
		var t := float(i) / float(RATE)
		samples[i] = rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.8
	return _pack(samples, false)

static func _tone(freq: float, amps: Array, loop: bool) -> AudioStreamWAV:
	var cycles := 8
	var count := maxi(int(round(float(RATE) * float(cycles) / freq)), 8)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var peak := 0.001
	for amp in amps:
		peak += float(amp)
	for i in count:
		var t := float(i) / float(RATE)
		var sample := 0.0
		for h in amps.size():
			sample += float(amps[h]) * sin(TAU * freq * float(h + 1) * t)
		samples[i] = sample / peak
	return _pack(samples, loop)

static func _noise(seconds: float, hi: float, lo: float, seed: int, loop: bool) -> AudioStreamWAV:
	var count := maxi(int(seconds * float(RATE)), 8)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var low := 0.0
	var high := 0.0
	var lo_c := 1.0 - exp(-TAU * lo / float(RATE))
	var hi_c := 1.0 - exp(-TAU * hi / float(RATE))
	for i in count:
		var white := rng.randf_range(-1.0, 1.0)
		high += (white - high) * hi_c
		low += (white - low) * lo_c
		var env := 0.65 + 0.35 * sin(float(i) * TAU / float(count))
		samples[i] = clampf((high - low) * 3.2 * env, -1.0, 1.0)
	return _pack(samples, loop)

static func _pack(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes[i * 2] = v & 255
		bytes[i * 2 + 1] = (v >> 8) & 255
	stream.data = bytes
	return stream
