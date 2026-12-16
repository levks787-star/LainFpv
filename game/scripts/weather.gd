extends Node

const PUDDLE := "res://assets/decals/puddle.png"

var _id := "day"
var _rain: MultiMeshInstance3D
var _rain_x := PackedFloat32Array()
var _rain_y := PackedFloat32Array()
var _rain_z := PackedFloat32Array()
var _drops: Control
var _puddles: Node3D

static func budget(preset: String) -> int:
	match preset:
		"low":
			return 4
		"high":
			return 14
		"ultra":
			return 20
		_:
			return 8

static func self_test() -> bool:
	if budget("low") != 4 or budget("medium") != 8 or budget("high") != 14 or budget("ultra") != 20:
		return false
	if budget("") != 8:
		return false
	return true

func _ready() -> void:
	name = "Weather"
	if _blocked():
		return
	_puddles = Node3D.new()
	_puddles.name = "RainPuddles"
	add_child(_puddles)
	_build_rain()
	_build_drops()

func apply() -> void:
	if _blocked():
		return
	var raw := str(Settings.get_value("game", "weather", "day"))
	if raw == "sunset" or raw == "overcast" or raw == "rain" or raw == "night":
		_id = raw
	else:
		_id = "day"
	if _id == "day":
		_lights(false)
		_show_rain(false)
		return
	_sky()
	_lights(_id == "night" or _id == "sunset")
	_show_rain(_id == "rain")

func _process(delta: float) -> void:
	if _blocked() or _id == "day":
		return
	_blink()
	if _id == "rain":
		_fall(delta)

func _sky() -> void:
	var env_node := get_tree().root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var sun := get_tree().root.find_child("Sun", true, false) as DirectionalLight3D
	if env_node == null or env_node.environment == null:
		return
	var env := env_node.environment
	var ultra := str(Settings.get_value("graphics", "preset", "medium")) == "ultra"
	var look := _look(_id, ultra)
	if sun != null:
		sun.rotation_degrees = look["euler"]
		sun.light_color = look["sun"]
		sun.light_energy = float(look["energy"])
	env.fog_enabled = true
	env.fog_light_color = look["fog"]
	env.fog_density = float(look["fog_d"])
	env.fog_aerial_perspective = 0.62 if _id == "rain" or _id == "overcast" else 0.48
	env.fog_sky_affect = 0.95 if _id == "rain" else 0.82
	env.tonemap_exposure = float(look["exposure"])
	env.background_energy_multiplier = 0.16 if _id == "night" else 1.0
	if _id == "night":
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.035, 0.045, 0.08)
		env.ambient_light_energy = 0.45
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 1.0
	if env.sky != null and env.sky.sky_material is PanoramaSkyMaterial:
		(env.sky.sky_material as PanoramaSkyMaterial).energy_multiplier = float(look["sky"])
	if env.volumetric_fog_enabled:
		env.volumetric_fog_albedo = look["fog"]
		env.volumetric_fog_density = float(look["fog_d"]) * 0.4

func _look(id: String, ultra: bool) -> Dictionary:
	var euler := Vector3(-8, -50, 0)
	var sun := Color(1.0, 0.62, 0.34)
	var energy := 0.95
	var fog := Color(0.72, 0.5, 0.38)
	var sky := 0.78
	var exposure := 0.92 if ultra else 1.02
	var fog_d := 0.01 if ultra else 0.013
	if id == "overcast":
		euler = Vector3(-74, 20, 0)
		sun = Color(0.72, 0.76, 0.82)
		energy = 0.4
		fog = Color(0.52, 0.56, 0.6)
		sky = 0.36
		exposure = 0.84 if ultra else 0.94
		fog_d = 0.018 if ultra else 0.024
	elif id == "rain":
		euler = Vector3(-70, 35, 0)
		sun = Color(0.6, 0.64, 0.7)
		energy = 0.26
		fog = Color(0.4, 0.44, 0.48)
		sky = 0.24
		exposure = 0.76 if ultra else 0.84
		fog_d = 0.026 if ultra else 0.034
	elif id == "night":
		euler = Vector3(-20, 50, 0)
		sun = Color(0.22, 0.32, 0.58)
		energy = 0.02
		fog = Color(0.03, 0.045, 0.08)
		sky = 0.06
		exposure = 0.6 if ultra else 0.68
		fog_d = 0.014 if ultra else 0.02
	return {
		"euler": euler,
		"sun": sun,
		"energy": energy,
		"fog": fog,
		"sky": sky,
		"exposure": exposure,
		"fog_d": fog_d,
	}

func _lights(on: bool) -> void:
	var cap := budget(str(Settings.get_value("graphics", "preset", "medium")))
	var lights: Array[Light3D] = []
	for node in get_tree().get_nodes_in_group("night_light"):
		if node is Light3D:
			lights.append(node)
	lights.sort_custom(func(a: Light3D, b: Light3D) -> bool:
		return float(a.get_meta("budget_energy", 0.0)) > float(b.get_meta("budget_energy", 0.0))
	)
	var used := 0
	var shadows := 0
	var ultra := str(Settings.get_value("graphics", "preset", "medium")) == "ultra"
	for light in lights:
		var allow := on and used < cap
		var energy := float(light.get_meta("budget_energy", 0.0))
		light.set_meta("lit", allow)
		light.visible = allow
		light.light_energy = energy if allow else 0.0
		var want_shadow := allow and ultra and bool(light.get_meta("budget_shadow", false)) and shadows < 3
		light.shadow_enabled = want_shadow
		if want_shadow:
			shadows += 1
		if allow:
			used += 1

func _blink() -> void:
	var night := _id == "night"
	var pulse := 1.0
	if night:
		pulse = 1.0 if sin(float(Time.get_ticks_msec()) / 1000.0 * 2.6) > 0.2 else 0.06
	for node in get_tree().get_nodes_in_group("night_light"):
		if not node is Light3D:
			continue
		if not bool(node.get_meta("blink", false)) or not bool(node.get_meta("lit", false)):
			continue
		var base := float(node.get_meta("budget_energy", 0.0))
		node.light_energy = base * (pulse if night else 1.0)
	for node in get_tree().get_nodes_in_group("beacon_glow"):
		if not node is MeshInstance3D:
			continue
		var mat := (node as MeshInstance3D).material_override as StandardMaterial3D
		if mat == null:
			continue
		if _id == "night":
			mat.emission_energy_multiplier = 2.4 * pulse
		elif _id == "sunset":
			mat.emission_energy_multiplier = 1.8
		else:
			mat.emission_energy_multiplier = 0.9

func _build_rain() -> void:
	var count := _rain_amount()
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	_rain_x.resize(count)
	_rain_y.resize(count)
	_rain_z.resize(count)
	for i in count:
		_rain_x[i] = rng.randf_range(-8.0, 8.0)
		_rain_y[i] = rng.randf_range(-1.0, 12.0)
		_rain_z[i] = rng.randf_range(-8.0, 8.0)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _streak()
	multi.instance_count = count
	_rain = MultiMeshInstance3D.new()
	_rain.multimesh = multi
	_rain.material_override = _streak_mat()
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.custom_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 60, 80))
	_rain.visible = false
	add_child(_rain)

func _fall(delta: float) -> void:
	if _rain == null or _rain.multimesh == null:
		return
	var drone := get_tree().get_first_node_in_group("drone") as Node3D
	var origin := Vector3.ZERO
	if drone != null:
		origin = drone.global_position
	var multi := _rain.multimesh
	var step := 16.0 * delta
	for i in _rain_y.size():
		_rain_y[i] -= step
		if _rain_y[i] < -2.0:
			_rain_y[i] = 14.0
		var basis := Basis(Vector3.UP, 0.4)
		multi.set_instance_transform(i, Transform3D(basis, origin + Vector3(_rain_x[i], _rain_y[i], _rain_z[i])))

func _show_rain(on: bool) -> void:
	if _rain != null:
		_rain.visible = on
	if _drops != null:
		_drops.visible = on
	if _puddles == null:
		return
	for child in _puddles.get_children():
		child.free()
	if not on:
		return
	var map_id := str(Settings.get_value("game", "map", "yard"))
	var spots: Array[Vector3] = []
	if map_id == "forest":
		spots = [Vector3(0, 0.08, -1.2), Vector3(0.3, 0.08, -5.5), Vector3(-1.2, 0.06, -8)]
	elif map_id == "bridge":
		spots = [Vector3(0.2, 3.8, -18), Vector3(-0.5, 3.8, -26), Vector3(0.7, 3.8, -33)]
	else:
		spots = [Vector3(7.0, 0.09, -1.5), Vector3(6.6, 0.09, -5.5), Vector3(8.2, 0.09, -9.5), Vector3(7.4, 0.09, -14), Vector3(10.2, 0.3, -28)]
	for spot in spots:
		_puddle(spot)

func _puddle(pos: Vector3) -> void:
	var inst := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.4, 2.2)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = load(PUDDLE)
	mat.albedo_color = Color(0.45, 0.52, 0.58, 0.92)
	mat.roughness = 0.04
	mat.metallic = 0.72
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	inst.mesh = quad
	inst.position = pos
	inst.rotation_degrees = Vector3(-90, 18, 0)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puddles.add_child(inst)

func _build_drops() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	var lens := DropLens.new()
	var count := 4
	var preset := str(Settings.get_value("graphics", "preset", "medium"))
	if preset == "ultra":
		count = 14
	elif preset == "high":
		count = 11
	elif preset == "medium":
		count = 8
	lens.seed_drops(count)
	lens.visible = false
	layer.add_child(lens)
	_drops = lens

func _rain_amount() -> int:
	match str(Settings.get_value("graphics", "preset", "medium")):
		"low":
			return 70
		"high":
			return 280
		"ultra":
			return 420
		_:
			return 160

func _streak() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(tool, Vector3(0.012, 0, 0), 0.72)
	_quad(tool, Vector3(0, 0, 0.012), 0.72)
	return tool.commit()

func _quad(tool: SurfaceTool, right: Vector3, height: float) -> void:
	var a := -right
	var b := right
	var c := right + Vector3(0, height, 0)
	var d := -right + Vector3(0, height, 0)
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)
	tool.add_vertex(a)
	tool.add_vertex(c)
	tool.add_vertex(d)

func _streak_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.78, 0.84, 0.9, 0.55)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _blocked() -> bool:
	for flag in ["--self-test", "--bench", "--map-test", "--shots", "--compare-shots", "--grass-shots", "--trail-shot", "--menu-shots", "--race-shot"]:
		if _has(flag):
			return true
	return false

func _has(flag: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == flag:
			return true
	for arg in OS.get_cmdline_args():
		if arg == flag:
			return true
	return false

class DropLens extends Control:
	var drops: Array = []

	func seed_drops(count: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 19
		drops.clear()
		for _i in count:
			drops.append({
				"x": rng.randf(),
				"y": rng.randf(),
				"r": rng.randf_range(0.004, 0.012),
				"v": rng.randf_range(0.015, 0.045),
			})

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _process(delta: float) -> void:
		if not visible:
			return
		for i in drops.size():
			var drop: Dictionary = drops[i]
			var y := float(drop["y"]) + float(drop["v"]) * delta
			if y > 1.08:
				y = -0.04
			drop["y"] = y
			drops[i] = drop
		queue_redraw()

	func _draw() -> void:
		var view := get_viewport_rect().size
		for drop in drops:
			var item: Dictionary = drop
			var center := Vector2(float(item["x"]) * view.x, float(item["y"]) * view.y)
			var rad := float(item["r"]) * view.y
			draw_circle(center, rad, Color(0.8, 0.88, 0.92, 0.1))
			draw_arc(center, rad, -2.4, -0.4, 10, Color(0.95, 0.98, 1.0, 0.45), 1.2, true)
			if rad > 8.0:
				draw_line(center + Vector2(0, rad * 0.2), center + Vector2(0, rad * 1.3), Color(0.82, 0.9, 0.94, 0.16), 1.2)
