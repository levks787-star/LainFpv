extends RefCounted

const Q := "res://assets/cc0/quaternius/"
const K := "res://assets/cc0/kenney/"
const TRIPLANAR := preload("res://shaders/triplanar.gdshader")

var kit
var _mesh_cache: Dictionary = {}
var _tri: Dictionary = {}

func _init(owner) -> void:
	kit = owner

func _preset() -> String:
	return str(Settings.get_value("graphics", "preset", "medium"))

func detail() -> float:
	match _preset():
		"low":
			return 0.36
		"high":
			return 0.8
		"ultra":
			return 1.22
		_:
			return 0.5

func _range() -> float:
	match _preset():
		"low":
			return 72.0
		"high":
			return 165.0
		"ultra":
			return 300.0
		_:
			return 100.0

func tree(pos: Vector3, scale: float) -> void:
	var path := _species(_conifers() + _broadleaf(), pos)
	_stand(path, pos, scale * 2.45, 0.17, 2.35)
	kit.tree_points.append(pos + Vector3(0, 1.5 * scale, 0))

func bush(pos: Vector3, scale: float) -> void:
	var path := _species(_bushes(), pos)
	_stand(path, pos, scale * 1.45, 0.0, 0.0)
	kit.tree_points.append(pos + Vector3(0, 0.35 * scale, 0))

func clumps(center: Vector3, area: Vector2, count: int) -> void:
	var n := int(round(float(count) / 16.0 * detail()))
	if n < 3:
		n = 3
	var local := RandomNumberGenerator.new()
	local.seed = int(kit.map_seed) + int(center.x * 10.0) + int(center.z * 17.0) + 19
	var spots: Array[Vector3] = []
	var scales: Array[float] = []
	var yaws: Array[float] = []
	var tints: Array[Color] = []
	for _i in n:
		var p := Vector3(center.x + local.randf_range(-area.x, area.x), center.y, center.z + local.randf_range(-area.y, area.y))
		spots.append(p)
		scales.append(local.randf_range(1.1, 2.2))
		yaws.append(local.randf() * TAU)
		tints.append(_leaf_tint(local))
	_multi(Q + "Grass.glb", spots, yaws, scales, tints, 1.0, false, 26.0)
	if local.randf() < 0.8:
		var ferns: Array[Vector3] = []
		var fy: Array[float] = []
		var fs: Array[float] = []
		var ft: Array[Color] = []
		var extra := maxi(n / 2, 2)
		for _j in extra:
			ferns.append(spots[local.randi() % spots.size()] + Vector3(local.randf_range(-0.8, 0.8), 0, local.randf_range(-0.8, 0.8)))
			fy.append(local.randf() * TAU)
			fs.append(local.randf_range(1.3, 2.4))
			ft.append(_leaf_tint(local))
		_multi(Q + "Plant_1.glb", ferns, fy, fs, ft, 1.15, false, 24.0)

func forest_wall(kind: String, center: Vector3, half: Vector2, ground_y: float) -> void:
	var local := RandomNumberGenerator.new()
	local.seed = int(kit.map_seed) + 88021
	var gap_scale := 1.0
	if kind == "forest":
		gap_scale = 0.4
	elif kind == "bridge":
		gap_scale = 0.72
	var d := detail()
	var hero_gap := 7.4 / d * gap_scale
	var fill_gap := 4.6 / d * gap_scale
	var rows := 1
	if kind == "forest":
		rows = 3 if d >= 0.7 else 2
	elif d >= 0.75:
		rows = 2
	if d >= 1.1:
		rows = 3
	for row in rows:
		var margin_a := 1.6 + float(row) * 3.4
		var margin_b := margin_a + 2.8
		var pts := _walk(center, half, ground_y, hero_gap, margin_a, margin_b, local, float(row) * hero_gap * 0.47)
		var paths: Array[String] = _conifers()
		if row % 2 == 1:
			paths = _broadleaf()
		_scatter_paths(paths, pts, local, 2.15, 3.55, 1.25, 1.85, row == 0 and _preset() == "ultra")
	var fill := _walk(center, half, ground_y, fill_gap, 7.5, 12.5, local, hero_gap * 0.25)
	_scatter_paths(_cheap_trees(), fill, local, 5.2, 8.0, 1.05, 1.45, false)
	var skirts := _walk(center, half, ground_y, fill_gap * 1.35, 1.2, 4.2, local, 0.4)
	_scatter_paths(_bushes(), skirts, local, 1.35, 2.35, 1.2, 1.8, false)

func fence_line(from: Vector3, to: Vector3, posts: int) -> void:
	var dir := to - from
	var length := dir.length()
	if length < 0.2:
		return
	var step := length / float(maxi(posts - 1, 1))
	# Model length runs along local +X. Yaw maps that axis onto the fence line.
	var yaw := rad_to_deg(atan2(-dir.z, dir.x))
	var path := K + "fence_planks.glb"
	if int(kit.map_seed) % 2 == 0:
		path = K + "fence_simple.glb"
	for i in posts:
		var t := float(i) / float(maxi(posts - 1, 1))
		var p := from.lerp(to, t)
		p.y += _local_rng(p).randf_range(-0.03, 0.04)
		var lean := _local_rng(p).randf_range(-2.0, 2.0)
		var holder := place(path, p, Vector3(lean, yaw, lean * 0.25), Vector3(maxf(step, 0.8), 4.1, 3.2), Vector3.ZERO, false)
		if holder != null:
			_seat(holder)
	var block := StaticBody3D.new()
	block.position = (from + to) * 0.5 + Vector3(0, 0.7, 0)
	block.collision_layer = 1
	block.collision_mask = 0
	block.basis = Basis.looking_at(dir.normalized(), Vector3.UP)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.3, 1.4, length)
	shape_node.shape = shape
	block.add_child(shape_node)
	kit.root.add_child(block)

func cover_container(body: Node3D, door: Node3D) -> void:
	var mesh := body.get_child(0) as MeshInstance3D
	if mesh == null or not mesh.has_meta("yard_size"):
		return
	var size: Vector3 = mesh.get_meta("yard_size")
	var which := absi(hash(body.position)) % 3
	var file := "shipping-container-a.glb"
	if which == 1:
		file = "shipping-container-b.glb"
	elif which == 2:
		file = "shipping-container-c.glb"
	hide_meshes(body)
	hide_meshes(door)
	var inst := _spawn(K + file)
	if inst == null:
		mesh.visible = true
		return
	var native := Vector3(0.37, 0.35, 0.82)
	inst.scale = Vector3(size.x / native.x, size.y / native.y, size.z / native.z)
	inst.position = Vector3(0, -size.y * 0.5, 0)
	body.add_child(inst)
	_paint_instance(inst, _tint_of(body.position))

func hide_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).visible = false
	for child in node.get_children():
		hide_meshes(child)

func adopt(body: Node3D, path: String, local_pos: Vector3, scale: Vector3) -> void:
	hide_meshes(body)
	var inst := _spawn(path)
	if inst == null:
		return
	inst.position = local_pos
	inst.scale = scale
	body.add_child(inst)
	_paint_instance(inst, _tint_of(body.position))

func place(path: String, pos: Vector3, rot_deg: Vector3, scale: Vector3, collide: Vector3, shadow: bool) -> Node3D:
	var inst := _spawn(path)
	if inst == null:
		return null
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = rot_deg
	inst.scale = scale
	holder.add_child(inst)
	_paint_instance(inst, _tint_of(pos))
	var reach := maxf(scale.x, maxf(scale.y, scale.z))
	for mesh_inst in holder.find_children("*", "MeshInstance3D", true, false):
		if mesh_inst is MeshInstance3D:
			var geo := mesh_inst as MeshInstance3D
			geo.visibility_range_end = 90.0 if reach < 6.0 else 420.0
			geo.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if not shadow or _preset() == "low":
				geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if reach > 8.0:
				geo.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if collide != Vector3.ZERO:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos + Vector3(0, collide.y * 0.5, 0)
		body.rotation_degrees = Vector3(0, rot_deg.y, 0)
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = collide
		shape_node.shape = shape
		body.add_child(shape_node)
		if collide.y > 1.6 and collide.x * collide.y * collide.z > 10.0:
			var occ := OccluderInstance3D.new()
			var occ_box := BoxOccluder3D.new()
			occ_box.size = collide * 0.92
			occ.occluder = occ_box
			body.add_child(occ)
		kit.hard_footprint(pos, collide, rot_deg.y)
		kit.root.add_child(body)
	kit.root.add_child(holder)
	return holder

func lay_log(pos: Vector3, yaw_deg: float, scale: float) -> void:
	place(Q + "WoodLog.glb", pos, Vector3(0, yaw_deg, 0), Vector3.ONE * scale, Vector3.ZERO, false)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos + Vector3(0, 0.28 * scale, 0)
	body.basis = Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis(Vector3.RIGHT, PI * 0.5)
	var shape_node := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28 * scale
	shape.height = maxf(2.3 * scale, shape.radius * 2.0 + 0.08)
	shape_node.shape = shape
	body.add_child(shape_node)
	kit.root.add_child(body)

func stump(pos: Vector3, yaw_deg: float, scale: float) -> void:
	var path := Q + "TreeStump.glb"
	if absi(hash(pos)) % 2 == 0:
		path = Q + "TreeStump_Moss.glb"
	place(path, pos, Vector3(0, yaw_deg, 0), Vector3.ONE * scale, Vector3.ZERO, false)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos + Vector3(0, 0.28 * scale, 0)
	var shape_node := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42 * scale
	shape.height = maxf(0.7 * scale, shape.radius * 2.0 + 0.05)
	shape_node.shape = shape
	body.add_child(shape_node)
	kit.root.add_child(body)

func rock(pos: Vector3, yaw_deg: float, scale: float) -> void:
	var names: Array[String] = ["Rock_1.glb", "Rock_3.glb", "Rock_4.glb", "Rock_Moss_1.glb", "Rock_Moss_2.glb"]
	var path: String = Q + names[absi(hash(pos)) % names.size()]
	place(path, pos, Vector3(0, yaw_deg, 0), Vector3(scale * 2.4, scale * 1.7, scale * 2.2), Vector3(0.7 * scale, 0.45 * scale, 0.65 * scale), false)

func dress_yard() -> void:
	place(K + "building-a.glb", Vector3(-42, 0, -62), Vector3(0, 18, 0), Vector3(9.5, 8.2, 9.0), Vector3(16, 11, 10), true)
	place(K + "building-d.glb", Vector3(40, 0, -58), Vector3(0, -24, 0), Vector3(8.4, 9.2, 8.4), Vector3(12, 10, 11), true)
	place(K + "building-h.glb", Vector3(-50, 0, -16), Vector3(0, 70, 0), Vector3(11, 12, 11), Vector3(12, 8, 8), true)
	place(K + "water-tower.glb", Vector3(46, 0, -22), Vector3(0, 10, 0), Vector3(5.5, 6.2, 5.5), Vector3(4.2, 12, 4.2), true)
	place(K + "detail-tank.glb", Vector3(7.2, 0.15, -27.5), Vector3(80, 30, 0), Vector3(3.4, 3.4, 3.4), Vector3(2.4, 1.3, 1.6), true)
	place(K + "resource-planks.glb", Vector3(-9.4, 0, -19.5), Vector3(0, 24, 0), Vector3(4.2, 3.6, 4.2), Vector3(1.6, 0.35, 2.4), true)
	place(K + "box-large.glb", Vector3(-8.2, 0.35, -19.2), Vector3(0, 12, 0), Vector3(3.2, 3.2, 3.2), Vector3(0.8, 0.7, 1.5), true)
	place(K + "barrel.glb", Vector3(1.1, 0, -24.6), Vector3(8, 40, 0), Vector3(3.3, 3.3, 3.3), Vector3(0.7, 1.0, 0.7), true)
	place(K + "barrel.glb", Vector3(1.7, 0, -25.4), Vector3(90, 10, 4), Vector3(3.1, 3.1, 3.1), Vector3(0.9, 0.7, 0.7), true)
	kit.prop("concrete_road_barrier_02", Vector3(-12.5, 0, -8.5), Vector3(0, 8, 0), 1.7, Vector3(1.5, 1.0, 0.5))
	kit.prop("concrete_road_barrier_02", Vector3(15.5, 0, -9.2), Vector3(0, 96, 0), 1.55, Vector3(1.5, 1.0, 0.5))
	kit.prop("plastic_crate_01", Vector3(-10.6, 0, -21.4), Vector3(0, 16, 0), 2.2, Vector3(0.35, 0.4, 0.3))
	kit.prop("plastic_crate_02", Vector3(-10.2, 0.7, -21.1), Vector3(0, -8, 0), 2.0, Vector3(0.35, 0.35, 0.3))
	kit.prop("cardboard_box_01", Vector3(11.4, 0, -17.6), Vector3(0, 22, 6), 2.4, Vector3(0.4, 0.45, 0.35))
	kit.prop("cement_bag", Vector3(-5.8, 0, -15.5), Vector3(0, 40, 80), 1.8, Vector3.ZERO)
	kit.prop("cement_bag", Vector3(-5.2, 0.15, -15.9), Vector3(10, 10, 70), 1.6, Vector3.ZERO)
	kit.prop("modular_industrial_pipes_01", Vector3(-14.5, 1.0, -30), Vector3(0, 20, 0), 2.2, Vector3(2.4, 1.2, 0.8))
	kit.prop("modular_industrial_pipes_01", Vector3(18.5, 1.0, -34), Vector3(0, 110, 90), 1.8, Vector3(1.6, 0.8, 1.4))
	kit.prop("modular_electric_cables", Vector3(6.8, 0, -30.5), Vector3(0, 30, 0), 1.6, Vector3(2.2, 0.7, 0.8))
	kit.prop("ladder_sectioned_01", Vector3(12.8, 0, -11.5), Vector3(0, 16, 8), 1.15, Vector3.ZERO)
	kit.prop("hand_truck", Vector3(-7.2, 0, -23.4), Vector3(0, 140, 0), 1.3, Vector3(0.5, 1.2, 0.6))
	kit.prop("trashbag", Vector3(3.8, 0, -6.8), Vector3(0, 20, 10), 1.4, Vector3.ZERO)
	kit.prop("oil_tin", Vector3(-3.6, 0.05, -8.8), Vector3(70, 10, 0), 1.6, Vector3.ZERO)
	kit.prop("spray_paint_bottles", Vector3(9.6, 0.05, -19.8), Vector3(0, 30, 0), 1.8, Vector3.ZERO)
	kit.prop("can_rusted", Vector3(-1.2, 0.08, -14.6), Vector3(0, 0, 80), 1.5, Vector3.ZERO)
	kit.prop("dry_branches_medium_01", Vector3(19, 0, -6), Vector3(0, 40, 0), 1.8, Vector3.ZERO)
	kit.prop("metal_trash_can", Vector3(13.6, 0, -14.8), Vector3(0, 25, 0), 1.15, Vector3(0.45, 0.85, 0.45))
	rock(Vector3(-20, 0, -6.5), 20, 1.6)
	rock(Vector3(22.5, 0, -40), 80, 2.1)
	stump(Vector3(19.5, 0, -18), 15, 1.3)

func dress_forest() -> void:
	rock(Vector3(-9.5, 0, -12), 10, 1.8)
	rock(Vector3(10.2, -0.1, -18), 40, 1.4)
	rock(Vector3(-4.5, -0.2, -28), 70, 2.0)
	stump(Vector3(5.5, 0, -9.5), 25, 1.15)
	stump(Vector3(-6.2, 0, -16), 60, 1.35)
	lay_log(Vector3(-2.2, 0.05, -9.5), 18, 1.35)
	lay_log(Vector3(3.5, 0.02, -15), -70, 1.15)
	lay_log(Vector3(-1.0, -0.05, -26), 28, 1.55)
	kit.prop("fern_02", Vector3(-3.2, 0, -6.4), Vector3(0, 20, 0), 1.7, Vector3.ZERO)
	kit.prop("fern_02", Vector3(2.6, 0, -8.8), Vector3(0, 80, 0), 1.45, Vector3.ZERO)
	kit.prop("fern_02", Vector3(-8.4, 0, -20), Vector3(0, 10, 0), 1.9, Vector3.ZERO)
	kit.prop("fern_02", Vector3(7.2, -0.1, -22), Vector3(0, 140, 0), 1.6, Vector3.ZERO)
	kit.prop("shrub_03", Vector3(-5.5, 0, -3.2), Vector3(0, 30, 0), 3.2, Vector3.ZERO)
	kit.prop("shrub_03", Vector3(6.4, 0, 1.2), Vector3(0, 100, 0), 2.8, Vector3.ZERO)
	kit.prop("tree_stump_01", Vector3(8.8, 0, -13.5), Vector3(0, 15, 0), 1.35, Vector3(1.1, 0.5, 1.0))
	kit.prop("dry_branches_medium_01", Vector3(-3.8, 0, -13.2), Vector3(0, 50, 0), 1.6, Vector3.ZERO)
	kit.prop("trashbag", Vector3(2.2, 0.05, -12.4), Vector3(10, 20, 0), 1.2, Vector3.ZERO)
	kit.prop("plastic_bottle_gallon", Vector3(3.9, 0.05, -11.8), Vector3(80, 0, 10), 1.3, Vector3.ZERO)

func dress_bridge() -> void:
	for i in 8:
		var z := -10.0 - float(i) * 4.0
		# Side girders hang under the deck. Local +X is the long axis; yaw 90 lays it along the span.
		place(K + "metal-panel.glb", Vector3(-2.85, 1.2, z), Vector3(0, 90, 3), Vector3(7.6, 4.2, 2.6), Vector3.ZERO, false)
		place(K + "metal-panel.glb", Vector3(2.85, 1.2, z), Vector3(0, 90, -3), Vector3(7.6, 4.2, 2.6), Vector3.ZERO, false)
		place(K + "metal-panel.glb", Vector3(0, 5.02, z), Vector3(0, 0, 0), Vector3(10.6, 0.36, 2.2), Vector3.ZERO, false)
		place(K + "metal-panel.glb", Vector3(-2.4, 3.72, z), Vector3(0, 0, 16), Vector3(0.42, 3.1, 2.0), Vector3.ZERO, false)
		place(K + "metal-panel.glb", Vector3(2.4, 3.72, z), Vector3(0, 0, -16), Vector3(0.42, 3.1, 2.0), Vector3.ZERO, false)
	for i in 4:
		var z2 := -12.0 - float(i) * 7.0
		var stone := K + "bridge_stone.glb"
		if i % 2 == 0:
			stone = K + "bridge_wood.glb"
		place(stone, Vector3(0, 3.78, z2), Vector3(0, 0, 0), Vector3(6.6, 1.15, 6.8), Vector3.ZERO, false)
		place(K + "bridge_side_stone.glb", Vector3(-3.35, 3.7, z2), Vector3(0, 0, 0), Vector3(2.2, 2.4, 6.4), Vector3.ZERO, false)
		place(K + "bridge_side_wood.glb", Vector3(3.35, 3.7, z2), Vector3(0, 180, 0), Vector3(2.2, 2.4, 6.4), Vector3.ZERO, false)
	kit.prop("concrete_road_barrier_02", Vector3(-2.3, 3.74, -16), Vector3(0, 90, 0), 1.45, Vector3(1.4, 0.9, 0.45))
	kit.prop("concrete_road_barrier_02", Vector3(2.3, 3.74, -30), Vector3(0, 90, 0), 1.35, Vector3(1.4, 0.9, 0.45))
	place(K + "building-k.glb", Vector3(-30, 0, -18), Vector3(0, 12, 0), Vector3(8, 9, 8), Vector3(8, 8, 8), true)
	place(K + "building-a.glb", Vector3(32, 0, -26), Vector3(0, -16, 0), Vector3(8.5, 8, 8.5), Vector3(14, 10, 9), true)
	place(K + "low-detail-building-wide-a.glb", Vector3(-26, 0, 6), Vector3(0, 4, 0), Vector3(10, 9, 10), Vector3(6, 16, 6), true)
	place(K + "chimney-large.glb", Vector3(24, 0, -8), Vector3(0, 0, 0), Vector3(3.2, 7.5, 3.2), Vector3(3.2, 12, 3.2), true)
	kit.prop("wooden_barrels_01", Vector3(-8.5, 0, -14), Vector3(0, 20, 0), 0.85, Vector3(2.2, 0.8, 1.6))
	kit.prop("modular_industrial_pipes_01", Vector3(9.5, 0.8, -12), Vector3(70, 30, 0), 1.7, Vector3(1.8, 0.8, 0.6))
	kit.prop("modular_electric_cables", Vector3(-7.2, 0, -22), Vector3(0, 80, 0), 1.5, Vector3(1.8, 0.6, 0.7))
	kit.prop("trashbag", Vector3(4.6, 0, -10), Vector3(0, 10, 0), 1.3, Vector3.ZERO)
	kit.prop("cardboard_box_01", Vector3(-6.4, 0, -8.5), Vector3(0, 15, 8), 2.0, Vector3(0.4, 0.4, 0.35))
	kit.prop("oil_tin", Vector3(5.2, 0.05, -15), Vector3(80, 0, 10), 1.5, Vector3.ZERO)
	rock(Vector3(-10, -0.05, -20), 30, 1.7)
	rock(Vector3(11, -0.05, -28), 10, 1.5)

func _seat(holder: Node3D) -> void:
	var inst := holder.get_child(0) as Node3D
	if inst == null:
		return
	var box := _content_aabb(inst)
	if box.size == Vector3.ZERO:
		return
	var center := box.get_center()
	inst.position = Vector3(-inst.scale.x * center.x, -inst.scale.y * box.position.y, -inst.scale.z * center.z)

func _content_aabb(root: Node) -> AABB:
	var box := AABB()
	var first := true
	for child in root.get_children():
		var part := _branch_aabb(child, Transform3D.IDENTITY)
		if part.size == Vector3.ZERO:
			continue
		if first:
			box = part
			first = false
		else:
			box = box.merge(part)
	return box

func _branch_aabb(node: Node, parent: Transform3D) -> AABB:
	var xf := parent
	if node is Node3D:
		xf = parent * (node as Node3D).transform
	var box := AABB()
	var first := true
	if node is MeshInstance3D:
		var mesh_inst := node as MeshInstance3D
		if mesh_inst.mesh != null:
			box = xf * mesh_inst.mesh.get_aabb()
			first = false
	for child in node.get_children():
		var part := _branch_aabb(child, xf)
		if part.size == Vector3.ZERO:
			continue
		if first:
			box = part
			first = false
		else:
			box = box.merge(part)
	return box

func _stand(path: String, pos: Vector3, scale: float, trunk_r: float, trunk_h: float) -> void:
	var inst := _spawn(path)
	if inst == null:
		return
	inst.position = pos
	inst.rotation.y = kit.rng.randf() * TAU
	var jitter := 0.92 + float(absi(hash(pos)) % 17) / 100.0
	inst.scale = Vector3(scale * jitter, scale * (0.9 + float(absi(hash(pos.z)) % 13) / 80.0), scale / jitter)
	_paint_instance(inst, _tint_of(pos))
	var shadow_on := _preset() == "high" or _preset() == "ultra"
	for mesh_inst in inst.find_children("*", "MeshInstance3D", true, false):
		if mesh_inst is MeshInstance3D:
			var geo := mesh_inst as MeshInstance3D
			geo.visibility_range_end = 150.0
			geo.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if not shadow_on:
				geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.root.add_child(inst)
	if trunk_r > 0.0:
		var body := StaticBody3D.new()
		body.position = pos
		body.collision_layer = 1
		body.collision_mask = 0
		var shape_node := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = trunk_r * scale * 0.42
		shape.height = maxf(trunk_h * scale * 0.55, shape.radius * 2.0 + 0.05)
		shape_node.shape = shape
		shape_node.position.y = shape.height * 0.45
		body.add_child(shape_node)
		kit.root.add_child(body)

func _scatter_paths(paths: Array[String], points: Array[Vector3], local: RandomNumberGenerator, scale_min: float, scale_max: float, wide_min: float, wide_max: float, do_shadow: bool) -> void:
	var groups: Dictionary = {}
	for p in points:
		var path := paths[local.randi() % paths.size()]
		var yaw := local.randf() * TAU
		var sy := local.randf_range(scale_min, scale_max)
		var wide := local.randf_range(wide_min, wide_max)
		var tilt := local.randf_range(-0.06, 0.06)
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
		basis = basis.scaled(Vector3(sy * wide, sy, sy * local.randf_range(wide_min, wide_max)))
		var tint := _leaf_tint(local)
		var cell := "%d,%d" % [int(floor(p.x / 28.0)), int(floor(p.z / 28.0))]
		var key := str(path) + "@" + cell
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append([Transform3D(basis, p), tint])
	for key in groups.keys():
		var rows: Array = groups[key]
		var path := str(key).split("@")[0]
		var mesh := _wall_mesh(path)
		if mesh == null:
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = mesh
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
		min_p -= Vector3(4, 1, 4)
		max_p += Vector3(4, 16, 4)
		multi.custom_aabb = AABB(min_p, max_p - min_p)
		var mesh_inst := MultiMeshInstance3D.new()
		mesh_inst.multimesh = multi
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if do_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh_inst.visibility_range_end = _range()
		mesh_inst.visibility_range_begin = 0.0
		mesh_inst.visibility_range_end_margin = 12.0
		mesh_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		kit.root.add_child(mesh_inst)

func _multi(path: String, points: Array[Vector3], yaws: Array[float], scales: Array[float], tints: Array[Color], wide: float, do_shadow: bool, reach: float) -> void:
	if points.is_empty() or not ResourceLoader.exists(path):
		return
	var mesh := _wall_mesh(path)
	if mesh == null:
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = points.size()
	for i in points.size():
		var basis := Basis(Vector3.UP, yaws[i]).scaled(Vector3(scales[i] * wide, scales[i], scales[i] * wide))
		multi.set_instance_transform(i, Transform3D(basis, points[i]))
		multi.set_instance_color(i, tints[i])
	var mesh_inst := MultiMeshInstance3D.new()
	mesh_inst.multimesh = multi
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if do_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mesh_inst.visibility_range_end = reach
	mesh_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	kit.root.add_child(mesh_inst)

func _walk(center: Vector3, half: Vector2, ground_y: float, gap: float, margin_min: float, margin_max: float, local: RandomNumberGenerator, phase: float) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var specs: Array = [
		[Vector3(center.x - half.x, 0, center.z - half.y), Vector3(1, 0, 0), half.x * 2.0, Vector3(0, 0, -1)],
		[Vector3(center.x + half.x, 0, center.z - half.y), Vector3(0, 0, 1), half.y * 2.0, Vector3(1, 0, 0)],
		[Vector3(center.x + half.x, 0, center.z + half.y), Vector3(-1, 0, 0), half.x * 2.0, Vector3(0, 0, 1)],
		[Vector3(center.x - half.x, 0, center.z + half.y), Vector3(0, 0, -1), half.y * 2.0, Vector3(-1, 0, 0)],
	]
	for spec in specs:
		var row: Array = spec
		var start := row[0] as Vector3
		var dir := row[1] as Vector3
		var length := float(row[2])
		var outward := row[3] as Vector3
		var t := phase + local.randf_range(0.0, gap * 0.45)
		while t < length:
			var along := t + local.randf_range(-gap * 0.16, gap * 0.16)
			var margin := local.randf_range(margin_min, margin_max)
			var p := start + dir * along + outward * margin
			p.y = ground_y
			pts.append(p)
			t += gap * local.randf_range(0.7, 1.32)
	return pts

func _wall_mesh(path: String) -> Mesh:
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var scene := (load(path) as PackedScene).instantiate()
	var parts: Array = []
	_collect_meshes(scene, Transform3D.IDENTITY, parts)
	if parts.is_empty():
		scene.free()
		return null
	var mesh := ArrayMesh.new()
	for part in parts:
		var row: Array = part
		var src: Mesh = row[0]
		var xf: Transform3D = row[1]
		for s in src.get_surface_count():
			var arrays: Array = src.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var baked := PackedVector3Array()
			baked.resize(verts.size())
			for i in verts.size():
				baked[i] = xf * verts[i]
			arrays[Mesh.ARRAY_VERTEX] = baked
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			if norms.size() == verts.size():
				var baked_n := PackedVector3Array()
				baked_n.resize(norms.size())
				var basis := xf.basis
				for i in norms.size():
					baked_n[i] = (basis * norms[i]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = baked_n
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, _shared_style(src.surface_get_material(s)))
	scene.free()
	_mesh_cache[path] = mesh
	return mesh

func _collect_meshes(node: Node, parent: Transform3D, parts: Array) -> void:
	var xf := parent
	if node is Node3D:
		xf = parent * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_inst := node as MeshInstance3D
		if mesh_inst.mesh != null:
			parts.append([mesh_inst.mesh, xf])
	for child in node.get_children():
		_collect_meshes(child, xf, parts)

func _shared_style(current: Material) -> Material:
	if current is StandardMaterial3D:
		var standard := current as StandardMaterial3D
		if standard.albedo_texture != null:
			var dup := standard.duplicate() as StandardMaterial3D
			dup.vertex_color_use_as_albedo = true
			return dup
	return _tri_mat(_kind(current), Color(1, 1, 1))

func _paint_instance(node: Node, tint: Color) -> void:
	if node is MeshInstance3D:
		var mesh_inst := node as MeshInstance3D
		if mesh_inst.mesh != null:
			for s in mesh_inst.mesh.get_surface_count():
				var current: Material = mesh_inst.get_surface_override_material(s)
				if current == null:
					current = mesh_inst.mesh.surface_get_material(s)
				mesh_inst.set_surface_override_material(s, _instance_style(current, tint))
	for child in node.get_children():
		_paint_instance(child, tint)

func _instance_style(current: Material, tint: Color) -> Material:
	if current is StandardMaterial3D:
		var standard := current as StandardMaterial3D
		if standard.albedo_texture != null:
			var dup := standard.duplicate() as StandardMaterial3D
			dup.vertex_color_use_as_albedo = true
			dup.albedo_color = tint
			return dup
	var mat := _tri_mat(_kind(current), tint)
	return mat

func _kind(current: Material) -> String:
	var name := ""
	if current != null:
		name = current.resource_name.to_lower()
	if name.contains("leaf") or name.contains("green") or name.contains("berry") or name.contains("flower") or name.contains("cyan") or name.contains("yellow") or name.contains("pink"):
		return "leaf"
	if name.contains("rock") or name.contains("stone") or name.contains("dirt"):
		return "rock"
	if name.contains("white") or name.contains("plaster"):
		return "birch"
	if name.contains("black"):
		return "dark"
	return "bark"

func _tri_mat(kind: String, tint: Color) -> ShaderMaterial:
	var key := kind + "#%.2f,%.2f,%.2f" % [tint.r, tint.g, tint.b]
	if _tri.has(key):
		return _tri[key]
	var mat := ShaderMaterial.new()
	mat.shader = TRIPLANAR
	var tex := "res://assets/textures/wood_diff.jpg"
	var uv := 0.55
	var rough := 0.9
	if kind == "leaf":
		tex = "res://assets/textures/forest_diff.jpg"
		uv = 1.4
		rough = 0.82
	elif kind == "rock":
		tex = "res://assets/textures/gravel_diff.jpg"
		uv = 0.7
		rough = 0.94
	elif kind == "birch":
		tex = "res://assets/textures/plaster_diff.jpg"
		uv = 0.9
		rough = 0.72
	elif kind == "dark":
		tex = "res://assets/textures/wood_diff.jpg"
		uv = 1.1
		rough = 0.95
	var dye := Color(0.42, 0.28, 0.16)
	var dye_mix := 0.55
	if kind == "leaf":
		dye = Color(0.16, 0.34, 0.1)
		dye_mix = 0.78
	elif kind == "birch":
		dye = Color(0.82, 0.8, 0.72)
		dye_mix = 0.35
	elif kind == "rock":
		dye = Color(0.45, 0.42, 0.38)
		dye_mix = 0.25
	elif kind == "dark":
		dye = Color(0.12, 0.1, 0.08)
		dye_mix = 0.7
	mat.set_shader_parameter("albedo", load(tex))
	mat.set_shader_parameter("uv_scale", uv)
	mat.set_shader_parameter("rough", rough)
	mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("dye", Vector3(dye.r, dye.g, dye.b))
	mat.set_shader_parameter("dye_mix", dye_mix)
	mat.set_shader_parameter("sway", 0.55 if kind == "leaf" else 0.0)
	_tri[key] = mat
	return mat

func _conifers() -> Array[String]:
	return [
		Q + "PineTree_1.glb", Q + "PineTree_2.glb", Q + "PineTree_3.glb",
		Q + "PineTree_4.glb", Q + "PineTree_5.glb",
	]

func _broadleaf() -> Array[String]:
	return [
		Q + "BirchTree_1.glb", Q + "BirchTree_2.glb", Q + "BirchTree_3.glb",
		Q + "BirchTree_4.glb", Q + "BirchTree_5.glb",
		Q + "Willow_1.glb", Q + "Willow_2.glb",
		Q + "CommonTree_1.glb", Q + "CommonTree_2.glb", Q + "CommonTree_3.glb",
		Q + "BirchTree_Dead_1.glb", Q + "CommonTree_Dead_1.glb",
	]

func _cheap_trees() -> Array[String]:
	return [
		K + "tree_pineTallA.glb", K + "tree_pineTallC.glb", K + "tree_pineDefaultA.glb",
		K + "tree_pineRoundA.glb", K + "tree_oak.glb", K + "tree_default.glb", K + "tree_tall.glb",
	]

func _bushes() -> Array[String]:
	return [
		Q + "Bush_1.glb", Q + "Bush_2.glb", Q + "BushBerries_1.glb",
		Q + "Plant_2.glb", Q + "Plant_3.glb", Q + "Plant_5.glb",
		K + "plant_bush.glb", K + "plant_bushLarge.glb", K + "plant_bushDetailed.glb",
	]

func _species(paths: Array[String], pos: Vector3) -> String:
	return paths[absi(hash(pos + Vector3(kit.map_seed, 3, 9))) % paths.size()]

func _leaf_tint(local: RandomNumberGenerator) -> Color:
	return Color(local.randf_range(0.72, 0.98), local.randf_range(0.86, 1.12), local.randf_range(0.64, 0.88))

func _tint_of(pos: Vector3) -> Color:
	var local := _local_rng(pos)
	return Color(local.randf_range(0.82, 1.06), local.randf_range(0.84, 1.05), local.randf_range(0.78, 1.0))

func _local_rng(pos: Vector3) -> RandomNumberGenerator:
	var local := RandomNumberGenerator.new()
	local.seed = int(kit.map_seed) + absi(hash(pos))
	return local

func _spawn(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	return (load(path) as PackedScene).instantiate() as Node3D
