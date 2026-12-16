extends RefCounted

const FIELD := preload("res://shaders/grass_field.gdshader")
const CELL := 24.0

var _near_mesh: ArrayMesh
var _far_mesh: ArrayMesh
var _mat: ShaderMaterial

func sow(kit) -> void:
	var wind := Node.new()
	wind.set_script(load("res://scripts/wind_field.gd"))
	wind.name = "Wind"
	kit.root.add_child(wind)
	var cfg := _preset()
	if cfg.spacing <= 0.0 or kit.grow_beds.is_empty():
		return
	if _near_mesh == null:
		_near_mesh = _tuft(0.46, 0.72, 2)
		_far_mesh = _tuft(0.78, 0.95, 1)
		_mat = ShaderMaterial.new()
		_mat.shader = FIELD
		_mat.set_shader_parameter("atlas", load("res://assets/textures/grass_atlas.png"))
		_mat.set_shader_parameter("columns", 5.0)
	var local := RandomNumberGenerator.new()
	local.seed = int(kit.map_seed) + 44021
	var center: Vector3 = kit.bounds_center
	var half: Vector2 = kit.bounds_half
	var x0 := center.x - half.x + 0.8
	var x1 := center.x + half.x - 0.8
	var z0 := center.z - half.y + 0.8
	var z1 := center.z + half.y - 0.8
	var chunks: Dictionary = {}
	var step := float(cfg.spacing)
	var x: float = x0 + local.randf() * step
	while x < x1:
		var z: float = z0 + local.randf() * step
		while z < z1:
			var jx: float = x + local.randf_range(-step * 0.42, step * 0.42)
			var jz: float = z + local.randf_range(-step * 0.42, step * 0.42)
			var n := _noise(jx, jz, int(kit.map_seed))
			var shore := _shore(kit, jx, jz)
			if not shore and n < 0.14:
				z += step * local.randf_range(0.85, 1.2)
				continue
			if _blocked(kit, jx, jz):
				z += step * local.randf_range(0.85, 1.2)
				continue
			var gy := _surface(kit, jx, jz)
			if gy < -50.0:
				z += step
				continue
			var kind := _kind(n, shore, jx, jz)
			var dry := clampf((n - 0.45) * 1.4, 0.0, 1.0)
			if kind == 1:
				dry = clampf(dry + 0.45, 0.0, 1.0)
			var h := lerpf(0.55, 1.25, n) * local.randf_range(0.82, 1.18)
			if kind == 1:
				h *= 1.45
			elif kind == 2:
				h *= 0.95
			elif kind == 3:
				h *= 0.62
			elif kind == 4:
				h *= 1.2
			var wide := local.randf_range(0.75, 1.35)
			if kind == 2:
				wide *= 1.35
			var yaw := local.randf() * TAU
			var basis := Basis(Vector3.UP, yaw).scaled(Vector3(wide, h, wide))
			var xf := Transform3D(basis, Vector3(jx, gy, jz))
			var tint := _tint(n, dry, kind, local)
			var custom := Color(float(kind), clampf(n, 0.15, 1.0), local.randf(), dry)
			var key := "%d,%d" % [int(floor(jx / CELL)), int(floor(jz / CELL))]
			if not chunks.has(key):
				chunks[key] = [[], [], [], [], [], []]
			var bucket: Array = chunks[key]
			var far_only: bool = cfg.near < 1.0
			var far_slot: bool = far_only or (absi(hash(Vector3(jx, 0, jz))) % 3 == 0)
			if not far_only:
				(bucket[0] as Array).append(xf)
				(bucket[1] as Array).append(tint)
				(bucket[2] as Array).append(custom)
			if far_slot:
				var far_basis := Basis(Vector3.UP, yaw).scaled(Vector3(wide * 1.7, h * 1.15, wide * 1.7))
				(bucket[3] as Array).append(Transform3D(far_basis, Vector3(jx, gy, jz)))
				(bucket[4] as Array).append(tint)
				(bucket[5] as Array).append(custom)
			z += step * local.randf_range(0.82, 1.22)
		x += step * local.randf_range(0.82, 1.22)
	for key in chunks.keys():
		var bucket: Array = chunks[key]
		_emit(kit, bucket[0], bucket[1], bucket[2], _near_mesh, cfg.near, 0.0, cfg.shadow)
		_emit(kit, bucket[3], bucket[4], bucket[5], _far_mesh, cfg.far, cfg.near * 0.72, false)

func _preset() -> Dictionary:
	var name := Settings.density_preset()
	if name == "low":
		return {"spacing": 4.8, "near": 0.0, "far": 10.0, "shadow": false}
	if name == "high":
		return {"spacing": 0.9, "near": 18.0, "far": 30.0, "shadow": false}
	if name == "ultra":
		return {"spacing": 0.62, "near": 24.0, "far": 42.0, "shadow": true}
	return {"spacing": 2.5, "near": 12.0, "far": 18.0, "shadow": false}

func _emit(kit, xforms: Array, tints: Array, custom: Array, mesh: ArrayMesh, reach: float, begin: float, shadow: bool) -> void:
	if xforms.is_empty() or reach < 1.0:
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = xforms.size()
	var min_p := Vector3(1e9, 1e9, 1e9)
	var max_p := Vector3(-1e9, -1e9, -1e9)
	for i in xforms.size():
		var xf: Transform3D = xforms[i]
		multi.set_instance_transform(i, xf)
		multi.set_instance_color(i, tints[i])
		multi.set_instance_custom_data(i, custom[i])
		min_p = min_p.min(xf.origin)
		max_p = max_p.max(xf.origin)
	min_p -= Vector3(1.5, 0.4, 1.5)
	max_p += Vector3(1.5, 2.4, 1.5)
	multi.custom_aabb = AABB(min_p, max_p - min_p)
	var mesh_inst := MultiMeshInstance3D.new()
	mesh_inst.multimesh = multi
	mesh_inst.material_override = _mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mesh_inst.visibility_range_begin = begin
	mesh_inst.visibility_range_end = reach
	mesh_inst.visibility_range_begin_margin = 3.0
	mesh_inst.visibility_range_end_margin = 4.0
	mesh_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mesh_inst.name = "Grass"
	mesh_inst.set_meta("yard_grass", true)
	kit.root.add_child(mesh_inst)

func _surface(kit, x: float, z: float) -> float:
	var best := -999.0
	var beds: Array = kit.grow_beds
	var tops: Array = kit.grow_tops
	for i in beds.size():
		var row: Vector4 = beds[i]
		if absf(x - row.x) <= row.z and absf(z - row.y) <= row.w:
			var top := float(tops[i])
			if top > best:
				best = top
	return best

func _blocked(kit, x: float, z: float) -> bool:
	var rects: Array = kit.hard_rects
	for rect in rects:
		var row: Vector4 = rect
		if absf(x - row.x) <= row.z and absf(z - row.y) <= row.w:
			return true
	var waters: Array = kit.water_rects
	for rect in waters:
		var row: Vector4 = rect
		if absf(x - row.x) <= row.z + 0.15 and absf(z - row.y) <= row.w + 0.15:
			return true
	return false

func _shore(kit, x: float, z: float) -> bool:
	var waters: Array = kit.water_rects
	for rect in waters:
		var row: Vector4 = rect
		var dx := maxf(absf(x - row.x) - row.z, 0.0)
		var dz := maxf(absf(z - row.y) - row.w, 0.0)
		var outside := sqrt(dx * dx + dz * dz)
		if outside > 0.15 and outside < 4.2:
			return true
	return false

func _kind(n: float, shore: bool, x: float, z: float) -> int:
	if shore and _hash01(x, z) > 0.28:
		return 4
	if n > 0.74:
		return 1
	var h := absi(hash(Vector2(x, z))) % 7
	if h == 0:
		return 3
	if h == 1 or h == 2:
		return 2
	return 0

func _tint(n: float, dry: float, kind: int, local: RandomNumberGenerator) -> Color:
	var g := lerpf(0.78, 1.12, 1.0 - dry * 0.65)
	var r := lerpf(0.72, 1.08, dry) * local.randf_range(0.92, 1.06)
	var b := lerpf(0.55, 0.82, 1.0 - dry)
	if kind == 4:
		g *= 1.05
		b *= 1.15
	if kind == 3:
		r *= local.randf_range(0.9, 1.15)
	return Color(r, g * local.randf_range(0.94, 1.06), b)

func _noise(x: float, z: float, seed_value: int) -> float:
	var x0 := int(floor(x * 0.08))
	var z0 := int(floor(z * 0.08))
	var fx := x * 0.08 - float(x0)
	var fz := z * 0.08 - float(z0)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var a := _hash01(float(x0) + float(seed_value) * 0.01, float(z0))
	var b := _hash01(float(x0 + 1) + float(seed_value) * 0.01, float(z0))
	var c := _hash01(float(x0) + float(seed_value) * 0.01, float(z0 + 1))
	var d := _hash01(float(x0 + 1) + float(seed_value) * 0.01, float(z0 + 1))
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)

func _hash01(x: float, z: float) -> float:
	var n := float(absi(hash(Vector2(x, z))) % 1000) / 999.0
	return n

func _tuft(width: float, height: float, crosses: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in crosses:
		var ang := float(i) * PI / float(crosses)
		var right := Vector3(cos(ang), 0, sin(ang)) * width
		_quad(tool, -right, right, height)
	return tool.commit()

func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, height: float) -> void:
	var c := b + Vector3(0, height, 0)
	var d := a + Vector3(0, height, 0)
	var n := (b - a).cross(Vector3.UP).normalized()
	tool.set_normal(n)
	tool.set_uv(Vector2(0, 1))
	tool.add_vertex(a)
	tool.set_normal(n)
	tool.set_uv(Vector2(1, 1))
	tool.add_vertex(b)
	tool.set_normal(n)
	tool.set_uv(Vector2(1, 0))
	tool.add_vertex(c)
	tool.set_normal(n)
	tool.set_uv(Vector2(0, 1))
	tool.add_vertex(a)
	tool.set_normal(n)
	tool.set_uv(Vector2(1, 0))
	tool.add_vertex(c)
	tool.set_normal(n)
	tool.set_uv(Vector2(0, 0))
	tool.add_vertex(d)
