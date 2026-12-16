extends Node3D

var hum_points: Array[Vector3] = []
var tree_points: Array[Vector3] = []
var creak_points: Array[Vector3] = []
var walls: Array = []
var kit: MapKit

func _ready() -> void:
	add_to_group("map")
	kit = MapKit.new(self, 7301)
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
	kit.mood("res://assets/hdri/kloofendal_misty_morning_puresky.hdr", Vector3(-36, 25, 0), Color(1.0, 0.96, 0.88), 1.05, Color(0.62, 0.7, 0.66), 0.9)
	kit.ground(Vector3(0, -1.05, -16), Vector3(260, 1, 260), "forest", Vector4(0.42, 0.24, 0.0, 0.06), 0.5)
	kit.ground(Vector3(0, -0.5, 0), Vector3(52, 1, 44), "forest", Vector4(0.38, 0.18, 0.0, 0.1), 0.55)
	kit.ground(Vector3(0, -1.55, -34), Vector3(34, 1.3, 28), "forest", Vector4(0.55, 0.22, 0.0, 0.4), 0.28)
	kit.box(Vector3(0, -0.45, -20), Vector3(30, 0.9, 16), "forest", true, Vector3(-14, 0, 0), Vector4(0.42, 0.3, 0.0, 0.12), Vector3(0.88, 0.9, 0.78), 0.36)
	kit.box(Vector3(-16, 0.03, -6), Vector3(12, 0.05, 18), "grass", false, Vector3(0.4, 3, 0), Vector4(0.2, 0.45, 0.0, 0.04), Vector3(0.9, 0.95, 0.75), 0.4, false, false)
	kit.box(Vector3(16, 0.03, -8), Vector3(12, 0.05, 20), "grass", false, Vector3(-0.3, -4, 0), Vector4(0.25, 0.5, 0.0, 0.05), Vector3(0.95, 0.92, 0.7), 0.38, false, false)
	kit.water(Vector3(0, -0.38, -32), Vector2(30, 24), Color(0.05, 0.14, 0.15), Color(0.22, 0.38, 0.32))
	kit.box(Vector3(0, 0.02, -2), Vector3(2.2, 0.04, 10), "gravel", false, Vector3(0, 6, 0), Vector4(0.35, 0.05, 0.0, 0.25), Vector3(0.85, 0.8, 0.7), 0.6, false, false)
	kit.decal("res://assets/decals/footprints.png", Vector3(0.2, 0.08, -4), Vector3(1.1, 0.35, 1.8), Vector3(-90, 8, 0))
	_trees(kit)
	_logs(kit)
	_pier(kit)
	kit.grass_patch(Vector3(-6, 0, -2), Vector2(5, 4), 220)
	kit.grass_patch(Vector3(7, 0, 2), Vector2(4, 3), 140)
	kit.grass_patch(Vector3(-10, 0, -14), Vector2(4, 3), 160)
	kit.grass_patch(Vector3(12, -0.2, -16), Vector2(3, 3), 100)
	kit.pebbles(Vector3(-4, 0, -10), 2.5, 50)
	kit.pebbles(Vector3(6, -0.15, -14), 2.0, 36)
	kit.prop("moon_rock_02", Vector3(-7.5, 0, -8), Vector3(0, 20, 0), 5.0, Vector3(1.2, 0.9, 1.2))
	kit.prop("moon_rock_02", Vector3(8.2, 0, -6.5), Vector3(10, 80, 0), 3.4, Vector3(0.9, 0.7, 0.9))
	kit.prop("moon_rock_03", Vector3(1.4, 0.02, -7), Vector3(0, 0, 0), 2.2, Vector3.ZERO)
	kit.can(Vector3(3.4, 0.2, -11.2), 0.04, 0.18, 0.05, Color(0.35, 0.55, 0.32))
	kit.can(Vector3(3.7, 0.12, -11.5), 0.05, 0.12, 0.07, Color(0.55, 0.2, 0.14))
	kit.prop("wooden_bucket_01", Vector3(4.2, 0.1, -10.6), Vector3(0, 30, 80), 1.3, Vector3.ZERO)
	kit.cobweb(Vector3(-8.2, 1.5, -6.4), Vector3(0, 30, 10))
	kit.loose_paper(Vector3(1.6, 0.25, -9.2), Vector3(-75, 15, 8))
	kit.lamp(Vector3(4.8, 0.9, -11.4), 0.22, Color(1.0, 0.78, 0.45), true)
	kit.creak_points.append(Vector3(-12, 2, -16))
	kit.creak_points.append(Vector3(10, 1.5, -20))
	kit.creak_points.append(Vector3(0, 0.4, -24))
	kit.cc0.dress_forest()
	kit.night_lamp(Vector3(-10, 0, -16), 2.7, Color(1.0, 0.76, 0.46), "pole", false)
	kit.night_lamp(Vector3(-3.5, 0, -15.2), 2.5, Color(1.0, 0.8, 0.5), "pole", false)
	kit.night_lamp(Vector3(4.5, 0, -15.6), 2.6, Color(1.0, 0.78, 0.48), "pole", false)
	kit.night_lamp(Vector3(11, 0, -17), 2.3, Color(0.96, 0.82, 0.55), "pole", false)
	kit.edge("forest", Vector3(0.0, 0.0, -16.0), Vector2(62.0, 68.0), -0.55)

func _trees(kit: MapKit) -> void:
	var spots: Array[Vector3] = [
		Vector3(-12, 0, -4), Vector3(-16, 0, -10), Vector3(-18, 0, -18),
		Vector3(-14, 0, -26), Vector3(-10, 0, -34), Vector3(-16, 0, -40),
		Vector3(12, 0, -3), Vector3(16, 0, -9), Vector3(18, 0, -16),
		Vector3(14, 0, -24), Vector3(11, 0, -33), Vector3(17, 0, -40),
		Vector3(-6, 0, -20), Vector3(6, 0, -38), Vector3(0, 0, -44),
		Vector3(-22, 0, -8), Vector3(22, 0, -12), Vector3(-8, 0, 4),
		Vector3(9, 0, 5), Vector3(-20, 0, -30),
	]
	var i := 0
	for spot in spots:
		var scale := 0.75 + float(i % 5) * 0.18
		kit.tree(spot, scale)
		if i % 4 == 0:
			kit.bush(spot + Vector3(1.4, 0, 0.6), 1.2)
		i += 1

func _logs(kit: MapKit) -> void:
	kit.box(Vector3(4.8, 0.18, -13.5), Vector3(0.08, 0.08, 1.4), "wood", false, Vector3(0, 20, 55), Vector4(0.3, 0.1, 0.0, 0.0), Vector3(0.7, 0.6, 0.45), 1.2, false, false)
	kit.box(Vector3(-5.5, 0.4, -11), Vector3(0.06, 0.06, 1.1), "wood", false, Vector3(18, 10, 40), Vector4(0.2, 0.15, 0.0, 0.0), Vector3(0.65, 0.55, 0.4), 1.4, false, false)

func _pier(kit: MapKit) -> void:
	for i in 4:
		var z := -12.5 - float(i) * 1.6
		kit.box(Vector3(2.4, -0.1, z), Vector3(0.12, 0.9, 0.12), "wood", true, kit.jitter(Vector3.ZERO, 1.5), Vector4(0.45, 0.2, 0.05, 0.1), Vector3(0.8, 0.7, 0.55), 1.0)
		kit.box(Vector3(4.0, -0.1, z), Vector3(0.12, 0.9, 0.12), "wood", true, kit.jitter(Vector3.ZERO, 1.5), Vector4(0.45, 0.2, 0.05, 0.1), Vector3(0.75, 0.68, 0.5), 1.0)
		if i != 2:
			kit.box(Vector3(3.2, 0.28, z), Vector3(1.8, 0.06, 0.28), "wood", true, Vector3(0, rng_yaw(i), 0.6), Vector4(0.5, 0.12, 0.0, 0.15), Vector3(0.85, 0.78, 0.62), 0.9)
	kit.poster("res://assets/decals/poster_lost.png", Vector3(4.15, 0.7, -13.2), Vector3(0, -90, 8), Vector2(0.32, 0.42))
	kit.sheet(Vector3(3.2, 0.55, -16.2), Vector2(0.7, 0.45), Vector3(78, 8, 0), Color(0.55, 0.5, 0.4), Color(0.3, 0.24, 0.16))

func rng_yaw(i: int) -> float:
	return float((i * 17) % 9) - 4.0
