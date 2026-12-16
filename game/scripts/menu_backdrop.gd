extends Node

const MAPS := {
	"yard": preload("res://scripts/map_yard.gd"),
	"forest": preload("res://scripts/map_forest.gd"),
	"bridge": preload("res://scripts/map_bridge.gd"),
}
const ORDER := ["yard", "forest", "bridge"]

var _viewport: SubViewport
var _mat: ShaderMaterial
var _slot: Node3D
var _cam: Camera3D
var _index := 0
var _age := 0.0
var _tear := 0.0
var _next_tear := 8.0

func _ready() -> void:
	var host := get_parent() as Control
	if host == null:
		return
	_viewport = SubViewport.new()
	_viewport.name = "View"
	_viewport.size = Vector2i(960, 540)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.handle_input_locally = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.positional_shadow_atlas_size = 1024
	add_child(_viewport)
	var main := Node3D.new()
	main.name = "Main"
	_viewport.add_child(main)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.52, 0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.7)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.011
	env.fog_light_color = Color(0.62, 0.66, 0.7)
	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	env_node.environment = env
	main.add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	sun.shadow_bias = 0.04
	main.add_child(sun)
	_slot = Node3D.new()
	_slot.name = "Maps"
	main.add_child(_slot)
	_cam = Camera3D.new()
	_cam.name = "FlyCam"
	_cam.fov = 58.0
	_cam.current = true
	_cam.near = 0.08
	_cam.far = 420.0
	_cam.set_script(load("res://scripts/menu_flyby.gd"))
	main.add_child(_cam)
	var rect := TextureRect.new()
	rect.name = "Feed"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.add_to_group("chrome")
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/menu_analog.gdshader")
	rect.material = _mat
	host.add_child(rect)
	host.move_child(rect, 0)
	rect.texture = _viewport.get_texture()
	call_deferred("_show_map", 0)

func punch() -> void:
	_tear = 1.0

func _process(delta: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("time", float(Time.get_ticks_msec()) * 0.001)
		_mat.set_shader_parameter("tear", _tear)
	_tear = maxf(_tear - delta * 3.2, 0.0)
	_next_tear -= delta
	if _next_tear <= 0.0:
		_next_tear = randf_range(7.0, 13.0)
		_tear = maxf(_tear, 0.55)
	_age += delta
	if _age < 20.0 or _slot == null:
		return
	_age = 0.0
	_tear = 1.0
	_show_map(_index + 1)

func _show_map(index: int) -> void:
	if _slot == null:
		return
	_index = posmod(index, ORDER.size())
	var id: String = str(ORDER[_index])
	for child in _slot.get_children():
		child.remove_from_group("map")
		child.free()
	Settings.density_override = "medium"
	var node := Node3D.new()
	node.name = id.capitalize()
	node.set_script(MAPS[id])
	_slot.add_child(node)
	Settings.density_override = ""
	if _cam != null and _cam.has_method("set_path"):
		var route := _route(id)
		_cam.call("set_path", route[0], route[1])

func _route(id: String) -> Array:
	if id == "forest":
		return [[
			Vector3(12, 5.2, 8),
			Vector3(1.2, 2.3, -6),
			Vector3(-1.0, 2.6, -24),
		], [
			Vector3(0, 1.0, -8),
			Vector3(0, 0.6, -22),
			Vector3(-2, 1.0, -42),
		]]
	if id == "bridge":
		return [[
			Vector3(18, 8.0, 12),
			Vector3(3, 6.0, -4),
			Vector3(-1, 5.2, -20),
		], [
			Vector3(0, 3.0, -12),
			Vector3(0, 3.2, -26),
			Vector3(0, 3.0, -38),
		]]
	return [[
		Vector3(16, 7.2, 14),
		Vector3(5, 4.0, -6),
		Vector3(-2, 3.2, -24),
	], [
		Vector3(6, 2.0, -4),
		Vector3(8, 1.4, -20),
		Vector3(2, 2.0, -42),
	]]
