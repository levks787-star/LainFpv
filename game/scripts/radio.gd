extends RefCounted

# Raw radio axes, keyed by joypad GUID so a reconnect can change the device index.

const PATH := "user://radio_devices.cfg"
const CHANNELS: Array[String] = ["roll", "pitch", "throttle", "yaw"]

static var active_index := -1
static var active_guid := ""
static var active_name := ""
static var offer_wizard := false
static var _applied := ""

static func is_radio_name(device_name: String) -> bool:
	var text := device_name.to_lower()
	for token in ["radiomaster", "edgetx", "opentx", "pocket", "tx16", "boxer", "zorro", "tango", "jumper", "betaflight radio"]:
		if text.find(token) >= 0:
			return true
	return false

static func default_axes(order: String) -> Dictionary:
	if order == "taer":
		return {"roll": 1, "pitch": 2, "throttle": 0, "yaw": 3}
	return {"roll": 0, "pitch": 1, "throttle": 2, "yaw": 3}

static func pick_index(devices: Array) -> int:
	var radios: Array = []
	var rest: Array = []
	for item in devices:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		if is_radio_name(str(item.get("name", ""))):
			radios.append(item)
		else:
			rest.append(item)
	var pool: Array = radios if not radios.is_empty() else rest
	if pool.is_empty():
		return -1
	return int(pool[0].get("index", -1))

static func profile_or_default(guid: String, device_name: String, profiles: Dictionary) -> Dictionary:
	if profiles.has(guid) and typeof(profiles[guid]) == TYPE_DICTIONARY:
		return (profiles[guid] as Dictionary).duplicate(true)
	var order := "aetr" if is_radio_name(device_name) else "aetr"
	var axes := default_axes(order)
	axes["order"] = order
	axes["name"] = device_name
	axes["deadband"] = 0.04
	axes["arm_button"] = 0
	axes["mode_button"] = 1
	for channel in CHANNELS:
		axes["invert_" + channel] = false
		axes["min_" + channel] = -1.0
		axes["center_" + channel] = 0.0
		axes["max_" + channel] = 1.0
	return axes

static func normalize(raw: float, mn: float, center: float, mx: float, invert: bool, dead: float, throttle: bool) -> float:
	var value := 0.0
	if raw >= center:
		value = (raw - center) / maxf(mx - center, 0.05)
	else:
		value = (raw - center) / maxf(center - mn, 0.05)
	value = clampf(value, -1.0, 1.0)
	if invert:
		value = -value
	if throttle:
		return clampf((value + 1.0) * 0.5, 0.0, 1.0)
	var magnitude := absf(value)
	if magnitude < dead or dead >= 0.99:
		return 0.0
	return signf(value) * (magnitude - dead) / (1.0 - dead)

static func looks_wrong(rest: Dictionary) -> bool:
	for channel in ["roll", "pitch", "yaw"]:
		if absf(float(rest.get(channel, 0.0))) > 0.45:
			return true
	var used := {}
	for channel in CHANNELS:
		var axis := int(rest.get("axis_" + channel, rest.get(channel, -1)))
		if axis < 0:
			return true
		if used.has(axis):
			return true
		used[axis] = true
	return false

static func self_test() -> bool:
	var pad := {"index": 0, "guid": "gamepad", "name": "Xbox Controller"}
	var radio := {"index": 1, "guid": "rm-pocket", "name": "Radiomaster Pocket EdgeTX"}
	if pick_index([pad, radio]) != 1:
		return _fail("prefer radio")
	if pick_index([radio, pad]) != 1:
		return _fail("index follow")
	var swapped := [
		{"index": 2, "guid": "rm-pocket", "name": "Radiomaster Pocket EdgeTX"},
		{"index": 0, "guid": "gamepad", "name": "Xbox Controller"},
	]
	if pick_index(swapped) != 2:
		return _fail("index change")
	var saved := {
		"rm-pocket": {"roll": 3, "pitch": 1, "throttle": 2, "yaw": 0, "invert_roll": true, "deadband": 0.05},
	}
	var prof := profile_or_default("rm-pocket", "Radiomaster Pocket", saved)
	if int(prof.get("roll", -1)) != 3:
		return _fail("guid map")
	var fresh := profile_or_default("new-pocket", "EdgeTX Joystick", {})
	if int(fresh.get("roll", -1)) != 0 or int(fresh.get("throttle", -1)) != 2 or int(fresh.get("yaw", -1)) != 3:
		return _fail("aetr default")
	var taer := default_axes("taer")
	if int(taer["throttle"]) != 0 or int(taer["roll"]) != 1 or int(taer["yaw"]) != 3:
		return _fail("taer")
	if not is_equal_approx(normalize(0.9, -0.8, 0.1, 0.9, false, 0.0, false), 1.0):
		return _fail("cal high")
	if not is_equal_approx(normalize(-0.8, -0.8, 0.1, 0.9, false, 0.0, false), -1.0):
		return _fail("cal low")
	if absf(normalize(0.1, -0.8, 0.1, 0.9, false, 0.08, false)) > 0.001:
		return _fail("dead center")
	if not is_equal_approx(normalize(0.9, -0.8, 0.1, 0.9, true, 0.0, false), -1.0):
		return _fail("invert")
	if not is_equal_approx(normalize(-1.0, -1.0, 0.0, 1.0, false, 0.0, true), 0.0):
		return _fail("thr low")
	if not is_equal_approx(normalize(1.0, -1.0, 0.0, 1.0, false, 0.0, true), 1.0):
		return _fail("thr high")
	if not looks_wrong({"roll": 0.8, "pitch": 0.0, "yaw": 0.0, "axis_roll": 0, "axis_pitch": 1, "axis_throttle": 2, "axis_yaw": 3}):
		return _fail("wrong rest")
	if looks_wrong({"roll": 0.0, "pitch": 0.0, "yaw": 0.0, "axis_roll": 0, "axis_pitch": 1, "axis_throttle": 2, "axis_yaw": 3}):
		return _fail("good rest")
	return true

static func _fail(why: String) -> bool:
	print("INPUT FAIL ", why)
	return false

static func guid_of(index: int) -> String:
	if index < 0:
		return ""
	var info := Input.get_joy_info(index)
	var guid := str(info.get("guid", ""))
	if guid == "":
		guid = "%s-%s-%s" % [Input.get_joy_name(index), str(info.get("vendor_id", "")), str(info.get("product_id", ""))]
	return guid

static func scan() -> Array:
	var out: Array = []
	for index in Input.get_connected_joypads():
		var name := Input.get_joy_name(int(index))
		out.append({"index": int(index), "guid": guid_of(int(index)), "name": name})
	return out

static func refresh() -> void:
	var devices := scan()
	var index := pick_index(devices)
	active_index = index
	if index < 0:
		active_guid = ""
		active_name = ""
		return
	var chosen := {}
	for item in devices:
		if int(item.get("index", -1)) == index:
			chosen = item
			break
	active_guid = str(chosen.get("guid", ""))
	active_name = str(chosen.get("name", ""))
	_release_mapping(active_guid)
	if active_guid != _applied:
		_apply_to_settings(active_guid, active_name)
		_applied = active_guid
		if not _has_profile(active_guid) or _rest_looks_wrong(index):
			offer_wizard = true

static func raw_axis(index: int, axis: int) -> float:
	if index < 0 or axis < 0:
		return 0.0
	return Input.get_joy_axis(index, axis)

static func mapped(channel: String, index: int) -> float:
	var axis := int(Settings.get_value("radio", "axis_" + channel, 0))
	var raw := raw_axis(index, axis)
	var throttle := channel == "throttle"
	return normalize(
		raw,
		float(Settings.get_value("cal_" + channel, "min", -1.0)),
		float(Settings.get_value("cal_" + channel, "center", 0.0)),
		float(Settings.get_value("cal_" + channel, "max", 1.0)),
		Settings.on("radio", "invert_" + channel, false),
		float(Settings.get_value("radio", "deadband", 0.04)),
		throttle)

static func save_profile(guid: String, device_name: String) -> void:
	if guid == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value(guid, "name", device_name)
	cfg.set_value(guid, "deadband", float(Settings.get_value("radio", "deadband", 0.04)))
	cfg.set_value(guid, "arm_button", int(Settings.get_value("radio", "reset_button", 0)))
	cfg.set_value(guid, "mode_button", int(Settings.get_value("radio", "pause_button", 1)))
	for channel in CHANNELS:
		cfg.set_value(guid, "axis_" + channel, int(Settings.get_value("radio", "axis_" + channel, 0)))
		cfg.set_value(guid, "invert_" + channel, Settings.on("radio", "invert_" + channel, false))
		cfg.set_value(guid, "min_" + channel, float(Settings.get_value("cal_" + channel, "min", -1.0)))
		cfg.set_value(guid, "center_" + channel, float(Settings.get_value("cal_" + channel, "center", 0.0)))
		cfg.set_value(guid, "max_" + channel, float(Settings.get_value("cal_" + channel, "max", 1.0)))
	cfg.save(PATH)
	_applied = guid
	offer_wizard = false

static func _has_profile(guid: String) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return false
	return cfg.has_section(guid)

static func _apply_to_settings(guid: String, device_name: String) -> void:
	var cfg := ConfigFile.new()
	var profiles := {}
	if cfg.load(PATH) == OK and cfg.has_section(guid):
		var row := {}
		for key in cfg.get_section_keys(guid):
			row[key] = cfg.get_value(guid, key)
		profiles[guid] = row
	var prof := profile_or_default(guid, device_name, profiles)
	var order := str(prof.get("order", "aetr"))
	var axes := default_axes(order)
	for channel in CHANNELS:
		var axis := int(prof.get("axis_" + channel, prof.get(channel, axes[channel])))
		Settings.set_value("radio", "axis_" + channel, axis, false)
		Settings.set_value("radio", "invert_" + channel, bool(prof.get("invert_" + channel, false)), false)
		Settings.set_value("cal_" + channel, "min", float(prof.get("min_" + channel, -1.0)), false)
		Settings.set_value("cal_" + channel, "center", float(prof.get("center_" + channel, 0.0)), false)
		Settings.set_value("cal_" + channel, "max", float(prof.get("max_" + channel, 1.0)), false)
	Settings.set_value("radio", "deadband", float(prof.get("deadband", 0.04)), false)
	Settings.set_value("radio", "reset_button", int(prof.get("arm_button", 0)), false)
	Settings.set_value("radio", "pause_button", int(prof.get("mode_button", 1)), false)
	Settings.set_value("radio", "device", active_index, false)
	Settings.set_value("radio", "guid", guid, false)
	Settings.set_value("radio", "device_name", device_name, false)

static func _rest_looks_wrong(index: int) -> bool:
	var rest := {}
	for channel in CHANNELS:
		var axis := int(Settings.get_value("radio", "axis_" + channel, 0))
		rest[channel] = raw_axis(index, axis)
		rest["axis_" + channel] = axis
	return looks_wrong(rest)

static func _release_mapping(guid: String) -> void:
	if guid == "":
		return
	# Drop SDL's gamepad reorder so axis 0..3 stay in the radio's channel order.
	if Input.has_method("remove_joy_mapping"):
		Input.call("remove_joy_mapping", guid)
