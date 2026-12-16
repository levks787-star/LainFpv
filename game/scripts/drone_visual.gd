extends Node3D

# One glTF scene per preset. To swap in a new model, replace the file in place:
#   whoop -> res://assets/models/whoop.glb
#   inch3 -> res://assets/models/inch3.glb
#   inch5 -> res://assets/models/inch5.glb
# Nose points down -Z. Each propeller is its own node and the name starts with
# "Prop" (Prop0, Prop1, Prop2, Prop3). Those nodes spin around local +Y.
# Keep the scene under about 20k triangles. Collision size lives in the preset
# JSON (collision_m), not in this mesh.

const MODELS := {
	"whoop": "res://assets/models/whoop.glb",
	"inch3": "res://assets/models/inch3.glb",
	"inch5": "res://assets/models/inch5.glb",
}

var _props: Array[Node3D] = []
var _signs: Array[float] = [1.0, -1.0, 1.0, -1.0]

func _ready() -> void:
	rebuild("inch5")

func rebuild(style: String) -> void:
	for child in get_children():
		child.free()
	_props.clear()
	var path: String = str(MODELS.get(style, MODELS["inch5"]))
	if not ResourceLoader.exists(path):
		push_error("YardFPV missing drone model " + path)
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	add_child(inst)
	_collect(inst)
	_props.sort_custom(func(a: Node3D, b: Node3D) -> bool: return str(a.name) < str(b.name))

func _collect(node: Node) -> void:
	if node is Node3D and str(node.name).begins_with("Prop"):
		_props.append(node as Node3D)
	for child in node.get_children():
		_collect(child)

func _process(delta: float) -> void:
	var drone := get_parent() as DroneBody
	if drone == null:
		return
	var motors := drone.get_motor_outputs()
	for i in _props.size():
		var command := 0.0
		if i < motors.size():
			command = motors[i]
		var sign := 1.0
		if i < _signs.size():
			sign = _signs[i]
		_props[i].rotate_y(sign * command * 90.0 * delta)
