extends RefCounted
class_name MapKit

const WEAR := preload("res://shaders/wear.gdshader")
const GRASS := preload("res://shaders/grass.gdshader")
const SWAY := preload("res://shaders/sway_card.gdshader")
const WATER := preload("res://shaders/water.gdshader")
const GLASS := preload("res://shaders/glass.gdshader")
const DUST := preload("res://shaders/dust.gdshader")
const FILM := preload("res://shaders/film.gdshader")

var root: Node3D
var rng := RandomNumberGenerator.new()
var mats: Dictionary = {}
var hum_points: Array[Vector3] = []
var tree_points: Array[Vector3] = []
var creak_points: Array[Vector3] = []
var walls: Array = []
var _boxes: Dictionary = {}
var _grass_mesh: ArrayMesh
var _leaf_mat: ShaderMaterial
var _canopy: StandardMaterial3D
var map_seed := 0
var _ultra_mats: Dictionary = {}
var bounds_center := Vector3.ZERO
var bounds_half := Vector2(40, 40)
var _ground_y := 0.0
var grow_beds: Array[Vector4] = []
var grow_tops: Array[float] = []
var hard_rects: Array[Vector4] = []
var water_rects: Array[Vector4] = []
var _card_mesh: ArrayMesh
var _horizon_mat: StandardMaterial3D
var _opaque_mat: StandardMaterial3D
var cc0: RefCounted

func _init(anchor: Node3D, seed_value: int) -> void:
	root = anchor
	map_seed = seed_value
	rng.seed = seed_value
	_make_materials()
	cc0 = load("res://scripts/cc0_props.gd").new(self)

func _make_materials() -> void:
	var sets := {
		"concrete": [0.0, 0.45],
		"blocks": [0.0, 0.4],
		"rust": [0.55, 0.35],
		"gravel": [0.0, 0.5],
		"asphalt": [0.0, 0.55],
		"forest": [0.0, 0.5],
		"grass": [0.0, 0.7],
		"brick": [0.0, 0.35],
		"wood": [0.0, 0.55],
		"paintmetal": [0.35, 0.4],
		"iron": [0.45, 0.4],
		"plaster": [0.0, 0.5],
	}
	for name in sets.keys():
		var pair: Array = sets[name]
		mats[name] = _wear_mat(name, float(pair[0]))
	var grass_mat := ShaderMaterial.new()
	grass_mat.shader = GRASS
	grass_mat.set_shader_parameter("tex", load("res://assets/textures/grass_card.png"))
	mats["grass_card"] = grass_mat
	_leaf_mat = ShaderMaterial.new()
	_leaf_mat.shader = SWAY
	_leaf_mat.set_shader_parameter("tex", load("res://assets/textures/leaves.png"))
	_leaf_mat.set_shader_parameter("amp", 0.05)
	_canopy = StandardMaterial3D.new()
	_canopy.albedo_color = Color(0.2, 0.36, 0.16)
	_canopy.roughness = 0.92

func _wear_mat(name: String, metallic: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WEAR
	mat.set_shader_parameter("albedo_tex", load("res://assets/textures/%s_diff.jpg" % name))
	mat.set_shader_parameter("normal_tex", load("res://assets/textures/%s_nor.jpg" % name))
	mat.set_shader_parameter("rough_tex", load("res://assets/textures/%s_rough.jpg" % name))
	mat.set_shader_parameter("detail_tex", load("res://assets/textures/detail.png"))
	mat.set_shader_parameter("metallic", metallic)
	return mat

func mood(hdri: String, sun_euler: Vector3, sun_color: Color, sun_energy: float, fog_color: Color, sky_energy: float) -> void:
	var main := root.get_parent().get_parent()
	var env_node := main.get_node("WorldEnvironment") as WorldEnvironment
	var sun := main.get_node("Sun") as DirectionalLight3D
	if env_node != null and env_node.environment != null:
		var sky_mat := PanoramaSkyMaterial.new()
		sky_mat.panorama = load(hdri)
		sky_mat.energy_multiplier = sky_energy
		var sky := Sky.new()
		sky.sky_material = sky_mat
		env_node.environment.sky = sky
		env_node.environment.background_mode = Environment.BG_SKY
		env_node.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env_node.environment.ambient_light_energy = 1.0
		env_node.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env_node.environment.fog_light_color = fog_color
		env_node.environment.fog_aerial_perspective = 0.4
	if sun != null:
		sun.rotation_degrees = sun_euler
		sun.light_color = sun_color
		sun.light_energy = sun_energy

func jitter(base: Vector3, deg: float) -> Vector3:
	return base + Vector3(rng.randf_range(-deg, deg), rng.randf_range(-deg, deg), rng.randf_range(-deg, deg))

func ground(pos: Vector3, size: Vector3, mat_name: String, wear: Vector4, uv: float) -> void:
	var body := box(pos, size, mat_name, true, Vector3.ZERO, wear, Vector3.ONE, uv, true, false)
	var mesh_inst := body.get_child(0) as MeshInstance3D
	if mesh_inst != null:
		mesh_inst.set_meta("yard_ground", true)
		mesh_inst.set_instance_shader_parameter("relief", 0.08)
	if mat_name == "asphalt":
		hard_footprint(pos, size, 0.0)
	elif mat_name == "gravel" and minf(size.x, size.z) < 8.0:
		hard_footprint(pos, size, 0.0)
	elif mat_name == "grass" or mat_name == "forest" or mat_name == "gravel":
		var top := pos.y + size.y * 0.5
		if top > -0.6:
			grow_beds.append(Vector4(pos.x, pos.z, size.x * 0.5, size.z * 0.5))
			grow_tops.append(top)

func box(pos: Vector3, size: Vector3, mat_name: String, collide: bool, rot: Vector3, wear: Vector4, tint: Vector3, uv: float, shadow: bool = true, echo: bool = true) -> Node3D:
	var body: Node3D
	if collide:
		var solid := StaticBody3D.new()
		solid.collision_layer = 1
		solid.collision_mask = 0
		body = solid
	else:
		body = Node3D.new()
	body.position = pos
	body.rotation_degrees = rot
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = _box_mesh(size)
	_paint(mesh_inst, mat_name, wear, tint, uv)
	mesh_inst.set_meta("yard_size", size)
	mesh_inst.set_meta("yard_ground", false)
	if not shadow:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var reach := maxf(size.x, maxf(size.y, size.z))
	if reach < 1.2:
		mesh_inst.visibility_range_end = 42.0
		mesh_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mesh_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	elif reach > 12.0:
		mesh_inst.visibility_range_end = 400.0
	body.add_child(mesh_inst)
	if collide:
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		body.add_child(shape_node)
		if echo and size.x < 40.0 and size.z < 40.0 and size.y > 1.2:
			walls.append({"center": pos, "half": size * 0.5})
		var volume := size.x * size.y * size.z
		if size.y > 1.4 and volume > 8.0:
			var occ := OccluderInstance3D.new()
			var occ_box := BoxOccluder3D.new()
			occ_box.size = size * 0.92
			occ.occluder = occ_box
			body.add_child(occ)
	if _masks_grass(mat_name, pos, size):
		hard_footprint(pos, size, rot.y)
	root.add_child(body)
	return body

func _masks_grass(mat_name: String, pos: Vector3, size: Vector3) -> bool:
	if mat_name != "asphalt" and mat_name != "concrete" and mat_name != "blocks" and mat_name != "brick" and mat_name != "plaster":
		return false
	var bottom := pos.y - size.y * 0.5
	var top := pos.y + size.y * 0.5
	return bottom < 0.55 and top > -0.2

func hard_footprint(pos: Vector3, size: Vector3, yaw_deg: float) -> void:
	var h := size * 0.5
	var c := cos(deg_to_rad(yaw_deg))
	var s := sin(deg_to_rad(yaw_deg))
	var ex := absf(h.x * c) + absf(h.z * s) + 0.35
	var ez := absf(h.x * s) + absf(h.z * c) + 0.35
	hard_rects.append(Vector4(pos.x, pos.z, ex, ez))

func _box_mesh(size: Vector3) -> BoxMesh:
	var key := "%.3f,%.3f,%.3f" % [size.x, size.y, size.z]
	if _boxes.has(key):
		return _boxes[key]
	var mesh := BoxMesh.new()
	mesh.size = size
	_boxes[key] = mesh
	return mesh

func _paint(mesh_inst: MeshInstance3D, mat_name: String, wear: Vector4, tint: Vector3, uv: float) -> void:
	mesh_inst.material_override = mats[mat_name]
	mesh_inst.set_instance_shader_parameter("wear", wear)
	mesh_inst.set_instance_shader_parameter("tint", tint)
	mesh_inst.set_instance_shader_parameter("uv_scale", uv)
	mesh_inst.set_instance_shader_parameter("relief", 0.045)
	mesh_inst.set_instance_shader_parameter("displace", 0.0)
	mesh_inst.set_meta("yard_mat", mat_name)
	mesh_inst.set_meta("yard_wear", wear)
	mesh_inst.set_meta("yard_tint", tint)
	mesh_inst.set_meta("yard_uv", uv)

func tapered(pos: Vector3, height: float, bottom_r: float, top_r: float, mat_name: String, wear: Vector4, tint: Vector3, uv: float, collide: bool) -> Node3D:
	var body: Node3D
	if collide:
		var solid := StaticBody3D.new()
		solid.collision_layer = 1
		solid.collision_mask = 0
		body = solid
	else:
		body = Node3D.new()
	body.position = pos + Vector3(0, height * 0.5, 0)
	var mesh_inst := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom_r
	mesh.top_radius = top_r
	mesh.height = height
	mesh.radial_segments = 20
	mesh_inst.mesh = mesh
	_paint(mesh_inst, mat_name, wear, tint, uv)
	mesh_inst.set_meta("yard_size", Vector3(maxf(bottom_r, top_r) * 2.0, height, maxf(bottom_r, top_r) * 2.0))
	body.add_child(mesh_inst)
	if collide:
		var shape_node := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = (bottom_r + top_r) * 0.5
		shape.height = height
		shape_node.shape = shape
		body.add_child(shape_node)
		if height > 6.0:
			var occ := OccluderInstance3D.new()
			var occ_box := BoxOccluder3D.new()
			occ_box.size = Vector3(bottom_r * 1.7, height * 0.9, bottom_r * 1.7)
			occ.occluder = occ_box
			body.add_child(occ)
	root.add_child(body)
	return body

func column(pos: Vector3, height: float, radius: float = 0.32) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos + Vector3(0, height * 0.5, 0)
	body.rotation_degrees = Vector3(rng.randf_range(-1.1, 1.1), rng.randf_range(0, 40), rng.randf_range(-1.1, 1.1))
	var mesh_inst := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * rng.randf_range(0.92, 1.05)
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh_inst.mesh = mesh
	_paint(mesh_inst, "blocks", Vector4(0.55, 0.22, 0.08, 0.0), Vector3(rng.randf_range(0.86, 1.05), rng.randf_range(0.86, 1.02), rng.randf_range(0.84, 1.0)), 0.55)
	body.add_child(mesh_inst)
	var shape_node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	shape_node.shape = shape
	body.add_child(shape_node)
	root.add_child(body)

func pipe(pos: Vector3, length: float, radius: float, along: Vector3, mat_name: String, wear: Vector4 = Vector4(0.3, 0.05, 0.65, 0.0)) -> Node3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	if absf(along.y) < 0.9:
		body.basis = Basis.looking_at(along, Vector3.UP)
		body.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var mesh_inst := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 10
	mesh_inst.mesh = mesh
	_paint(mesh_inst, mat_name, wear, Vector3(0.9, 0.82, 0.7), 0.8)
	body.add_child(mesh_inst)
	var shape_node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = length
	shape_node.shape = shape
	body.add_child(shape_node)
	root.add_child(body)
	return body

func ring(pos: Vector3, outer: float, inner: float, rot: Vector3) -> void:
	var mesh_inst := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.outer_radius = outer
	mesh.inner_radius = inner
	mesh.rings = 12
	mesh.ring_segments = 8
	mesh_inst.mesh = mesh
	mesh_inst.position = pos
	mesh_inst.rotation_degrees = rot
	_paint(mesh_inst, "blocks", Vector4(0.5, 0.15, 0.1, 0.05), Vector3.ONE, 0.7)
	root.add_child(mesh_inst)

func container(pos: Vector3, yaw: float, tint: Vector3, length: float = 6.0) -> void:
	var size := Vector3(2.35, 2.45, length)
	var body := box(pos + Vector3(0, size.y * 0.5, 0), size, "paintmetal", true, Vector3(rng.randf_range(-0.6, 0.6), yaw, rng.randf_range(-0.4, 0.4)), Vector4(0.35, 0.0, 0.55, 0.08), tint, 0.35)
	hard_footprint(pos, size, yaw)
	var door_pos := pos + Vector3(0.9, 1.15, length * 0.5 + 0.04)
	var door := box(door_pos, Vector3(1.05, 2.15, 0.06), "paintmetal", false, Vector3(0, yaw + rng.randf_range(8, 22), 0), Vector4(0.4, 0.0, 0.7, 0.0), tint * 0.85, 0.4, true, false)
	cc0.cover_container(body, door)

func night_lamp(pos: Vector3, energy: float, color: Color, kind: String, shadow: bool = false) -> void:
	var glow_pos := pos
	var light: Light3D
	if kind == "pole" or kind == "mast":
		var tall := 6.2 if kind == "mast" else 4.5
		_stand(pos, tall, kind == "pole")
		glow_pos = pos + Vector3(0.62 if kind == "pole" else 0.0, tall, 0.0)
		if kind == "mast":
			var spot := SpotLight3D.new()
			spot.spot_range = 18.0 + energy * 1.5
			spot.spot_angle = 48.0
			spot.rotation_degrees = Vector3(-68, 25, 0)
			light = spot
		else:
			var omni := OmniLight3D.new()
			omni.omni_range = 16.0 + energy
			light = omni
		light.position = glow_pos
	elif kind == "wall":
		box(pos, Vector3(0.22, 0.14, 0.16), "iron", false, Vector3.ZERO, Vector4(0.35, 0.0, 0.45, 0.0), Vector3(0.32, 0.32, 0.34), 1.1, false, false)
		glow_pos = pos + Vector3(0, -0.02, 0.1)
		var omni := OmniLight3D.new()
		omni.omni_range = 7.0 + energy
		light = omni
		light.position = glow_pos
	elif kind == "beacon":
		var omni := OmniLight3D.new()
		omni.omni_range = 22.0
		light = omni
		light.position = pos
		light.set_meta("blink", true)
		glow_pos = pos
	else:
		box(pos, Vector3(0.62, 0.16, 0.28), "iron", false, Vector3(62, 18, 0), Vector4(0.3, 0.0, 0.5, 0.0), Vector3(0.38, 0.38, 0.4), 0.9, false, false)
		var spot := SpotLight3D.new()
		spot.spot_range = 24.0 + energy
		spot.spot_angle = 46.0
		spot.rotation_degrees = Vector3(-78, 15, 0)
		light = spot
		light.position = pos
		glow_pos = pos + Vector3(0, -0.12, 0.16)
	var bulb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.09 if kind == "beacon" else 0.055
	sphere.height = sphere.radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.9 if kind == "beacon" else 1.5
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb.mesh = sphere
	bulb.material_override = mat
	bulb.position = glow_pos
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "beacon":
		bulb.add_to_group("beacon_glow")
	root.add_child(bulb)
	light.light_color = color
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.add_to_group("night_light")
	light.set_meta("budget_energy", energy)
	light.set_meta("budget_shadow", shadow)
	light.set_meta("lit", false)
	root.add_child(light)

func _stand(pos: Vector3, tall: float, arm: bool) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos + Vector3(0, tall * 0.5, 0)
	var mesh_inst := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.04
	mesh.bottom_radius = 0.07
	mesh.height = tall
	mesh.radial_segments = 6
	mesh_inst.mesh = mesh
	_paint(mesh_inst, "iron", Vector4(0.45, 0.08, 0.55, 0.0), Vector3(0.42, 0.4, 0.38), 1.5)
	body.add_child(mesh_inst)
	var shape_node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.08
	shape.height = tall
	shape_node.shape = shape
	body.add_child(shape_node)
	root.add_child(body)
	if arm:
		box(pos + Vector3(0.32, tall, 0), Vector3(0.7, 0.045, 0.045), "iron", false, Vector3.ZERO, Vector4(0.4, 0.0, 0.5, 0.0), Vector3(0.4, 0.38, 0.36), 1.3, false, false)
		box(pos + Vector3(0.62, tall - 0.12, 0), Vector3(0.24, 0.1, 0.18), "iron", false, Vector3.ZERO, Vector4(0.35, 0.0, 0.45, 0.0), Vector3(0.34, 0.33, 0.32), 1.0, false, false)

func lamp(pos: Vector3, energy: float, color: Color, flicker: bool) -> void:
	box(pos, Vector3(0.28, 0.16, 0.22), "iron", false, Vector3.ZERO, Vector4(0.2, 0.0, 0.4, 0.0), Vector3(0.4, 0.4, 0.42), 1.2, false, false)
	var bulb := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy * 2.0
	mat.roughness = 0.4
	bulb.mesh = mesh
	bulb.material_override = mat
	bulb.position = pos + Vector3(0, 0.16, 0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bulb)
	var light := OmniLight3D.new()
	light.position = bulb.position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 7.0 + energy
	light.shadow_enabled = false
	if flicker:
		light.set_script(load("res://scripts/lamp_flicker.gd"))
	root.add_child(light)
	hum_points.append(pos)

func window(pos: Vector3, size: Vector2, rot: Vector3, dust: float, broken: float, ajar: float) -> void:
	var cols := 2
	var rows := 2
	for ix in cols:
		for iy in rows:
			if broken > 0.8 and ix == 1 and iy == 0:
				continue
			var pane := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(size.x / float(cols) - 0.04, size.y / float(rows) - 0.04)
			var mat := ShaderMaterial.new()
			mat.shader = GLASS
			mat.set_shader_parameter("dust", dust * rng.randf_range(0.6, 1.2))
			mat.set_shader_parameter("broken", broken if ix == 0 and iy == 1 else 0.0)
			quad.material = mat
			pane.mesh = quad
			var local := Vector3((float(ix) - 0.5) * size.x * 0.5, (float(iy) - 0.5) * size.y * 0.5, 0)
			pane.position = pos + local
			pane.rotation_degrees = rot
			if ajar > 1.0 and ix == 0 and iy == 1:
				pane.rotate_y(deg_to_rad(ajar))
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(pane)

func poster(path: String, pos: Vector3, rot: Vector3, size: Vector2) -> void:
	_card(path, pos, size, rot, 0.0)

func loose_paper(pos: Vector3, rot: Vector3) -> void:
	_card("res://assets/decals/poster_shift.png", pos, Vector2(0.28, 0.36), rot, 0.035)

func cobweb(pos: Vector3, rot: Vector3) -> void:
	var mesh_inst := _card("res://assets/decals/cobweb.png", pos, Vector2(0.7, 0.55), rot, 0.012)
	mesh_inst.visibility_range_end = 14.0
	mesh_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

func _card(path: String, pos: Vector3, size: Vector2, rot: Vector3, amp: float) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = SWAY
	mat.set_shader_parameter("tex", load(path))
	mat.set_shader_parameter("amp", amp)
	quad.material = mat
	mesh_inst.mesh = quad
	mesh_inst.position = pos
	mesh_inst.rotation_degrees = rot
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh_inst)
	return mesh_inst

func decal(path: String, pos: Vector3, size: Vector3, rot: Vector3) -> void:
	# A flat card, not a Decal node: the compatibility renderer used for
	# screenshots does not draw decals, and a card is cheaper in flight too.
	var mesh_inst := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size.x, maxf(size.z, size.y))
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = load(path)
	mat.albedo_color = Color(0.85, 0.8, 0.72, 0.9)
	mat.roughness = 0.86
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad.material = mat
	mesh_inst.mesh = quad
	mesh_inst.position = pos
	mesh_inst.rotation_degrees = rot
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh_inst)

func cable(a: Vector3, b: Vector3, sag: float) -> void:
	var steps := 7
	var prev := a
	for i in steps:
		var t := float(i + 1) / float(steps)
		var point := a.lerp(b, t)
		point.y -= sin(t * PI) * sag
		var mid := (prev + point) * 0.5
		var span := point - prev
		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.02, 0.02, span.length())
		mesh_inst.mesh = mesh
		mesh_inst.position = mid
		if span.length() > 0.05:
			mesh_inst.basis = Basis.looking_at(span.normalized(), Vector3.UP)
		_paint(mesh_inst, "rust", Vector4(0.2, 0.0, 0.8, 0.0), Vector3(0.7, 0.55, 0.4), 2.0)
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mesh_inst)
		prev = point

func sheet(pos: Vector3, size: Vector2, rot: Vector3, cloth: Color, edge: Color) -> void:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "Film"
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = 8
	plane.subdivide_depth = 6
	var mat := ShaderMaterial.new()
	mat.shader = FILM
	mat.set_shader_parameter("cloth_color", Vector3(cloth.r, cloth.g, cloth.b))
	mat.set_shader_parameter("edge_color", Vector3(edge.r, edge.g, edge.b))
	plane.material = mat
	mesh_inst.mesh = plane
	mesh_inst.position = pos
	mesh_inst.rotation_degrees = rot
	mesh_inst.set_script(load("res://scripts/film_flutter.gd"))
	root.add_child(mesh_inst)

func drip(pos: Vector3) -> void:
	var drops := CPUParticles3D.new()
	drops.position = pos
	drops.amount = 6
	drops.lifetime = 1.1
	drops.explosiveness = 0.0
	drops.direction = Vector3(0, -1, 0)
	drops.spread = 3.0
	drops.gravity = Vector3(0, -8, 0)
	drops.initial_velocity_min = 0.15
	drops.initial_velocity_max = 0.55
	var mesh := SphereMesh.new()
	mesh.radius = 0.015
	mesh.height = 0.03
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.65, 0.75, 0.78, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.05
	drops.mesh = mesh
	drops.material_override = mat
	drops.visibility_aabb = AABB(Vector3(-0.4, -2.0, -0.4), Vector3(0.8, 2.2, 0.8))
	root.add_child(drops)

func shaft(pos: Vector3, height: float) -> void:
	var mesh_inst := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.4, height)
	var mat := ShaderMaterial.new()
	mat.shader = DUST
	quad.material = mat
	mesh_inst.mesh = quad
	mesh_inst.position = pos + Vector3(0, height * 0.5, 0)
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh_inst)
	var twin := mesh_inst.duplicate()
	twin.rotate_y(PI * 0.5)
	root.add_child(twin)

func can(pos: Vector3, radius: float, height: float, mass: float, color: Color) -> void:
	var body := RigidBody3D.new()
	body.position = pos
	body.mass = mass
	body.linear_damp = 0.25
	body.angular_damp = 0.4
	body.collision_layer = 1
	body.collision_mask = 1
	body.contact_monitor = true
	body.max_contacts_reported = 1
	var mesh_inst := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 0.92
	mesh.height = height
	mesh.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.45
	mat.metallic = 0.15
	mesh_inst.mesh = mesh
	mesh_inst.material_override = mat
	var shape_node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	shape_node.shape = shape
	body.add_child(mesh_inst)
	body.add_child(shape_node)
	body.set_script(load("res://scripts/knock_prop.gd"))
	root.add_child(body)

func prop(slug: String, pos: Vector3, rot: Vector3, scale: float, collide: Vector3) -> void:
	var path := "res://assets/props/%s/%s_1k.gltf" % [slug, slug]
	if not ResourceLoader.exists(path):
		push_error("missing prop " + path)
		return
	var inst := (load(path) as PackedScene).instantiate()
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = rot
	holder.scale = Vector3.ONE * scale
	holder.add_child(inst)
	if collide != Vector3.ZERO:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		body.rotation_degrees = rot
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = collide * scale
		shape_node.shape = shape
		shape_node.position.y = collide.y * scale * 0.5
		body.add_child(shape_node)
		root.add_child(body)
	for mesh_inst in holder.find_children("*", "MeshInstance3D", true, false):
		if mesh_inst is MeshInstance3D:
			var geo := mesh_inst as MeshInstance3D
			geo.visibility_range_end = 80.0
			geo.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(holder)

func tree(pos: Vector3, scale: float) -> void:
	cc0.tree(pos, scale)

func bush(pos: Vector3, scale: float) -> void:
	cc0.bush(pos, scale)

func _foliage(path: String, pos: Vector3, scale: float, trunk_r: float, trunk_h: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var inst := (load(path) as PackedScene).instantiate()
	inst.position = pos
	inst.rotation.y = rng.randf() * TAU
	inst.scale = Vector3.ONE * scale
	_dress_tree(inst)
	root.add_child(inst)
	if trunk_r > 0.0:
		var body := StaticBody3D.new()
		body.position = pos
		body.collision_layer = 1
		body.collision_mask = 0
		var shape_node := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = trunk_r * scale
		shape.height = trunk_h * scale
		shape_node.shape = shape
		shape_node.position.y = trunk_h * scale * 0.5
		body.add_child(shape_node)
		root.add_child(body)

func _dress_tree(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_inst := node as MeshInstance3D
		var node_name := str(mesh_inst.name)
		mesh_inst.visibility_range_end = 150.0
		mesh_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if node_name.begins_with("Card"):
			mesh_inst.set_surface_override_material(0, _leaf_mat)
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif node_name.begins_with("Clump") or node_name == "A" or node_name == "B" or node_name == "C":
			var canopy := _canopy.duplicate() as StandardMaterial3D
			canopy.albedo_color = Color(0.16 + rng.randf() * 0.08, 0.3 + rng.randf() * 0.1, 0.12)
			mesh_inst.set_surface_override_material(0, canopy)
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mesh_inst.set_surface_override_material(0, mats["wood"])
			var wood_wear := Vector4(0.4, 0.18, 0.0, 0.0)
			var wood_tint := Vector3(0.75, 0.68, 0.55)
			mesh_inst.set_instance_shader_parameter("wear", wood_wear)
			mesh_inst.set_instance_shader_parameter("uv_scale", 0.85)
			mesh_inst.set_instance_shader_parameter("tint", wood_tint)
			mesh_inst.set_meta("yard_mat", "wood")
			mesh_inst.set_meta("yard_wear", wood_wear)
			mesh_inst.set_meta("yard_tint", wood_tint)
			mesh_inst.set_meta("yard_uv", 0.85)
	for child in node.get_children():
		_dress_tree(child)

func grass_patch(center: Vector3, area: Vector2, count: int) -> void:
	cc0.clumps(center, area, count)

func _make_grass() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_blade(tool, Vector3(0.09, 0, 0), Vector3(0, 0.42, 0))
	_blade(tool, Vector3(0, 0, 0.08), Vector3(0, 0.36, 0))
	tool.generate_normals()
	return tool.commit()

func _blade(tool: SurfaceTool, right: Vector3, up: Vector3) -> void:
	var a := -right
	var b := right
	var c := right + up
	var d := -right + up
	tool.set_color(Color.WHITE)
	tool.set_uv(Vector2(0, 0))
	tool.add_vertex(a)
	tool.set_color(Color.WHITE)
	tool.set_uv(Vector2(1, 0))
	tool.add_vertex(b)
	tool.set_color(Color.WHITE)
	tool.set_uv(Vector2(1, 1))
	tool.add_vertex(c)
	tool.set_color(Color.WHITE)
	tool.set_uv(Vector2(0, 0))
	tool.add_vertex(a)
	tool.set_color(Color.WHITE)
	tool.set_uv(Vector2(1, 1))
	tool.add_vertex(c)
	tool.set_color(Color.WHITE)
	tool.set_uv(Vector2(0, 1))
	tool.add_vertex(d)

func pebbles(center: Vector3, radius: float, count: int) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var mesh := SphereMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.07
	mesh.radial_segments = 6
	mesh.rings = 3
	multi.mesh = mesh
	multi.instance_count = count
	for i in count:
		var ang := rng.randf() * TAU
		var dist := rng.randf() * radius
		var p := center + Vector3(cos(ang) * dist, 0.03, sin(ang) * dist)
		var s := rng.randf_range(0.4, 1.6)
		multi.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, rng.randf_range(0.4, 1.0), s)), p))
	var mesh_inst := MultiMeshInstance3D.new()
	mesh_inst.multimesh = multi
	mesh_inst.material_override = mats["gravel"]
	mesh_inst.set_meta("yard_mat", "gravel")
	mesh_inst.set_meta("yard_wear", Vector4(0.35, 0.05, 0.0, 0.0))
	mesh_inst.set_meta("yard_tint", Vector3.ONE)
	mesh_inst.set_meta("yard_uv", 0.8)
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_inst.visibility_range_end = 16.0
	mesh_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(mesh_inst)

func water(pos: Vector3, size: Vector2, deep: Color, shallow: Color) -> void:
	var mesh_inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	mat.set_shader_parameter("deep", Vector3(deep.r, deep.g, deep.b))
	mat.set_shader_parameter("shallow", Vector3(shallow.r, shallow.g, shallow.b))
	plane.material = mat
	mesh_inst.mesh = plane
	mesh_inst.position = pos
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh_inst)
	water_rects.append(Vector4(pos.x, pos.z, size.x * 0.5, size.y * 0.5))

func excavator(pos: Vector3, yaw: float) -> void:
	var path := "res://assets/models/excavator.glb"
	if not ResourceLoader.exists(path):
		return
	var inst := (load(path) as PackedScene).instantiate()
	inst.position = pos
	inst.rotation_degrees = Vector3(0, yaw, rng.randf_range(-1.5, 1.5))
	root.add_child(inst)
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 2.3, 4.2)
	shape_node.shape = shape
	shape_node.position = Vector3(0, 1.15, -0.4)
	body.add_child(shape_node)
	root.add_child(body)

func fence(from: Vector3, to: Vector3, posts: int) -> void:
	cc0.fence_line(from, to, posts)

func edge(kind: String, center: Vector3, half: Vector2, ground_y: float) -> void:
	bounds_center = center
	bounds_half = half
	_ground_y = ground_y
	var skirt_mat := "gravel" if kind == "yard" else "forest"
	box(Vector3(center.x, ground_y - 0.58, center.z), Vector3((half.x + 40.0) * 2.0, 1.0, (half.y + 40.0) * 2.0), skirt_mat, false, Vector3.ZERO, Vector4(0.35, 0.12, 0.0, 0.0), Vector3(0.72, 0.74, 0.68), 0.35, false, false)
	_boundary(center, half)
	cc0.forest_wall(kind, center, half, ground_y)
	var far := 80
	if kind == "forest":
		far = 120
	elif kind == "bridge":
		far = 72
	_tree_ring(center, half, far, 26.0, 44.0, ground_y, 1.05, 1.7, Color(0.16, 0.24, 0.13), true)
	if kind == "yard":
		_silhouettes(center, half, ground_y, 9, "concrete", 8.0, 26.0)
	elif kind == "bridge":
		_silhouettes(center, half, ground_y, 7, "plaster", 6.0, 16.0)
	_scatter_decals(center, half, ground_y)
	var field = load("res://scripts/grass_field.gd").new()
	field.sow(self)

func apply_look(ultra: bool) -> void:
	if ultra:
		_build_ultra()
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		if not node.has_meta("yard_mat"):
			continue
		var mat_name := str(node.get_meta("yard_mat"))
		if ultra and _ultra_mats.has(mat_name):
			node.material_override = _ultra_mats[mat_name]
		elif mats.has(mat_name):
			node.material_override = mats[mat_name]
		node.set_instance_shader_parameter("wear", node.get_meta("yard_wear"))
		node.set_instance_shader_parameter("tint", node.get_meta("yard_tint"))
		var uv := float(node.get_meta("yard_uv"))
		var broad := false
		if node.has_meta("yard_ground") and bool(node.get_meta("yard_ground")):
			broad = true
		if ultra and broad:
			uv *= 0.42
		node.set_instance_shader_parameter("uv_scale", uv)
		_ground_mesh(node, ultra)
	_reflection(ultra)
	_litter(ultra)
	if not ultra:
		_ultra_mats.clear()

func _ground_mesh(node: GeometryInstance3D, ultra: bool) -> void:
	if not node is MeshInstance3D:
		return
	var mesh_inst := node as MeshInstance3D
	if not mesh_inst.has_meta("yard_size"):
		mesh_inst.set_instance_shader_parameter("displace", 0.0)
		return
	var size: Vector3 = mesh_inst.get_meta("yard_size")
	var ground := false
	if mesh_inst.has_meta("yard_ground"):
		ground = bool(mesh_inst.get_meta("yard_ground"))
	var plane := ultra and ground and size.x >= 14.0 and size.z >= 14.0 and size.y <= 2.5
	var vis := "box"
	if mesh_inst.has_meta("yard_vis"):
		vis = str(mesh_inst.get_meta("yard_vis"))
	if plane:
		if vis != "plane":
			var grid := PlaneMesh.new()
			grid.size = Vector2(size.x, size.z)
			var sub := 40 if maxf(size.x, size.z) > 80.0 else 22
			grid.subdivide_width = sub
			grid.subdivide_depth = sub
			mesh_inst.mesh = grid
			mesh_inst.position.y = size.y * 0.5
			mesh_inst.set_meta("yard_vis", "plane")
		mesh_inst.set_instance_shader_parameter("displace", 1.0)
		mesh_inst.set_instance_shader_parameter("relief", 0.08)
	else:
		if vis == "plane":
			mesh_inst.mesh = _box_mesh(size)
			mesh_inst.position.y = 0.0
			mesh_inst.set_meta("yard_vis", "box")
		mesh_inst.set_instance_shader_parameter("displace", 0.0)

func _build_ultra() -> void:
	if not _ultra_mats.is_empty():
		return
	var path := "res://assets/textures/ultra/sets.json"
	if not ResourceLoader.exists(path):
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var catalog: Dictionary = parsed
	var shader: Shader = load("res://shaders/wear_ultra.gdshader")
	var detail: Texture = load("res://assets/textures/detail.png")
	var cats := {
		"concrete": ["concrete", "tiles"],
		"blocks": ["concrete", "brick"],
		"plaster": ["plaster"],
		"brick": ["brick"],
		"rust": ["metal"],
		"paintmetal": ["metal"],
		"iron": ["metal"],
		"wood": ["wood", "bark"],
		"gravel": ["gravel", "sand", "rock"],
		"asphalt": ["asphalt", "mud"],
		"forest": ["soil", "litter", "moss"],
		"grass": ["grass", "moss", "litter"],
	}
	for mat_name in cats.keys():
		var slugs: Array = []
		for cat in cats[mat_name]:
			if catalog.has(cat):
				slugs.append_array(catalog[cat])
		if slugs.is_empty():
			continue
		var pair := _pair(slugs, mat_name)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		if not _bind_pair(mat, str(pair[0]), str(pair[1])):
			continue
		mat.set_shader_parameter("detail_tex", detail)
		var base: ShaderMaterial = mats[mat_name]
		mat.set_shader_parameter("metallic", base.get_shader_parameter("metallic"))
		_ultra_mats[mat_name] = mat

func _pair(slugs: Array, salt: String) -> Array:
	var n := slugs.size()
	var h := absi(hash(salt + str(map_seed)))
	var i := h % n
	var j := i
	if n > 1:
		j = (i + 1 + int(h / n) % (n - 1)) % n
	return [slugs[i], slugs[j]]

func _bind_pair(mat: ShaderMaterial, stem_a: String, stem_b: String) -> bool:
	var root_path := "res://assets/textures/ultra/"
	var maps := ["diff", "nor", "rough", "disp"]
	var slots := ["albedo", "normal", "rough", "height"]
	for index in maps.size():
		var a: String = root_path + stem_a + "_" + str(maps[index]) + ".jpg"
		var b: String = root_path + stem_b + "_" + str(maps[index]) + ".jpg"
		if not ResourceLoader.exists(a) or not ResourceLoader.exists(b):
			return false
		mat.set_shader_parameter(slots[index] + "_a", load(a))
		mat.set_shader_parameter(slots[index] + "_b", load(b))
	return true

func _boundary(center: Vector3, half: Vector2) -> void:
	_wall(Vector3(center.x + half.x, 50.0, center.z), Vector3(2.0, 100.0, half.y * 2.0))
	_wall(Vector3(center.x - half.x, 50.0, center.z), Vector3(2.0, 100.0, half.y * 2.0))
	_wall(Vector3(center.x, 50.0, center.z + half.y), Vector3(half.x * 2.0, 100.0, 2.0))
	_wall(Vector3(center.x, 50.0, center.z - half.y), Vector3(half.x * 2.0, 100.0, 2.0))

func _wall(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	root.add_child(body)

func _tree_ring(center: Vector3, half: Vector2, count: int, margin_min: float, margin_max: float, y: float, scale_min: float, scale_max: float, tint: Color, opaque: bool = false) -> void:
	if _card_mesh == null:
		_card_mesh = _make_cards()
	if _horizon_mat == null:
		_horizon_mat = _make_horizon_mat()
	var cells: Dictionary = {}
	for i in count:
		var p := _perimeter(center, half, margin_min, margin_max, y)
		var s := rng.randf_range(scale_min, scale_max)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * rng.randf_range(0.75, 1.25), s, s * rng.randf_range(0.75, 1.25)))
		var key := "%d,%d" % [int(floor(p.x / 32.0)), int(floor(p.z / 32.0))]
		if not cells.has(key):
			cells[key] = []
		(cells[key] as Array).append([Transform3D(basis, p), tint * Color(rng.randf_range(0.7, 1.15), rng.randf_range(0.75, 1.1), rng.randf_range(0.65, 1.0))])
	var mat := _opaque_horizon() if opaque else _horizon_mat
	for key in cells.keys():
		var rows: Array = cells[key]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = _card_mesh
		multi.instance_count = rows.size()
		var min_p := Vector3(1e9, 1e9, 1e9)
		var max_p := Vector3(-1e9, -1e9, -1e9)
		for i in rows.size():
			var row: Array = rows[i]
			var xf: Transform3D = row[0]
			multi.set_instance_transform(i, xf)
			multi.set_instance_color(i, row[1])
			min_p = min_p.min(xf.origin)
			max_p = max_p.max(xf.origin)
		min_p -= Vector3(6, 1, 6)
		max_p += Vector3(6, 14, 6)
		multi.custom_aabb = AABB(min_p, max_p - min_p)
		var mesh_inst := MultiMeshInstance3D.new()
		mesh_inst.multimesh = multi
		mesh_inst.material_override = mat
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh_inst.visibility_range_end = 260.0
		mesh_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		root.add_child(mesh_inst)

func _opaque_horizon() -> StandardMaterial3D:
	if _opaque_mat != null:
		return _opaque_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/forest_diff.jpg")
	mat.albedo_color = Color(0.22, 0.34, 0.16)
	mat.roughness = 1.0
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_opaque_mat = mat
	return mat

func _make_horizon_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/leaves.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.42
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _make_cards() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_horizon_card(tool, Vector3(1.1, 0, 0))
	_horizon_card(tool, Vector3(0, 0, 1.1))
	tool.generate_normals()
	return tool.commit()

func _horizon_card(tool: SurfaceTool, right: Vector3) -> void:
	var a := -right
	var b := right
	var c := right + Vector3(0, 6.5, 0)
	var d := -right + Vector3(0, 6.5, 0)
	tool.set_uv(Vector2(0, 1))
	tool.add_vertex(a)
	tool.set_uv(Vector2(1, 1))
	tool.add_vertex(b)
	tool.set_uv(Vector2(1, 0))
	tool.add_vertex(c)
	tool.set_uv(Vector2(0, 1))
	tool.add_vertex(a)
	tool.set_uv(Vector2(1, 0))
	tool.add_vertex(c)
	tool.set_uv(Vector2(0, 0))
	tool.add_vertex(d)

func _perimeter(center: Vector3, half: Vector2, margin_min: float, margin_max: float, y: float) -> Vector3:
	var side := rng.randi() % 4
	var along := rng.randf_range(-0.92, 0.92)
	var margin := rng.randf_range(margin_min, margin_max)
	if side == 0:
		return Vector3(center.x + half.x + margin, y, center.z + along * half.y)
	if side == 1:
		return Vector3(center.x - half.x - margin, y, center.z + along * half.y)
	if side == 2:
		return Vector3(center.x + along * half.x, y, center.z + half.y + margin)
	return Vector3(center.x + along * half.x, y, center.z - half.y - margin)

func _silhouettes(center: Vector3, half: Vector2, ground_y: float, count: int, _mat_name: String, _h_min: float, _h_max: float) -> void:
	var paths: Array[String] = [
		"res://assets/cc0/kenney/low-detail-building-a.glb",
		"res://assets/cc0/kenney/low-detail-building-c.glb",
		"res://assets/cc0/kenney/low-detail-building-e.glb",
		"res://assets/cc0/kenney/low-detail-building-wide-a.glb",
		"res://assets/cc0/kenney/building-h.glb",
		"res://assets/cc0/kenney/building-k.glb",
		"res://assets/cc0/kenney/building-d.glb",
	]
	for i in count:
		var p := _perimeter(center, half, 18.0, 36.0, ground_y)
		var path: String = paths[i % paths.size()]
		var s := rng.randf_range(7.5, 13.5)
		var tall := rng.randf_range(0.9, 1.8)
		cc0.place(path, p, Vector3(0, rng.randf_range(0, 360), 0), Vector3(s, s * tall, s * rng.randf_range(0.85, 1.25)), Vector3.ZERO, false)

func _scatter_decals(center: Vector3, half: Vector2, ground_y: float) -> void:
	var paths := [
		"res://assets/decals/stain.png",
		"res://assets/decals/puddle.png",
		"res://assets/decals/footprints.png",
	]
	for i in 8:
		var p := Vector3(center.x + rng.randf_range(-half.x, half.x) * 0.55, ground_y + 0.07, center.z + rng.randf_range(-half.y, half.y) * 0.55)
		if Vector2(p.x, p.z).length() < 5.0:
			continue
		var span := rng.randf_range(0.8, 2.2)
		decal(paths[i % paths.size()], p, Vector3(span, 0.4, span * rng.randf_range(0.7, 1.3)), Vector3(-90, rng.randf_range(0, 180), 0))

func _reflection(ultra: bool) -> void:
	var old := root.get_node_or_null("UltraProbe")
	if old != null:
		old.free()
	if not ultra:
		return
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	var probe := ReflectionProbe.new()
	probe.name = "UltraProbe"
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 0.85
	probe.max_distance = 70.0
	probe.position = bounds_center + Vector3(0, 6, 0)
	probe.size = Vector3(bounds_half.x * 2.0, 28.0, bounds_half.y * 2.0)
	probe.interior = false
	probe.box_projection = true
	root.add_child(probe)

func _litter(ultra: bool) -> void:
	var old := root.get_node_or_null("UltraLitter")
	if old != null:
		old.free()
	if not ultra:
		return
	var holder := Node3D.new()
	holder.name = "UltraLitter"
	root.add_child(holder)
	var local := RandomNumberGenerator.new()
	local.seed = map_seed + 17
	var mat: Material = mats["gravel"]
	if _ultra_mats.has("gravel"):
		mat = _ultra_mats["gravel"]
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var pebble := SphereMesh.new()
	pebble.radius = 0.035
	pebble.height = 0.05
	pebble.radial_segments = 5
	pebble.rings = 3
	multi.mesh = pebble
	multi.instance_count = 70
	for i in 70:
		var p := Vector3(bounds_center.x + local.randf_range(-bounds_half.x, bounds_half.x) * 0.7, _ground_y + 0.03, bounds_center.z + local.randf_range(-bounds_half.y, bounds_half.y) * 0.7)
		if Vector2(p.x, p.z).length() < 4.0:
			p.x += 6.0
		var s := local.randf_range(0.4, 1.8)
		multi.set_instance_transform(i, Transform3D(Basis(Vector3.UP, local.randf() * TAU).scaled(Vector3(s, local.randf_range(0.35, 0.9), s)), p))
	var mesh_inst := MultiMeshInstance3D.new()
	mesh_inst.multimesh = multi
	mesh_inst.material_override = mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_inst.visibility_range_end = 18.0
	mesh_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	holder.add_child(mesh_inst)
