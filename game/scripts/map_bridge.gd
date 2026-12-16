extends Node3D

var hum_points: Array[Vector3] = []
var tree_points: Array[Vector3] = []
var creak_points: Array[Vector3] = []
var walls: Array = []
var kit: MapKit

func _ready() -> void:
	add_to_group("map")
	kit = MapKit.new(self, 2204)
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
	kit.mood("res://assets/hdri/kloofendal_48d_partly_cloudy_puresky.hdr", Vector3(-48, 140, 0), Color(1.0, 0.95, 0.86), 1.2, Color(0.7, 0.74, 0.78), 1.0)
	kit.ground(Vector3(0, -0.5, 16), Vector3(110, 1, 60), "asphalt", Vector4(0.42, 0.02, 0.0, 0.35), 0.46)
	kit.ground(Vector3(-48, -0.62, -6), Vector3(52, 1, 100), "grass", Vector4(0.3, 0.36, 0.0, 0.05), 0.5)
	kit.ground(Vector3(48, -0.62, -6), Vector3(52, 1, 100), "grass", Vector4(0.28, 0.32, 0.0, 0.06), 0.5)
	kit.ground(Vector3(-16, -0.52, -22), Vector3(16, 1, 48), "grass", Vector4(0.3, 0.38, 0.0, 0.06), 0.38)
	kit.ground(Vector3(16, -0.52, -22), Vector3(16, 1, 48), "grass", Vector4(0.28, 0.32, 0.0, 0.08), 0.38)
	kit.ground(Vector3(0, -1.15, -28), Vector3(14, 1.0, 36), "gravel", Vector4(0.5, 0.1, 0.0, 0.45), 0.3)
	kit.box(Vector3(0, 1.85, -6.0), Vector3(7.6, 1.5, 12), "blocks", true, Vector3(24, 0, 0), Vector4(0.55, 0.32, 0.08, 0.14), Vector3(0.9, 0.86, 0.8), 0.36)
	kit.water(Vector3(0, -0.42, -28), Vector2(12, 30), Color(0.08, 0.14, 0.16), Color(0.25, 0.32, 0.3))
	kit.walls.append({"center": Vector3(0, 2.0, -24), "half": Vector3(3.4, 2.0, 15.0)})
	_span(kit)
	_camp(kit)
	kit.fence(Vector3(-3.3, 3.5, -9), Vector3(-3.3, 3.5, -40), 14)
	kit.fence(Vector3(3.3, 3.5, -9), Vector3(3.3, 3.5, -40), 14)
	kit.decal("res://assets/decals/stain.png", Vector3(0.4, 3.78, -18), Vector3(2.2, 0.4, 3.0), Vector3(-90, 6, 0))
	kit.decal("res://assets/decals/footprints.png", Vector3(-0.8, 3.78, -14), Vector3(1.0, 0.3, 1.6), Vector3(-90, 0, 0))
	kit.decal("res://assets/decals/puddle.png", Vector3(1.2, 3.78, -27), Vector3(1.6, 0.4, 2.2), Vector3(-90, 0, 0))
	kit.poster("res://assets/decals/poster_keep.png", Vector3(-3.55, 2.2, -8.2), Vector3(0, 90, -6), Vector2(0.7, 0.9))
	kit.poster("res://assets/decals/poster_shift.png", Vector3(3.5, 1.4, -22), Vector3(0, -90, 4), Vector2(0.6, 0.8))
	kit.cobweb(Vector3(-2.4, 2.6, -16), Vector3(90, 0, 0))
	kit.loose_paper(Vector3(1.5, 3.7, -12.4), Vector3(-80, 25, 5))
	kit.drip(Vector3(-1.2, 3.35, -20))
	kit.drip(Vector3(2.0, 3.35, -31))
	kit.lamp(Vector3(-2.6, 5.3, -15), 0.7, Color(1.0, 0.86, 0.6), true)
	kit.lamp(Vector3(2.6, 5.3, -33), 0.28, Color(0.8, 0.86, 1.0), true)
	kit.cable(Vector3(-3.2, 4.6, -10), Vector3(-3.2, 4.2, -39), 0.55)
	kit.cable(Vector3(3.2, 4.5, -11), Vector3(3.2, 4.15, -38), 0.7)
	kit.grass_patch(Vector3(-12, 0, -8), Vector2(4, 5), 160)
	kit.grass_patch(Vector3(12, 0, 2), Vector2(4, 3), 120)
	kit.grass_patch(Vector3(8, 0, -40), Vector2(4, 3), 100)
	kit.tree(Vector3(-12, 0, -4), 1.05)
	kit.tree(Vector3(13, 0, -2), 0.85)
	kit.tree(Vector3(-14, 0, -24), 1.2)
	kit.tree(Vector3(14, 0, -36), 0.95)
	kit.bush(Vector3(-8, 0, 3), 1.3)
	kit.bush(Vector3(7, 0, -42), 1.1)
	kit.pebbles(Vector3(-5, 0, -18), 2.4, 40)
	kit.prop("moon_rock_02", Vector3(6.5, -0.1, -22), Vector3(0, 15, 0), 4.0, Vector3(1.0, 0.8, 1.0))
	kit.creak_points.append(Vector3(0, 6, -24))
	kit.creak_points.append(Vector3(-3, 4, -16))
	kit.creak_points.append(Vector3(3, 4, -34))
	kit.cc0.dress_bridge()
	kit.night_lamp(Vector3(-3.15, 5.15, -16), 3.1, Color(1.0, 0.82, 0.55), "wall", false)
	kit.night_lamp(Vector3(3.15, 5.15, -22), 2.9, Color(1.0, 0.8, 0.52), "wall", false)
	kit.night_lamp(Vector3(-3.15, 5.15, -30), 2.8, Color(1.0, 0.84, 0.58), "wall", false)
	kit.night_lamp(Vector3(3.15, 5.15, -38), 2.6, Color(0.95, 0.86, 0.66), "wall", false)
	kit.edge("bridge", Vector3(0.0, 0.0, -4.0), Vector2(40.0, 44.0), -0.12)

func _span(kit: MapKit) -> void:
	kit.box(Vector3(0, 3.55, -24), Vector3(7.2, 0.38, 34), "concrete", true, Vector3(0.25, 0, 0), Vector4(0.5, 0.22, 0.06, 0.18), Vector3(0.9, 0.88, 0.84), 0.32)
	var rail_l := kit.box(Vector3(-2.6, 4.6, -24), Vector3(0.18, 0.22, 33), "paintmetal", true, Vector3.ZERO, Vector4(0.3, 0.0, 0.75, 0.0), Vector3(0.62, 0.64, 0.66), 0.45)
	var rail_r := kit.box(Vector3(2.6, 4.6, -24), Vector3(0.18, 0.22, 33), "paintmetal", true, Vector3(0, 0, 0.6), Vector4(0.35, 0.0, 0.8, 0.0), Vector3(0.55, 0.58, 0.6), 0.45)
	kit.cc0.hide_meshes(rail_l)
	kit.cc0.hide_meshes(rail_r)
	for i in 8:
		var z := -10.0 - float(i) * 4.0
		var chord := kit.box(Vector3(0, 5.15, z), Vector3(5.4, 0.12, 0.12), "rust", false, Vector3.ZERO, Vector4(0.25, 0.0, 0.7, 0.0), Vector3(0.7, 0.62, 0.55), 0.8, false, false)
		var brace_l := kit.box(Vector3(-2.4, 4.5, z), Vector3(0.1, 1.5, 0.1), "rust", false, Vector3(0, 0, 18), Vector4(0.2, 0.0, 0.65, 0.0), Vector3.ONE, 1.0, false, false)
		var brace_r := kit.box(Vector3(2.4, 4.5, z), Vector3(0.1, 1.5, 0.1), "rust", false, Vector3(0, 0, -18), Vector4(0.2, 0.0, 0.65, 0.0), Vector3.ONE, 1.0, false, false)
		kit.cc0.hide_meshes(chord)
		kit.cc0.hide_meshes(brace_l)
		kit.cc0.hide_meshes(brace_r)
	kit.box(Vector3(-6.2, 7.2, -22), Vector3(1.35, 14.4, 1.35), "blocks", true, Vector3(0.6, 0, -0.5), Vector4(0.58, 0.34, 0.14, 0.06), Vector3(0.86, 0.84, 0.78), 0.32)
	kit.box(Vector3(-4.2, 1.8, -9), Vector3(1.6, 3.6, 3.2), "blocks", true, Vector3(0, 0, 1), Vector4(0.6, 0.4, 0.1, 0.08), Vector3(0.86, 0.84, 0.78), 0.4)
	kit.box(Vector3(4.2, 1.8, -9), Vector3(1.6, 3.6, 3.2), "blocks", true, Vector3(0, 0, -1.2), Vector4(0.55, 0.32, 0.08, 0.1), Vector3(0.9, 0.86, 0.8), 0.4)
	kit.box(Vector3(0, 1.6, -42), Vector3(9, 3.4, 2.4), "concrete", true, Vector3(8, 0, 0), Vector4(0.5, 0.28, 0.06, 0.12), Vector3(0.92, 0.9, 0.86), 0.35)
	kit.shaft(Vector3(1.5, 3.6, -21), 4.5)

func _camp(kit: MapKit) -> void:
	kit.prop("wooden_crate_01", Vector3(-1.6, -0.05, -20), Vector3(0, 18, 0), 1.7, Vector3(0.9, 0.45, 0.55))
	kit.prop("Barrel_01", Vector3(1.8, -0.05, -19.2), Vector3(0, 40, 0), 1.0, Vector3(0.6, 0.9, 0.6))
	kit.prop("plastic_monobloc_chair_01", Vector3(-0.2, -0.05, -18.4), Vector3(0, 210, 6), 1.0, Vector3(0.6, 0.9, 0.6))
	kit.prop("painted_wooden_bench", Vector3(2.2, 3.55, -37), Vector3(0, 8, 0), 1.0, Vector3(1.2, 0.5, 0.6))
	kit.prop("planter_pot_clay", Vector3(-2.2, 3.55, -36.4), Vector3(0, 0, 0), 1.6, Vector3(0.4, 0.3, 0.4))
	kit.prop("handsaw_wood", Vector3(-1.5, 0.35, -19.7), Vector3(75, 10, 15), 1.5, Vector3.ZERO)
	kit.can(Vector3(0.8, 0.15, -21), 0.045, 0.16, 0.05, Color(0.3, 0.45, 0.28))
	kit.sheet(Vector3(-2.8, 1.3, -17.5), Vector2(1.1, 0.8), Vector3(80, 0, 8), Color(0.5, 0.48, 0.4), Color(0.28, 0.22, 0.16))
