extends RefCounted

# OSD layouts and themes. The factory layout matches the original stacked OSD.

const ACTIVE := "user://osd_layouts/active.json"
const THEMES := "user://osd_layouts/themes.json"
const FONT_NAME := "DejaVu Sans Mono"
const STEP := 22.0 / 876.0

const ORDER := [
	"throttle", "speed", "altitude", "timer", "crashes", "angle", "name",
	"crosshair", "horizon", "heading", "sticks", "gforce", "rpm", "race",
	"back", "clock", "fps", "debug", "label", "cava_bars", "cava_wave", "hint", "chase",
]
const THEME_ORDER := ["betaflight", "classic", "amber", "neon", "minimal", "lain"]

static var live: Dictionary = {}
static var hold_save := false
static var force_demo := false
static var revision := 0
static var _seq := 10

static func self_test() -> bool:
	if not _script_ok("res://scripts/osd_editor.gd"):
		return _fail("editor script")
	if not _script_ok("res://scripts/osd.gd"):
		return _fail("view script")
	if not _script_ok("res://scripts/osd_widget.gd"):
		return _fail("widget script")
	var layout := factory()
	var seen := {}
	for item in layout["elements"]:
		var el: Dictionary = item
		seen[str(el["kind"])] = bool(el["visible"])
	for kind in ["name", "sticks", "throttle", "speed", "angle", "hint"]:
		if not bool(seen.get(kind, false)):
			return _fail("missing " + kind)
	if seen.has("debug") or seen.has("cava_bars") or seen.has("cava_wave"):
		return _fail("extra")
	var name_el: Dictionary = layout["elements"][0]
	if absf(float(name_el["x"])) > 0.0001 or absf(float(name_el["y"])) > 0.0001:
		return _fail("origin")
	var safe := safe_rect(Vector2(1600, 900))
	if absf(safe.position.x - 16.0) > 1.0 or absf(safe.position.y - 12.0) > 1.0:
		return _fail("safe")
	if absf(safe.size.x - 1568.0) > 2.0 or absf(safe.size.y - 876.0) > 2.0:
		return _fail("safe size")
	if absf(snap_value(0.11, true) - 0.125) > 0.001:
		return _fail("snap")
	if absf(snap_value(0.11, false) - 0.11) > 0.001:
		return _fail("snap off")
	for theme_id in THEME_ORDER:
		var theme := _stored(theme_id)
		for key in ["text", "shadow", "accent", "warning", "panel", "panel_a", "font", "outline"]:
			if not theme.has(key):
				return _fail("theme " + theme_id)
	layout["theme"] = "amber"
	layout["opacity"] = 0.5
	layout["scale"] = 1.25
	layout["snap"] = false
	layout["name"] = "TestLap"
	var first: Dictionary = layout["elements"][0]
	first["x"] = 0.2
	first["color"] = "#112233ff"
	var cava := make("cava_bars")
	cava["bars"] = 24
	cava["sens"] = 1.5
	cava["style"] = "wave"
	cava["text"] = "Gate A"
	layout["elements"].append(cava)
	var text := export_text(layout)
	var back := import_text(text)
	if back.is_empty():
		return _fail("import")
	if str(back["theme"]) != "amber":
		return _fail("theme roundtrip")
	if absf(float(back["opacity"]) - 0.5) > 0.001:
		return _fail("opacity")
	if absf(float(back["scale"]) - 1.25) > 0.001:
		return _fail("scale")
	if bool(back["snap"]):
		return _fail("snap flag")
	if str(back["name"]) != "TestLap":
		return _fail("name")
	var back_first: Dictionary = back["elements"][0]
	if absf(float(back_first["x"]) - 0.2) > 0.001:
		return _fail("x")
	if str(back_first["color"]) != "#112233ff":
		return _fail("color")
	var found := false
	for item in back["elements"]:
		var el: Dictionary = item
		if str(el["kind"]) == "cava_bars" and int(el["bars"]) == 24 and absf(float(el["sens"]) - 1.5) < 0.001:
			if str(el["text"]) == "Gate A":
				found = true
	if not found:
		return _fail("cava")
	var clipped := import_text(export_text({"theme": "neon", "opacity": 4.0, "scale": 0.1, "elements": []}))
	if clipped.is_empty() or absf(float(clipped["opacity"]) - 1.0) > 0.001 or absf(float(clipped["scale"]) - 0.5) > 0.001:
		return _fail("clamp")
	var path := "user://osd_layouts_test/round.json"
	if not save_to(path, layout):
		return _fail("save")
	var loaded := load_from(path)
	if loaded.is_empty() or str(loaded["theme"]) != "amber" or absf(float(loaded["opacity"]) - 0.5) > 0.001:
		return _fail("load")
	var theme_path := "user://osd_layouts_test/themes.json"
	var custom := _stored("neon")
	custom["text"] = "#112233ff"
	if not save_themes_to(theme_path, {"NightTest": custom}):
		return _fail("theme save")
	var themes = read_json(theme_path)
	if typeof(themes) != TYPE_DICTIONARY or not themes.has("NightTest"):
		return _fail("theme load")
	var saved: Dictionary = themes["NightTest"]
	if str(saved.get("text", "")) != "#112233ff":
		return _fail("theme color")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(theme_path))
	return true

static func factory() -> Dictionary:
	var elements: Array = []
	for kind in ["name", "sticks", "throttle", "speed", "angle", "hint"]:
		elements.append(make(kind, true))
	return {
		"version": 1,
		"name": "default",
		"theme": "betaflight",
		"opacity": 1.0,
		"scale": 1.0,
		"snap": true,
		"colors": {},
		"elements": elements,
	}

static func with_flags() -> Dictionary:
	var layout := factory()
	_set_flag(layout, "name", Settings.on("osd", "name", true))
	_set_flag(layout, "sticks", Settings.on("osd", "sticks", true))
	_set_flag(layout, "speed", Settings.on("osd", "speed", true))
	_set_flag(layout, "angle", Settings.on("osd", "angle", true))
	if Settings.on("osd", "debug", false):
		var el := make("debug", true)
		el["visible"] = true
		layout["elements"].append(el)
	return layout

static func current() -> Dictionary:
	if not live.is_empty():
		return live
	var embedded := str(Settings.get_value("osd", "layout", ""))
	if embedded != "":
		var parsed := import_text(embedded)
		if not parsed.is_empty():
			live = parsed
			return live
	if FileAccess.file_exists(ACTIVE):
		var from_file := load_from(ACTIVE)
		if not from_file.is_empty():
			live = from_file
			return live
	live = with_flags()
	return live

static func save_active(layout: Dictionary) -> bool:
	live = layout
	revision += 1
	if hold_save:
		return true
	var text := export_text(layout)
	Settings.set_value("osd", "layout", text)
	Settings.set_value("osd", "theme", str(layout.get("theme", "betaflight")))
	Settings.set_value("osd", "opacity", float(layout.get("opacity", 1.0)))
	Settings.set_value("osd", "scale", float(layout.get("scale", 1.0)))
	Settings.set_value("osd", "snap", bool(layout.get("snap", true)))
	_sync_flags(layout)
	return save_to(ACTIVE, layout)

static func kind_visible(kind: String, fallback: bool) -> bool:
	var layout := current()
	var seen := false
	var on := false
	for item in layout["elements"]:
		var el: Dictionary = item
		if str(el.get("kind", "")) != kind:
			continue
		seen = true
		if bool(el.get("visible", true)):
			on = true
	if not seen:
		return fallback
	return on

static func set_kind_visible(kind: String, on: bool) -> void:
	var layout := current()
	var found := false
	for item in layout["elements"]:
		var el: Dictionary = item
		if str(el.get("kind", "")) == kind:
			el["visible"] = on
			found = true
	if on and not found:
		var el := make(kind, true)
		el["visible"] = true
		layout["elements"].append(el)
	save_active(layout)

static func make(kind: String, stable: bool = false) -> Dictionary:
	var box := spec(kind)
	_seq += 1
	var ident := kind if stable else "%s_%d" % [kind, _seq]
	var bars := 16
	if kind == "cava_wave":
		bars = 24
	return {
		"id": ident,
		"kind": kind,
		"x": float(box.get("x", 0.1)),
		"y": float(box.get("y", 0.1)),
		"w": float(box.get("w", 0.3)),
		"h": float(box.get("h", 0.04)),
		"opacity": 1.0,
		"font": int(box.get("font", 18)),
		"scale": 1.0,
		"color": "",
		"visible": true,
		"text": "LainFpv" if kind == "label" else "",
		"bars": bars,
		"smooth": 0.45,
		"gravity": 0.85,
		"sens": 1.0,
		"style": "wave",
	}

static func spec(kind: String) -> Dictionary:
	var s := STEP
	match kind:
		"name":
			return _box(0.0, 0.0, 0.46, s * 1.15, 18)
		"sticks":
			return _box(0.0, s, 0.58, s * 2.15, 18)
		"throttle":
			return _box(0.0, s * 3.2, 0.3, s * 1.15, 18)
		"speed":
			return _box(0.0, s * 4.35, 0.32, s * 1.15, 18)
		"angle":
			return _box(0.0, s * 5.5, 0.32, s * 1.15, 18)
		"hint":
			return _box(0.0, s * 6.65, 0.72, s * 1.15, 18)
		"altitude":
			return _box(0.0, s * 7.9, 0.32, s * 1.15, 18)
		"timer":
			return _box(0.0, s * 9.05, 0.32, s * 1.15, 18)
		"crashes":
			return _box(0.0, s * 10.2, 0.32, s * 1.15, 18)
		"crosshair":
			return _box(0.46, 0.42, 0.08, 0.12, 18)
		"horizon":
			return _box(0.28, 0.36, 0.44, 0.24, 16)
		"heading":
			return _box(0.30, 0.0, 0.40, 0.07, 16)
		"gforce":
			return _box(0.74, 0.12, 0.2, s * 1.15, 18)
		"rpm":
			return _box(0.78, 0.5, 0.18, 0.28, 14)
		"race":
			return _box(0.62, 0.02, 0.34, 0.14, 18)
		"chase":
			return _box(0.62, 0.18, 0.34, 0.08, 18)
		"back":
			return _box(0.36, 0.58, 0.28, 0.07, 28)
		"clock":
			return _box(0.8, 0.02, 0.16, s * 1.15, 16)
		"fps":
			return _box(0.8, 0.06, 0.14, s * 1.15, 16)
		"debug":
			return _box(0.0, 0.7, 0.56, 0.14, 14)
		"label":
			return _box(0.28, 0.78, 0.4, s * 1.2, 18)
		"cava_bars":
			return _box(0.02, 0.7, 0.4, 0.24, 12)
		"cava_wave":
			return _box(0.5, 0.7, 0.46, 0.24, 12)
		_:
			return {}

static func safe_rect(view: Vector2) -> Rect2:
	var frame := view
	if frame.x < 2.0 or frame.y < 2.0:
		frame = Vector2(1600, 900)
	var aspect := frame.x / frame.y
	var target := 16.0 / 9.0
	var box := frame
	if aspect > target + 0.001:
		box.x = frame.y * target
	elif aspect < target - 0.001:
		box.y = frame.x / target
	var origin := (frame - box) * 0.5
	var inset := Vector2(box.x * 0.01, box.y * (12.0 / 900.0))
	return Rect2(origin + inset, box - inset * 2.0)

static func element_rect(safe: Rect2, el: Dictionary, global_scale: float) -> Rect2:
	var scale := maxf(global_scale * float(el.get("scale", 1.0)), 0.2)
	var pos := safe.position + Vector2(float(el.get("x", 0.0)), float(el.get("y", 0.0))) * safe.size
	var size := Vector2(float(el.get("w", 0.2)), float(el.get("h", 0.04))) * safe.size * scale
	return Rect2(pos, size)

static func snap_value(value: float, on: bool) -> float:
	if not on:
		return value
	return roundf(value * 32.0) / 32.0

static func export_text(layout: Dictionary) -> String:
	return JSON.stringify(_plain(layout), "\t")

static func import_text(text: String) -> Dictionary:
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return _normalize(parsed)

static func save_to(path: String, layout: Dictionary) -> bool:
	_ensure_dir(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(export_text(layout))
	return true

static func load_from(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	return import_text(FileAccess.get_file_as_string(path))

static func theme_catalog() -> Dictionary:
	var all := builtins()
	var extra = read_json(THEMES)
	if typeof(extra) == TYPE_DICTIONARY:
		for key in extra.keys():
			if typeof(extra[key]) == TYPE_DICTIONARY:
				all[str(key)] = extra[key]
	return all

static func colors_for(layout: Dictionary) -> Dictionary:
	var data := _stored(str(layout.get("theme", "betaflight")))
	var over = layout.get("colors", {})
	if typeof(over) == TYPE_DICTIONARY:
		for key in over.keys():
			data[str(key)] = over[key]
	return _paint(data)

static func save_named_theme(theme_name: String, layout: Dictionary) -> bool:
	var clean := theme_name.strip_edges()
	if clean == "" or clean.length() > 32:
		return false
	if THEME_ORDER.has(clean.to_lower()):
		return false
	var data := _stored(str(layout.get("theme", "betaflight")))
	var over = layout.get("colors", {})
	if typeof(over) == TYPE_DICTIONARY:
		for key in over.keys():
			data[str(key)] = over[key]
	var all := {}
	var extra = read_json(THEMES)
	if typeof(extra) == TYPE_DICTIONARY:
		all = extra
	all[clean] = data
	if not save_themes_to(THEMES, all):
		return false
	layout["theme"] = clean
	layout["colors"] = {}
	return save_active(layout)

static func list_layouts() -> PackedStringArray:
	var names := PackedStringArray()
	var dir := DirAccess.open("user://osd_layouts")
	if dir == null:
		return names
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json") and file_name != "active.json" and file_name != "themes.json":
			names.append(file_name.get_basename())
		file_name = dir.get_next()
	dir.list_dir_end()
	names.sort()
	return names

static func save_named(layout: Dictionary, layout_name: String) -> bool:
	var clean := layout_name.strip_edges().validate_filename()
	if clean == "" or clean.length() > 32:
		return false
	layout["name"] = clean
	var path := "user://osd_layouts/%s.json" % clean
	if not save_to(path, layout):
		return false
	return save_active(layout)

static func load_named(layout_name: String) -> Dictionary:
	var path := "user://osd_layouts/%s.json" % layout_name.validate_filename()
	var loaded := load_from(path)
	if loaded.is_empty():
		return {}
	save_active(loaded)
	return current()

static func analyzer():
	var bus := AudioServer.get_bus_index("Master")
	if bus < 0:
		return null
	for i in AudioServer.get_bus_effect_count(bus):
		var fx = AudioServer.get_bus_effect(bus, i)
		if fx is AudioEffectSpectrumAnalyzer:
			return AudioServer.get_bus_effect_instance(bus, i)
	var created := AudioEffectSpectrumAnalyzer.new()
	created.buffer_length = 0.12
	created.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_256
	AudioServer.add_bus_effect(bus, created)
	var idx := AudioServer.get_bus_effect_count(bus) - 1
	return AudioServer.get_bus_effect_instance(bus, idx)

static func builtins() -> Dictionary:
	return {
		"betaflight": _theme("#ffffffff", "#000000d9", "#ffffffff", "#ff5933ff", "#000000ff", 0.0, 0),
		"classic": _theme("#8cff73ff", "#001400e6", "#b6ff80ff", "#ffd24dff", "#001200ff", 0.28, 2),
		"amber": _theme("#ffb84dff", "#261000e6", "#ffd98aff", "#ff6a26ff", "#140800ff", 0.4, 2),
		"neon": _theme("#c8f6ffff", "#660099cc", "#ff3399ff", "#ffe14dff", "#12001fff", 0.45, 3),
		"minimal": _theme("#ebebebff", "#00000066", "#ebebebff", "#ff6666ff", "#000000ff", 0.0, 1),
		"lain": _theme("#c79effff", "#1a0033e6", "#8cf2d9ff", "#ff738cff", "#140224ff", 0.5, 2),
	}

static func read_json(path: String):
	if not FileAccess.file_exists(path):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(path))

static func save_themes_to(path: String, themes: Dictionary) -> bool:
	_ensure_dir(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(themes, "\t"))
	return true

static func _stored(theme_id: String) -> Dictionary:
	var catalog := theme_catalog()
	if catalog.has(theme_id) and typeof(catalog[theme_id]) == TYPE_DICTIONARY:
		var copy: Dictionary = catalog[theme_id]
		return copy.duplicate(true)
	var fallback: Dictionary = builtins()["betaflight"]
	return fallback.duplicate(true)

static func _paint(data: Dictionary) -> Dictionary:
	return {
		"text": _html(str(data.get("text", "#ffffffff"))),
		"shadow": _html(str(data.get("shadow", "#000000d9"))),
		"accent": _html(str(data.get("accent", "#ffffffff"))),
		"warning": _html(str(data.get("warning", "#ff5933ff"))),
		"panel": _html(str(data.get("panel", "#000000ff"))),
		"panel_a": clampf(float(data.get("panel_a", 0.0)), 0.0, 1.0),
		"outline": int(data.get("outline", 0)),
		"font": str(data.get("font", FONT_NAME)),
	}

static func _html(hex: String) -> Color:
	var color := Color.html(hex)
	if hex == "" or (color == Color(0, 0, 0, 1) and not hex.contains("000")):
		return Color.WHITE
	return color

static func _theme(text: String, shadow: String, accent: String, warning: String, panel: String, panel_a: float, outline: int) -> Dictionary:
	return {
		"text": text,
		"shadow": shadow,
		"accent": accent,
		"warning": warning,
		"panel": panel,
		"panel_a": panel_a,
		"outline": outline,
		"font": FONT_NAME,
	}

static func _box(x: float, y: float, w: float, h: float, font: int) -> Dictionary:
	return {"x": x, "y": y, "w": w, "h": h, "font": font}

static func _plain(layout: Dictionary) -> Dictionary:
	var elements: Array = []
	var raw = layout.get("elements", [])
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var el: Dictionary = item
			elements.append({
				"id": str(el.get("id", "")),
				"kind": str(el.get("kind", "")),
				"x": float(el.get("x", 0.0)),
				"y": float(el.get("y", 0.0)),
				"w": float(el.get("w", 0.2)),
				"h": float(el.get("h", 0.04)),
				"opacity": clampf(float(el.get("opacity", 1.0)), 0.0, 1.0),
				"font": int(el.get("font", 18)),
				"scale": clampf(float(el.get("scale", 1.0)), 0.4, 2.5),
				"color": str(el.get("color", "")),
				"visible": bool(el.get("visible", true)),
				"text": str(el.get("text", "")),
				"bars": clampi(int(el.get("bars", 16)), 8, 40),
				"smooth": clampf(float(el.get("smooth", 0.45)), 0.0, 0.95),
				"gravity": clampf(float(el.get("gravity", 0.85)), 0.05, 4.0),
				"sens": clampf(float(el.get("sens", 1.0)), 0.1, 4.0),
				"style": "circle" if str(el.get("style", "wave")) == "circle" else "wave",
			})
	var colors := {}
	var raw_colors = layout.get("colors", {})
	if typeof(raw_colors) == TYPE_DICTIONARY:
		colors = raw_colors.duplicate(true)
	return {
		"version": 1,
		"name": str(layout.get("name", "default")),
		"theme": str(layout.get("theme", "betaflight")),
		"opacity": clampf(float(layout.get("opacity", 1.0)), 0.0, 1.0),
		"scale": clampf(float(layout.get("scale", 1.0)), 0.5, 2.0),
		"snap": bool(layout.get("snap", true)),
		"colors": colors,
		"elements": elements,
	}

static func _normalize(parsed: Dictionary) -> Dictionary:
	var plain := _plain(parsed)
	var kept: Array = []
	for item in plain["elements"]:
		var el: Dictionary = item
		if spec(str(el["kind"])).is_empty():
			continue
		if str(el["id"]) == "":
			el["id"] = str(el["kind"])
		kept.append(el)
	plain["elements"] = kept
	return plain

static func _set_flag(layout: Dictionary, kind: String, on: bool) -> void:
	for item in layout["elements"]:
		var el: Dictionary = item
		if str(el.get("kind", "")) == kind:
			el["visible"] = on

static func _sync_flags(layout: Dictionary) -> void:
	var flags := {"name": "name", "sticks": "sticks", "speed": "speed", "angle": "angle", "debug": "debug"}
	for key in flags.keys():
		var kind: String = flags[key]
		var on := false
		var seen := false
		for item in layout["elements"]:
			var el: Dictionary = item
			if str(el.get("kind", "")) != kind:
				continue
			seen = true
			if bool(el.get("visible", false)):
				on = true
		if seen:
			Settings.set_value("osd", key, on)

static func _ensure_dir(dir_path: String) -> void:
	if dir_path == "":
		return
	DirAccess.make_dir_recursive_absolute(dir_path)

static func _script_ok(path: String) -> bool:
	var loaded = load(path)
	return loaded is Script and loaded.can_instantiate()

static func _fail(why: String) -> bool:
	print("OSD FAIL ", why)
	return false
