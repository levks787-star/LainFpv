extends Node

# User settings in user://settings.cfg. Factory radio defaults match config/radio.cfg.
signal changed(section: String)

const PATH := "user://settings.cfg"
const Gfx = preload("res://scripts/graphics.gd")
var _cfg := ConfigFile.new()
var reverb: AudioEffectReverb
var density_override := ""

func density_preset() -> String:
	if density_override != "":
		return density_override
	return str(get_value("graphics", "preset", "medium"))

func _ready() -> void:
	_ensure_audio()
	if FileAccess.file_exists(PATH):
		_cfg.load(PATH)
	_fill_defaults()
	_apply_locale()
	apply_graphics()
	apply_audio()
	if _has_arg("--settings-test"):
		var ok := _roundtrip()
		print("SETTINGS PASS" if ok else "SETTINGS FAIL")
		get_tree().quit(0 if ok else 1)

func get_value(section: String, key: String, fallback):
	return _cfg.get_value(section, key, fallback)

func set_value(section: String, key: String, value, persist: bool = true) -> void:
	_cfg.set_value(section, key, value)
	if persist:
		_cfg.save(PATH)
	if section == "graphics":
		apply_graphics()
	elif section == "audio":
		apply_audio()
	elif section == "game" and key == "locale":
		_apply_locale()
	changed.emit(section)

func on(section: String, key: String, fallback: bool = true) -> bool:
	return bool(get_value(section, key, fallback))

func preset_path() -> String:
	return str(get_value("game", "preset", "res://config/5inch_freestyle.json"))

func drone_list() -> Array:
	return _json_list("res://config/drones.json", "drones")

func map_list() -> Array:
	return _json_list("res://config/maps.json", "maps")

func map_scene() -> String:
	var id := str(get_value("game", "map", "test"))
	for item in map_list():
		if typeof(item) == TYPE_DICTIONARY and str(item.get("id", "")) == id:
			return str(item.get("scene", "res://scenes/main.tscn"))
	return "res://scenes/main.tscn"

func connected_device() -> int:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return -1
	var wanted := int(get_value("radio", "device", -1))
	if wanted >= 0 and pads.has(wanted):
		return wanted
	if wanted >= 0:
		return -1
	return int(pads[0])

func map_stick(axis_name: String, raw: float, is_throttle: bool) -> float:
	var section := "cal_" + axis_name
	var mn := float(get_value(section, "min", -1.0))
	var center := float(get_value(section, "center", 0.0))
	var mx := float(get_value(section, "max", 1.0))
	var value := 0.0
	if raw >= center:
		value = (raw - center) / maxf(mx - center, 0.05)
	else:
		value = (raw - center) / maxf(center - mn, 0.05)
	value = clampf(value, -1.0, 1.0)
	if bool(get_value("radio", "invert_" + axis_name, false)):
		value = -value
	if is_throttle:
		return clampf((value + 1.0) * 0.5, 0.0, 1.0)
	var dead := float(get_value("radio", "deadband", 0.04))
	var magnitude := absf(value)
	if magnitude < dead or dead >= 0.99:
		return 0.0
	return signf(value) * (magnitude - dead) / (1.0 - dead)

func rate_of(path: String, axis: String, field: String) -> float:
	var id := path.get_file().get_basename()
	var section := "rates_" + id
	var key := axis + "_" + field
	if _cfg.has_section_key(section, key):
		return float(_cfg.get_value(section, key))
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return 0.0
	var rates = parsed.get("rates", {})
	if typeof(rates) != TYPE_DICTIONARY:
		return 0.0
	var block = rates.get(axis, {})
	if typeof(block) != TYPE_DICTIONARY:
		return 0.0
	var json_key := "rc_rate"
	if field == "super":
		json_key = "super_rate"
	elif field == "expo":
		json_key = "expo"
	return float(block.get(json_key, 0.0))

func apply_rates_to(drone: DroneBody, path: String) -> void:
	var axes := ["roll", "pitch", "yaw"]
	for i in axes.size():
		var axis: String = axes[i]
		drone.set_rate_curve(i, rate_of(path, axis, "rc"), rate_of(path, axis, "super"), rate_of(path, axis, "expo"))

func set_effects(enabled: bool) -> void:
	var keys := ["jitter", "wobble", "shutter", "exposure", "noise", "analog"]
	for key in keys:
		var value := false
		if enabled and key != "analog":
			value = true
		_cfg.set_value("video", key, value)
	changed.emit("video")

func apply_graphics_preset(id: String) -> void:
	var presets := {
		"low": {"scale": 0.75, "shadows": false, "ssao": false, "glow": false, "fog": true, "splits": 1, "distance": 40.0, "sdfgi": false},
		"medium": {"scale": 1.0, "shadows": true, "ssao": true, "glow": true, "fog": true, "splits": 2, "distance": 80.0, "sdfgi": false},
		"high": {"scale": 1.0, "shadows": true, "ssao": true, "glow": true, "fog": true, "splits": 4, "distance": 140.0, "sdfgi": true},
		"ultra": {"scale": 1.0, "shadows": true, "ssao": true, "glow": true, "fog": true, "splits": 4, "distance": 180.0, "sdfgi": true},
	}
	var chosen: Dictionary = presets.get(id, presets["medium"])
	_cfg.set_value("graphics", "preset", id)
	for key in chosen.keys():
		_cfg.set_value("graphics", str(key), chosen[key])
	_cfg.save(PATH)
	apply_graphics()
	changed.emit("graphics")

func apply_graphics() -> void:
	Engine.max_fps = int(get_value("graphics", "fps_cap", 0))
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	if window != null:
		window.scaling_3d_scale = float(get_value("graphics", "scale", 1.0))
	var vsync: bool = bool(get_value("graphics", "vsync", true))
	var mode := DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(mode)
	Gfx.apply_world()

func apply_audio() -> void:
	_bus_volume("Master", float(get_value("audio", "master", 0.8)))
	_bus_volume("Motors", float(get_value("audio", "motors", 0.7)))
	_bus_volume("Ambient", float(get_value("audio", "ambient", 0.5)))

func reset_radio() -> void:
	set_value("radio", "device", -1, false)
	set_value("radio", "axis_roll", 0, false)
	set_value("radio", "axis_pitch", 1, false)
	set_value("radio", "axis_throttle", 2, false)
	set_value("radio", "axis_yaw", 3, false)
	set_value("radio", "invert_roll", false, false)
	set_value("radio", "invert_pitch", false, false)
	set_value("radio", "invert_throttle", false, false)
	set_value("radio", "invert_yaw", false, false)
	set_value("radio", "deadband", 0.04, false)
	set_value("radio", "reset_button", 0, false)
	set_value("radio", "pause_button", 1, false)
	for axis_name in ["roll", "pitch", "yaw", "throttle"]:
		set_value("cal_" + axis_name, "min", -1.0, false)
		set_value("cal_" + axis_name, "center", 0.0, false)
		set_value("cal_" + axis_name, "max", 1.0, false)
	_cfg.save(PATH)
	changed.emit("radio")

func _apply_locale() -> void:
	var locale := str(get_value("game", "locale", "en"))
	TranslationServer.set_locale(locale)

func _ensure_audio() -> void:
	_add_bus("Motors")
	_add_bus("Ambient")
	var master := AudioServer.get_bus_index("Master")
	if master < 0:
		return
	for i in AudioServer.get_bus_effect_count(master):
		var fx = AudioServer.get_bus_effect(master, i)
		if fx is AudioEffectReverb:
			reverb = fx
			return
	reverb = AudioEffectReverb.new()
	reverb.room_size = 0.35
	reverb.damping = 0.5
	reverb.spread = 0.75
	reverb.hipass = 0.12
	reverb.dry = 1.0
	reverb.wet = 0.0
	AudioServer.add_bus_effect(master, reverb)

func _add_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")

func _bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))

func _json_list(path: String, key: String) -> Array:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var items = parsed.get(key, [])
	if typeof(items) != TYPE_ARRAY:
		return []
	return items

func _fill_defaults() -> void:
	_fill("game", "preset", "res://config/5inch_freestyle.json")
	_fill("game", "map", "yard")
	_fill("game", "locale", "en")
	_fill("game", "race", "")
	_fill("game", "laps", 3)
	_fill("game", "weather", "day")
	_fill("radio", "device", -1)
	_fill("radio", "axis_roll", 0)
	_fill("radio", "axis_pitch", 1)
	_fill("radio", "axis_throttle", 2)
	_fill("radio", "axis_yaw", 3)
	_fill("radio", "invert_roll", false)
	_fill("radio", "invert_pitch", false)
	_fill("radio", "invert_throttle", false)
	_fill("radio", "invert_yaw", false)
	_fill("radio", "deadband", 0.04)
	_fill("radio", "reset_button", 0)
	_fill("radio", "pause_button", 1)
	for axis_name in ["roll", "pitch", "yaw", "throttle"]:
		_fill("cal_" + axis_name, "min", -1.0)
		_fill("cal_" + axis_name, "center", 0.0)
		_fill("cal_" + axis_name, "max", 1.0)
	_fill("camera", "fov", 115.0)
	_fill("camera", "uptilt", 35.0)
	_fill("osd", "sticks", true)
	_fill("osd", "speed", true)
	_fill("osd", "angle", true)
	_fill("osd", "name", true)
	_fill("osd", "trail", true)
	_fill("osd", "debug", false)
	_fill("video", "jitter", true)
	_fill("video", "wobble", true)
	_fill("video", "shutter", true)
	_fill("video", "exposure", true)
	_fill("video", "noise", true)
	_fill("video", "analog", false)
	_fill("audio", "master", 0.8)
	_fill("audio", "motors", 0.7)
	_fill("audio", "ambient", 0.5)
	_fill("audio", "ui", 0.55)
	_fill("graphics", "preset", "medium")
	_fill("graphics", "scale", 1.0)
	_fill("graphics", "shadows", true)
	_fill("graphics", "vsync", true)
	_fill("graphics", "fps_cap", 0)
	_fill("graphics", "ssao", true)
	_fill("graphics", "glow", true)
	_fill("graphics", "fog", true)
	_fill("graphics", "splits", 2)
	_fill("graphics", "distance", 80.0)
	_fill("graphics", "sdfgi", false)

func _fill(section: String, key: String, value) -> void:
	if not _cfg.has_section_key(section, key):
		_cfg.set_value(section, key, value)

func _roundtrip() -> bool:
	var ok := true
	set_value("radio", "deadband", 0.04, false)
	set_value("radio", "invert_roll", false, false)
	set_value("cal_roll", "min", -1.0, false)
	set_value("cal_roll", "center", 0.0, false)
	set_value("cal_roll", "max", 1.0, false)
	set_value("cal_throttle", "min", -1.0, false)
	set_value("cal_throttle", "center", 0.0, false)
	set_value("cal_throttle", "max", 1.0, false)
	set_value("radio", "invert_throttle", false, false)
	ok = _expect(is_equal_approx(map_stick("roll", 0.0, false), 0.0), "center") and ok
	ok = _expect(is_equal_approx(map_stick("roll", 1.0, false), 1.0), "full") and ok
	ok = _expect(is_equal_approx(map_stick("roll", 0.02, false), 0.0), "deadband") and ok
	ok = _expect(is_equal_approx(map_stick("throttle", -1.0, true), 0.0), "thr low") and ok
	ok = _expect(is_equal_approx(map_stick("throttle", 1.0, true), 1.0), "thr high") and ok
	ok = _expect(is_equal_approx(map_stick("throttle", 0.0, true), 0.5), "thr mid") and ok
	set_value("radio", "invert_roll", true, false)
	ok = _expect(is_equal_approx(map_stick("roll", 1.0, false), -1.0), "invert") and ok
	set_value("radio", "invert_roll", false, false)

	var path := "user://settings_roundtrip.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("game", "preset", "res://config/whoop_75.json")
	cfg.set_value("game", "map", "test")
	cfg.set_value("game", "locale", "ru")
	cfg.set_value("radio", "deadband", 0.07)
	cfg.set_value("radio", "invert_pitch", true)
	cfg.set_value("radio", "axis_roll", 3)
	cfg.set_value("cal_roll", "min", -0.9)
	cfg.set_value("cal_roll", "center", 0.02)
	cfg.set_value("cal_roll", "max", 0.95)
	cfg.set_value("camera", "fov", 120.0)
	cfg.set_value("camera", "uptilt", 28.0)
	cfg.set_value("osd", "speed", false)
	cfg.set_value("video", "analog", true)
	cfg.set_value("audio", "master", 0.4)
	cfg.set_value("graphics", "scale", 0.75)
	cfg.set_value("graphics", "shadows", false)
	cfg.set_value("graphics", "vsync", false)
	cfg.set_value("graphics", "fps_cap", 60)
	cfg.set_value("rates_whoop_75", "roll_rc", 1.2)
	cfg.set_value("rates_whoop_75", "roll_super", 0.8)
	cfg.set_value("rates_whoop_75", "roll_expo", 0.15)
	if cfg.save(path) != OK:
		print("SETTINGS FAIL save")
		return false
	var back := ConfigFile.new()
	if back.load(path) != OK:
		print("SETTINGS FAIL load")
		return false
	ok = _expect(str(back.get_value("game", "preset", "")) == "res://config/whoop_75.json", "preset") and ok
	ok = _expect(str(back.get_value("game", "locale", "")) == "ru", "locale") and ok
	ok = _expect(is_equal_approx(float(back.get_value("radio", "deadband", 0.0)), 0.07), "deadband file") and ok
	ok = _expect(bool(back.get_value("radio", "invert_pitch", false)), "invert file") and ok
	ok = _expect(int(back.get_value("radio", "axis_roll", 0)) == 3, "axis file") and ok
	ok = _expect(is_equal_approx(float(back.get_value("cal_roll", "center", 0.0)), 0.02), "cal file") and ok
	ok = _expect(bool(back.get_value("osd", "speed", true)) == false, "osd file") and ok
	ok = _expect(bool(back.get_value("video", "analog", false)), "analog file") and ok
	ok = _expect(is_equal_approx(float(back.get_value("audio", "master", 0.0)), 0.4), "audio file") and ok
	ok = _expect(is_equal_approx(float(back.get_value("graphics", "scale", 0.0)), 0.75), "scale file") and ok
	ok = _expect(bool(back.get_value("graphics", "shadows", true)) == false, "shadow file") and ok
	ok = _expect(int(back.get_value("graphics", "fps_cap", 0)) == 60, "fps file") and ok
	ok = _expect(is_equal_approx(float(back.get_value("rates_whoop_75", "roll_super", 0.0)), 0.8), "rate file") and ok
	var scratch := ConfigFile.new()
	var previous := _cfg
	_cfg = scratch
	_fill_defaults()
	ok = _expect(on("video", "analog", true) == false, "analog default") and ok
	ok = _expect(on("osd", "debug", true) == false, "debug default") and ok
	_cfg = previous
	var keep := _cfg
	_cfg = back
	var loaded := str(get_value("game", "preset", "")) == "res://config/whoop_75.json"
	_cfg = keep
	ok = _expect(loaded, "swap") and ok
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return ok

func _expect(cond: bool, label: String) -> bool:
	if not cond:
		print("SETTINGS FAIL ", label)
		return false
	return true

func _has_arg(flag: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == flag:
			return true
	for arg in OS.get_cmdline_args():
		if arg == flag:
			return true
	return false
