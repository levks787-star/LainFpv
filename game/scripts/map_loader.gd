extends Node3D

const MAPS := {
	"yard": preload("res://scripts/map_yard.gd"),
	"forest": preload("res://scripts/map_forest.gd"),
	"bridge": preload("res://scripts/map_bridge.gd"),
}

func _ready() -> void:
	if _has("--self-test") or _has("--shots") or _has("--compare-shots") or _has("--grass-shots"):
		_pad()
	elif _has("--map-test"):
		_map_test()
	elif _has("--bench"):
		build("yard")
	else:
		var id := str(Settings.get_value("game", "map", "yard"))
		if not MAPS.has(id):
			id = "yard"
		build(id)

func build(id: String) -> void:
	_clear()
	var script: Script = MAPS[id]
	var node := Node3D.new()
	node.name = id.capitalize()
	node.set_script(script)
	add_child(node)

func _clear() -> void:
	for child in get_children():
		child.remove_from_group("map")
		child.free()

func _pad() -> void:
	_clear()
	var node := Node3D.new()
	node.name = "Pad"
	add_child(node)
	var kit := MapKit.new(node, 1)
	kit.mood("res://assets/hdri/kloofendal_48d_partly_cloudy_puresky.hdr", Vector3(-42, -18, 0), Color(1.0, 0.96, 0.9), 1.25, Color(0.72, 0.76, 0.8), 1.05)
	kit.ground(Vector3(0, -0.5, 0), Vector3(80, 1, 80), "concrete", Vector4(0.22, 0.04, 0.02, 0.04), 0.35)

func _map_test() -> void:
	for id in ["yard", "forest", "bridge"]:
		build(id)
		var meshes := 0
		for node in find_children("*", "MeshInstance3D", true, false):
			meshes += 1
		var map := get_tree().get_first_node_in_group("map")
		var hums := 0
		if map != null:
			var points = map.get("hum_points")
			if typeof(points) == TYPE_ARRAY:
				hums = points.size()
		print("MAP %s meshes=%d hums=%d" % [id, meshes, hums])
		if meshes < 40 or map == null:
			print("MAP FAIL")
			get_tree().quit(1)
			return
	print("MAP PASS")
	get_tree().quit(0)

func _has(flag: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == flag:
			return true
	for arg in OS.get_cmdline_args():
		if arg == flag:
			return true
	return false
