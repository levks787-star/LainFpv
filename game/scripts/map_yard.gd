extends Node3D

var hum_points: Array[Vector3] = []
var tree_points: Array[Vector3] = []
var creak_points: Array[Vector3] = []
var walls: Array = []
var kit: MapKit

func _ready() -> void:
	add_to_group("map")
	kit = MapKit.new(self, 4102)
	_fill(kit)
	hum_points = kit.hum_points
	tree_points = kit.tree_points
	creak_points = kit.creak_points
	walls = kit.walls
	apply_look(Settings.density_preset() == "ultra")
	preload("res://scripts/render_policy.gd").refresh(self)

func apply_look(ultra: bool) -> void:
	if kit != null:
		kit.apply_look(ultra)

func _fill(kit: MapKit) -> void:
	kit.mood("res://assets/hdri/overcast_soil_puresky.hdr", Vector3(-42, -35, 0), Color(1.0, 0.93, 0.82), 1.15, Color(0.62, 0.64, 0.66), 0.85)
	var dirt := Vector4(0.5, 0.12, 0.05, 0.2)
	kit.ground(Vector3(0, -0.5, -24), Vector3(180, 1, 200), "gravel", dirt, 0.48)
	kit.box(Vector3(7, 0.02, -8), Vector3(5.5, 0.04, 28), "asphalt", false, Vector3(0.4, 2, 0), Vector4(0.45, 0.0, 0.0, 0.85), Vector3(0.9, 0.88, 0.84), 0.32, false, false)
	kit.decal("res://assets/decals/stain.png", Vector3(6.2, 0.08, -4.5), Vector3(1.4, 0.4, 1.4), Vector3(-90, 12, 0))
	kit.decal("res://assets/decals/puddle.png", Vector3(8.1, 0.08, -11), Vector3(1.8, 0.5, 1.6), Vector3(-90, 0, 0))
	kit.decal("res://assets/decals/footprints.png", Vector3(2.4, 0.06, -5.2), Vector3(1.2, 0.4, 1.6), Vector3(-90, 18, 0))
	_frame(kit)
	_hall(kit)
	_crane(kit)
	_chimney(kit)
	kit.container(Vector3(3.2, 0, -13.5), 8, Vector3(0.45, 0.62, 0.55), 6.2)
	kit.container(Vector3(9.4, 0, -15.2), -6, Vector3(0.72, 0.38, 0.22), 5.4)
	kit.container(Vector3(-6.5, 0, -12.0), 20, Vector3(0.55, 0.5, 0.32), 4.2)
	kit.excavator(Vector3(5.5, 0, -8.5), 150)
	_scaffold(kit)
	_gates(kit)
	kit.fence(Vector3(-22, 0, -2), Vector3(-22, 0, -36), 16)
	kit.fence(Vector3(18, 0, -6), Vector3(24, 0, -30), 10)
	kit.pipe(Vector3(-2.5, 0.35, -11), 4.5, 0.28, Vector3(1, 0.05, 0.2), "blocks")
	kit.pipe(Vector3(1.5, 0.55, -18), 6.0, 0.18, Vector3(0.2, 0.1, -1), "rust")
	kit.ring(Vector3(-4.2, 0.7, -9.5), 0.85, 0.62, Vector3(78, 10, 4))
	kit.ring(Vector3(12.5, 0.55, -10), 0.6, 0.4, Vector3(90, 0, 12))
	kit.box(Vector3(-3.4, 0.35, -10.2), Vector3(0.8, 0.7, 1.1), "blocks", true, kit.jitter(Vector3.ZERO, 2.0), Vector4(0.6, 0.2, 0.05, 0.1), Vector3(0.9, 0.88, 0.84), 0.6)
	kit.box(Vector3(2.2, 0.25, -9.4), Vector3(0.6, 0.5, 0.6), "concrete", true, kit.jitter(Vector3(0, 20, 0), 3.0), Vector4(0.7, 0.15, 0.0, 0.2), Vector3.ONE, 0.7)
	kit.prop("Barrel_01", Vector3(4.6, 0, -20.5), Vector3(0, 20, 0), 1.0, Vector3(0.6, 0.9, 0.6))
	kit.prop("barrel_03", Vector3(5.4, 0, -21.2), Vector3(4, 80, 0), 1.0, Vector3(0.7, 0.95, 0.7))
	kit.prop("wooden_crate_01", Vector3(8.2, 0.2, -22), Vector3(0, 15, 8), 1.6, Vector3(0.9, 0.4, 0.5))
	kit.prop("wooden_ladder", Vector3(11.2, 0, -24.5), Vector3(0, 30, 70), 1.3, Vector3.ZERO)
	kit.prop("handsaw_wood", Vector3(-8.2, 3.25, -17.2), Vector3(80, 10, 20), 1.4, Vector3.ZERO)
	kit.prop("adjustable_wrench", Vector3(-7.4, 3.22, -16.6), Vector3(70, 40, 0), 1.8, Vector3.ZERO)
	kit.prop("planter_pot_clay", Vector3(14.6, 0, -27.2), Vector3(0, 10, 0), 1.8, Vector3(0.4, 0.3, 0.4))
	kit.prop("planter_pot_clay", Vector3(15.3, 0, -26.6), Vector3(8, 40, 0), 1.5, Vector3.ZERO)
	kit.prop("wooden_bucket_01", Vector3(2.8, 0.15, -19.5), Vector3(0, 0, 70), 1.2, Vector3.ZERO)
	kit.prop("plastic_monobloc_chair_01", Vector3(13.5, 0, -30), Vector3(0, 200, 0), 1.0, Vector3(0.6, 0.9, 0.6))
	kit.prop("painted_wooden_bench", Vector3(-16, 0, -8), Vector3(0, 70, 0), 1.0, Vector3(1.2, 0.9, 0.6))
	kit.prop("industrial_pipe_lamp", Vector3(8.4, 0.55, -21.6), Vector3(0, 40, 0), 1.0, Vector3.ZERO)
	kit.prop("moon_rock_02", Vector3(16.5, 0, -12), Vector3(0, 10, 0), 4.5, Vector3(1.1, 0.8, 1.1))
	kit.can(Vector3(-2.4, 0.12, -6.4), 0.05, 0.12, 0.08, Color(0.7, 0.16, 0.12))
	kit.can(Vector3(-2.05, 0.12, -6.7), 0.045, 0.11, 0.06, Color(0.75, 0.76, 0.78))
	kit.can(Vector3(-1.7, 0.16, -6.3), 0.035, 0.2, 0.05, Color(0.25, 0.45, 0.28))
	kit.pebbles(Vector3(6.2, 0, -26), 3.5, 80)
	kit.pebbles(Vector3(-10, 0, -14), 2.2, 40)
	kit.grass_patch(Vector3(-16, 0, -6), Vector2(6, 4), 180)
	kit.grass_patch(Vector3(20, 0, -8), Vector2(5, 6), 160)
	kit.grass_patch(Vector3(0, 0, 8), Vector2(8, 3), 120)
	kit.tree(Vector3(-26, 0, -8), 1.15)
	kit.tree(Vector3(26, 0, -14), 0.9)
	kit.tree(Vector3(24, 0, -36), 1.3)
	kit.bush(Vector3(-8, 0, 3), 1.4)
	kit.bush(Vector3(14, 0, 2), 1.1)
	kit.cable(Vector3(-18, 21.5, -26), Vector3(8, 7.2, -30), 1.6)
	kit.cable(Vector3(4, 6.5, -27), Vector3(12, 4.2, -24), 0.45)
	kit.creak_points.append(Vector3(-18, 12, -26))
	kit.creak_points.append(Vector3(8, 5, -30))
	kit.creak_points.append(Vector3(22, 10, -40))
	kit.cc0.dress_yard()
	_factory(kit)
	_site_lights(kit)
	kit.edge("yard", Vector3(0.0, 0.0, -24.0), Vector2(76.0, 88.0), 0.0)

func _factory(kit: MapKit) -> void:
	var foot := Vector3(38, 0, 22)
	kit.hard_footprint(foot, Vector3(16, 1, 16), 0.0)
	var plinth := kit.tapered(foot, 0.85, 6.4, 5.6, "concrete", Vector4(0.58, 0.18, 0.08, 0.12), Vector3(0.74, 0.72, 0.68), 0.22, true)
	plinth.add_to_group("chimney")
	var wear := Vector4(0.68, 0.4, 0.14, 0.16)
	var tint := Vector3(0.8, 0.6, 0.5)
	var lower := kit.tapered(foot + Vector3(0, 0.8, 0), 46.0, 3.25, 2.3, "brick", wear, tint, 0.15, true)
	lower.add_to_group("chimney")
	var upper := kit.tapered(foot + Vector3(0, 46.8, 0), 26.0, 2.3, 1.55, "brick", wear, tint * 0.9, 0.15, true)
	upper.add_to_group("chimney")
	kit.tapered(foot + Vector3(0, 64.2, 0), 9.4, 2.02, 1.68, "brick", Vector4(0.88, 0.12, 0.62, 0.45), Vector3(0.2, 0.18, 0.16), 0.18, false)
	kit.tapered(foot + Vector3(0, 72.8, 0), 0.7, 1.9, 1.72, "blocks", Vector4(0.5, 0.08, 0.35, 0.1), Vector3(0.28, 0.26, 0.24), 0.35, false)
	_ladder(kit)
	_deck(kit, 26.0)
	_deck(kit, 50.0)
	kit.night_lamp(foot + Vector3(0, 74.2, 0), 4.8, Color(1.0, 0.1, 0.06), "beacon", false)
	kit.night_lamp(Vector3(64, 0, 48), 3.3, Color(1.0, 0.72, 0.38), "pole", false)
	kit.night_lamp(Vector3(38, 0, 58), 3.2, Color(1.0, 0.74, 0.4), "pole", false)
	kit.night_lamp(Vector3(12, 0, 48), 3.1, Color(1.0, 0.7, 0.36), "pole", false)
	kit.night_lamp(Vector3(2, 0, 24), 2.8, Color(1.0, 0.75, 0.42), "pole", false)
	kit.night_lamp(Vector3(14, 0, -4), 2.6, Color(1.0, 0.73, 0.4), "pole", false)
	kit.night_lamp(Vector3(66, 0, -6), 2.5, Color(1.0, 0.76, 0.44), "pole", false)
	kit.night_lamp(Vector3(18.45, 3.3, -28), 2.4, Color(1.0, 0.78, 0.48), "wall", false)
	kit.night_lamp(Vector3(18.45, 3.3, -38), 2.3, Color(1.0, 0.8, 0.5), "wall", false)
	kit.night_lamp(Vector3(1.55, 3.2, -30), 2.2, Color(1.0, 0.74, 0.42), "wall", false)

func _stack_radius(y: float) -> float:
	if y <= 46.8:
		return lerpf(3.25, 2.3, clampf((y - 0.8) / 46.0, 0.0, 1.0))
	return lerpf(2.3, 1.55, clampf((y - 46.8) / 26.0, 0.0, 1.0))

func _ladder(kit: MapKit) -> void:
	var count := 80
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	var rung := BoxMesh.new()
	rung.size = Vector3(0.055, 0.032, 0.48)
	multi.mesh = rung
	multi.instance_count = count
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = multi
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.34, 0.33, 0.31)
	mat.metallic = 0.72
	mat.roughness = 0.42
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var y0 := 1.2
	var y1 := 71.0
	for i in count:
		var y := y0 + float(i) * (y1 - y0) / float(count - 1)
		var x := 38.0 + _stack_radius(y) + 0.1
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, y, 22.0)))
	kit.root.add_child(inst)
	_rail(kit, y0, y1, 0.22)
	_rail(kit, y0, y1, -0.22)

func _rail(kit: MapKit, y0: float, y1: float, z_off: float) -> void:
	var x0 := 38.0 + _stack_radius(y0) + 0.14
	var x1 := 38.0 + _stack_radius(y1) + 0.14
	var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 22.0 + z_off)
	var dx := x1 - x0
	var dy := y1 - y0
	var length := sqrt(dx * dx + dy * dy)
	var ang := rad_to_deg(atan2(-dx, dy))
	kit.box(mid, Vector3(0.04, length, 0.04), "iron", true, Vector3(0, 0, ang), Vector4(0.4, 0.0, 0.6, 0.0), Vector3(0.4, 0.38, 0.36), 1.4, true, false)

func _deck(kit: MapKit, y: float) -> void:
	var radius := _stack_radius(y)
	for i in 8:
		if i == 0:
			continue
		var angle := TAU * float(i) / 8.0
		var mid_r := radius + 0.78
		var center := Vector3(38.0 + cos(angle) * mid_r, y, 22.0 + sin(angle) * mid_r)
		var yaw := rad_to_deg(-angle)
		kit.box(center, Vector3(1.2, 0.1, 1.45), "iron", true, Vector3(0, yaw, 0), Vector4(0.42, 0.0, 0.5, 0.0), Vector3(0.48, 0.46, 0.44), 0.65, true, false)
		var lip := Vector3(38.0 + cos(angle) * (radius + 1.28), y + 0.7, 22.0 + sin(angle) * (radius + 1.28))
		kit.box(lip, Vector3(0.05, 0.06, 1.25), "iron", false, Vector3(0, yaw, 0), Vector4(0.35, 0.0, 0.55, 0.0), Vector3(0.62, 0.48, 0.32), 1.0, false, false)

func _site_lights(kit: MapKit) -> void:
	kit.night_lamp(Vector3(-18, 21.4, -32), 6.2, Color(1.0, 0.84, 0.58), "flood", true)
	kit.night_lamp(Vector3(12.5, 7.55, -27), 5.4, Color(1.0, 0.9, 0.7), "flood", true)
	kit.night_lamp(Vector3(-30, 0, -18), 4.4, Color(1.0, 0.8, 0.52), "mast", false)
	kit.night_lamp(Vector3(20, 0, -48), 3.8, Color(1.0, 0.78, 0.48), "mast", false)

func _frame(kit: MapKit) -> void:
	for ix in 4:
		for iz in 4:
			var x := -14.0 + float(ix) * 3.6
			var z := -16.0 - float(iz) * 3.8
			kit.column(Vector3(x, 0, z), 9.4, 0.28)
			if (ix + iz) % 3 == 0:
				continue
			var y := 3.15 if iz % 2 == 0 else 6.35
			var slab := Vector3(x + 1.7, y, z - 1.8)
			kit.box(slab, Vector3(3.3, 0.22, 3.4), "concrete", true, kit.jitter(Vector3.ZERO, 0.8), Vector4(0.62, 0.28, 0.04, 0.12), Vector3(rng_tint(ix), 0.95, 0.9), 0.42)

func rng_tint(i: int) -> float:
	return 0.82 + float(i % 3) * 0.08

func _hall(kit: MapKit) -> void:
	var origin := Vector3(10, 0, -32)
	var dirty := Vector4(0.62, 0.24, 0.07, 0.2)
	kit.box(origin + Vector3(0, 0.12, 0), Vector3(16.4, 0.24, 22.4), "concrete", true, Vector3(0.4, 1.2, -0.25), dirty, Vector3(0.9, 0.87, 0.82), 0.28)
	_side_wall(kit, origin, -8.0, "plaster", Vector4(0.74, 0.32, 0.06, 0.04), Vector3(0.8, 0.76, 0.68))
	_side_wall(kit, origin, 8.0, "brick", Vector4(0.5, 0.24, 0.12, 0.0), Vector3(0.86, 0.76, 0.68))
	_back_wall(kit, origin)
	kit.box(origin + Vector3(-3.2, 7.25, -1.5), Vector3(7.2, 0.16, 11), "iron", true, Vector3(1.4, 0, 0.4), Vector4(0.35, 0.0, 0.72, 0.2), Vector3(0.68, 0.66, 0.62), 0.45)
	kit.box(origin + Vector3(3.6, 7.15, -6), Vector3(5.4, 0.14, 7), "iron", true, Vector3(-0.8, 2, 0), Vector4(0.4, 0.0, 0.8, 0.1), Vector3(0.55, 0.52, 0.48), 0.5)
	for i in 5:
		var z := -8.0 + float(i) * 3.6
		kit.box(origin + Vector3(0, 6.55, z), Vector3(15.2, 0.16, 0.16), "rust", false, Vector3(0, 0, rng_tilt(i)), Vector4(0.22, 0.0, 0.85, 0.0), Vector3(0.78, 0.68, 0.58), 0.8, false, false)
		kit.box(origin + Vector3(-6.2, 4.3, z), Vector3(0.14, 4.2, 0.14), "rust", false, Vector3(0, 0, 10), Vector4(0.2, 0.0, 0.6, 0.0), Vector3.ONE, 1.0, false, false)
		kit.box(origin + Vector3(6.2, 4.3, z), Vector3(0.14, 4.2, 0.14), "rust", false, Vector3(0, 0, -9), Vector4(0.2, 0.0, 0.6, 0.0), Vector3.ONE, 1.0, false, false)
	kit.poster("res://assets/decals/poster_keep.png", origin + Vector3(-8.28, 1.25, 4.2), Vector3(0, -90, -5), Vector2(0.72, 0.98))
	kit.poster("res://assets/decals/poster_rent.png", origin + Vector3(8.28, 1.35, -2.4), Vector3(2, 90, 6), Vector2(0.8, 1.05))
	kit.poster("res://assets/decals/poster_lost.png", origin + Vector3(-3.2, 2.3, -11.28), Vector3(0, 180, 4), Vector2(0.55, 0.72))
	kit.loose_paper(origin + Vector3(2.4, 0.32, 6.5), Vector3(-68, 18, 8))
	kit.sheet(origin + Vector3(-8.15, 4.15, -6.6), Vector2(0.85, 2.3), Vector3(90, -90, 0), Color(0.55, 0.5, 0.4), Color(0.3, 0.24, 0.16))
	kit.cobweb(origin + Vector3(-6.6, 5.6, -8.6), Vector3(0, 30, 0))
	kit.drip(origin + Vector3(-1.4, 7.05, 1.8))
	kit.shaft(origin + Vector3(1.8, 0.4, -2.5), 6.4)
	kit.decal("res://assets/decals/footprints.png", origin + Vector3(0.8, 0.3, 9.2), Vector3(1.3, 0.35, 1.8), Vector3(-90, 12, 0))
	kit.lamp(origin + Vector3(-2.2, 6.5, -1.5), 0.9, Color(1.0, 0.8, 0.52), true)
	kit.lamp(origin + Vector3(3.4, 6.35, -7.5), 0.32, Color(0.82, 0.88, 1.0), true)
	kit.lamp(origin + Vector3(6.8, 0.45, 7.4), 0.22, Color(1.0, 0.68, 0.38), false)
	var gap := OmniLight3D.new()
	gap.position = origin + Vector3(0.8, 0.35, -10.2)
	gap.light_color = Color(1.0, 0.7, 0.38)
	gap.light_energy = 0.5
	gap.omni_range = 2.4
	gap.shadow_enabled = false
	add_child(gap)

func rng_tilt(i: int) -> float:
	return float((i * 5) % 4) - 1.5

func _side_wall(kit: MapKit, origin: Vector3, x: float, mat_name: String, wear: Vector4, tint: Vector3) -> void:
	var face := -1.0 if x < 0.0 else 1.0
	kit.box(origin + Vector3(x, 1.05, 0), Vector3(0.32, 2.1, 22), mat_name, true, Vector3(0, 0, 0.35 * face), wear, tint, 0.42)
	kit.box(origin + Vector3(x, 6.55, 0), Vector3(0.3, 1.3, 22), mat_name, true, Vector3(0.2, 0, -0.25 * face), wear, tint * 0.94, 0.4)
	var piers: Array[float] = [-9.0, -3.0, 3.0, 9.0]
	for z in piers:
		kit.box(origin + Vector3(x, 4.15, z), Vector3(0.36, 4.1, 0.72), mat_name, true, Vector3.ZERO, wear, tint, 0.5)
	var openings: Array[float] = [-6.0, 0.0, 6.0]
	for i in openings.size():
		var z: float = openings[i]
		var broken := 0.25
		var ajar := 0.0
		if i == 1:
			broken = 0.95
		if i == 0:
			ajar = 18.0
		var yaw := -90.0 if face < 0.0 else 90.0
		kit.window(origin + Vector3(x + face * 0.22, 4.15, z), Vector2(4.3, 3.15), Vector3(0, yaw, 0), 0.4 + float(i) * 0.18, broken, ajar)

func _back_wall(kit: MapKit, origin: Vector3) -> void:
	var wear := Vector4(0.55, 0.2, 0.08, 0.05)
	var tint := Vector3(0.88, 0.84, 0.78)
	var z := -11.0
	kit.box(origin + Vector3(-4.6, 3.6, z), Vector3(6.8, 7.2, 0.32), "blocks", true, Vector3(0.3, 0, 0), wear, tint, 0.36)
	kit.box(origin + Vector3(5.4, 4.7, z), Vector3(5.2, 5.0, 0.32), "blocks", true, Vector3(-0.4, 0, 0), wear, tint * 0.95, 0.36)
	kit.box(origin + Vector3(1.15, 6.15, z), Vector3(3.2, 2.1, 0.34), "concrete", true, Vector3.ZERO, wear, tint, 0.4)
	kit.window(origin + Vector3(-4.2, 4.4, z - 0.24), Vector2(2.4, 1.6), Vector3(0, 180, 0), 0.7, 1.0, 0.0)

func _crane(kit: MapKit) -> void:
	var base := Vector3(-18, 0, -26)
	kit.box(base + Vector3(0, 11, 0), Vector3(0.9, 22, 0.9), "paintmetal", true, Vector3(0.4, 0, -0.3), Vector4(0.25, 0.0, 0.8, 0.0), Vector3(0.95, 0.72, 0.18), 0.25)
	kit.box(base + Vector3(0, 22.2, -6), Vector3(0.45, 0.35, 16), "paintmetal", true, Vector3.ZERO, Vector4(0.3, 0.0, 0.65, 0.0), Vector3(0.9, 0.7, 0.2), 0.3)
	kit.box(base + Vector3(0, 21.4, 3.2), Vector3(0.8, 0.5, 2.2), "blocks", true, Vector3.ZERO, Vector4(0.4, 0.0, 0.3, 0.0), Vector3(0.4, 0.4, 0.42), 0.4)
	kit.cable(base + Vector3(0, 22, -10), base + Vector3(0.2, 1.2, -10), 0.15)
	kit.creak_points.append(base + Vector3(0, 16, 0))

func _chimney(kit: MapKit) -> void:
	var pos := Vector3(22, 0, -42)
	var stack := kit.pipe(pos + Vector3(0, 6, 0), 12.0, 1.15, Vector3.UP, "brick", Vector4(0.45, 0.4, 0.08, 0.0))
	var cap := kit.pipe(pos + Vector3(0, 12.4, 0), 1.2, 1.35, Vector3.UP, "blocks", Vector4(0.55, 0.3, 0.12, 0.0))
	kit.cc0.adopt(stack, "res://assets/cc0/kenney/chimney-large.glb", Vector3(0, -6.0, 0), Vector3(2.3, 7.1, 2.3))
	kit.cc0.hide_meshes(cap)
	kit.box(pos + Vector3(0.2, 4, 1.2), Vector3(0.15, 3.5, 0.08), "rust", false, Vector3(0, 8, 0), Vector4(0.2, 0.0, 0.9, 0.0), Vector3(0.45, 0.28, 0.16), 1.0, false, false)

func _gates(kit: MapKit) -> void:
	var paint := Vector4(0.2, 0.0, 0.35, 0.0)
	var tint := Vector3(0.86, 0.42, 0.16)
	kit.box(Vector3(-4.2, 1.25, -3.6), Vector3(0.1, 2.5, 0.1), "paintmetal", true, Vector3(0.4, 0, 0), paint, tint, 1.2)
	kit.box(Vector3(-1.5, 1.25, -3.6), Vector3(0.1, 2.5, 0.1), "paintmetal", true, Vector3(-0.3, 0, 0), paint, tint, 1.2)
	kit.box(Vector3(-2.85, 2.45, -3.6), Vector3(2.9, 0.08, 0.08), "paintmetal", true, Vector3(0, 0, 0.6), paint, tint, 1.0)
	kit.box(Vector3(2.4, 1.55, -5.4), Vector3(0.1, 3.1, 0.1), "paintmetal", true, Vector3.ZERO, paint, Vector3(0.9, 0.9, 0.92), 1.2)
	kit.box(Vector3(5.6, 1.55, -5.4), Vector3(0.1, 3.1, 0.1), "paintmetal", true, Vector3(0.5, 0, 0), paint, Vector3(0.9, 0.9, 0.92), 1.2)
	kit.box(Vector3(4.0, 3.05, -5.4), Vector3(3.4, 0.08, 0.08), "paintmetal", true, Vector3(0, 0, -0.4), paint, Vector3(0.9, 0.9, 0.92), 1.0)

func _scaffold(kit: MapKit) -> void:
	var post_a := kit.box(Vector3(-1.6, 1.3, -7.2), Vector3(0.08, 2.6, 0.08), "iron", true, Vector3(1, 0, 0), Vector4(0.2, 0.0, 0.7, 0.0), Vector3(0.8, 0.8, 0.82), 1.2)
	var post_b := kit.box(Vector3(0.7, 1.3, -7.2), Vector3(0.08, 2.6, 0.08), "iron", true, Vector3(-0.6, 0, 1), Vector4(0.2, 0.0, 0.7, 0.0), Vector3(0.8, 0.8, 0.82), 1.2)
	var beam := kit.box(Vector3(-0.45, 2.55, -7.2), Vector3(2.5, 0.07, 0.07), "iron", true, Vector3.ZERO, Vector4(0.25, 0.0, 0.6, 0.0), Vector3(0.75, 0.75, 0.78), 1.0)
	kit.cc0.hide_meshes(post_a)
	kit.cc0.hide_meshes(post_b)
	kit.cc0.hide_meshes(beam)
	kit.cc0.place("res://assets/cc0/kenney/structure-metal.glb", Vector3(-0.45, 0, -7.2), Vector3(0, 8, 0), Vector3(4.8, 5.6, 4.8), Vector3.ZERO, true)
	kit.cc0.place("res://assets/cc0/kenney/structure-metal-wall.glb", Vector3(-0.45, 0, -6.7), Vector3(0, 8, 0), Vector3(4.6, 5.2, 3.2), Vector3.ZERO, false)
	kit.cc0.place("res://assets/cc0/kenney/resource-planks.glb", Vector3(-0.45, 2.35, -7.2), Vector3(0, 8, 0), Vector3(3.4, 2.8, 3.4), Vector3.ZERO, false)
	kit.sheet(Vector3(-0.45, 1.35, -7.05), Vector2(2.05, 1.7), Vector3(90, 0, 0), Color(0.78, 0.93, 0.86), Color(0.2, 0.42, 0.34))
