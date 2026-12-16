extends RefCounted

# Race tracks. Yaw 0 is a gate you cross toward -Z, which is also how place()
# leaves the quad, so every start pad faces the first gate.
# yard_stack is the orbit around the yard chimney. yard_crane steps aside while it is listed.

const ORDER: Array[String] = [
	"yard_hall", "yard_frames", "yard_crane", "yard_stack",
	"forest_aisle", "forest_shore", "forest_rocks",
	"bridge_under", "bridge_deck", "bridge_banks",
]

const COURSES := {
	"yard_hall": {
		"map": "yard",
		"label": "course_yard_hall",
		"start": Vector3(10, 0.22, -2),
		"gates": [
			{"p": Vector3(10, 4.2, -16.5), "yaw": 0.0, "w": 5.2, "h": 2.6},
			{"p": Vector3(10, 2.2, -26), "yaw": 0.0, "w": 6.0, "h": 3.4},
			{"p": Vector3(10, 2.3, -36), "yaw": 0.0, "w": 4.5, "h": 3.0},
			{"p": Vector3(11.0, 2.2, -41.2), "yaw": 0.0, "w": 2.6, "h": 2.8},
		],
	},
	"yard_frames": {
		"map": "yard",
		"label": "course_yard_frames",
		"start": Vector3(-2.85, 0.22, 1.5),
		"gates": [
			{"p": Vector3(-2.85, 1.35, -3.6), "yaw": 0.0, "w": 2.4, "h": 2.3},
			{"p": Vector3(4.0, 1.65, -5.4), "yaw": 0.0, "w": 2.8, "h": 2.8},
			{"p": Vector3(12.0, 2.0, -14.0), "yaw": 0.0, "w": 4.0, "h": 3.0},
		],
	},
	"yard_crane": {
		"map": "yard",
		"label": "course_yard_crane",
		"start": Vector3(-12, 0.22, -14),
		"gates": [
			{"p": Vector3(-12, 2.2, -20), "yaw": 0.0, "w": 4.0, "h": 3.0},
			{"p": Vector3(-14, 3.0, -30), "yaw": 0.0, "w": 4.0, "h": 3.2},
			{"p": Vector3(-8, 2.4, -38), "yaw": 0.0, "w": 4.5, "h": 3.0},
		],
	},
	"yard_stack": {
		"map": "yard",
		"label": "course_yard_stack",
		"start": Vector3(38, 1.2, 52),
		"gates": [
			{"p": Vector3(38, 10, 42), "yaw": 0.0, "w": 8.0, "h": 5.0},
			{"p": Vector3(58, 14, 22), "yaw": -90.0, "w": 8.0, "h": 5.0},
			{"p": Vector3(38, 18, 2), "yaw": 180.0, "w": 8.0, "h": 5.0},
			{"p": Vector3(18, 12, 22), "yaw": 90.0, "w": 8.0, "h": 5.0},
		],
	},
	"forest_aisle": {
		"map": "forest",
		"label": "course_forest_aisle",
		"start": Vector3(0, 0.28, 2),
		"gates": [
			{"p": Vector3(0, 1.8, -6), "yaw": 0.0, "w": 6.0, "h": 3.2},
			{"p": Vector3(0, 2.0, -14), "yaw": 0.0, "w": 5.0, "h": 3.2},
			{"p": Vector3(0, 2.6, -22), "yaw": 0.0, "w": 5.0, "h": 3.0},
		],
	},
	"forest_shore": {
		"map": "forest",
		"label": "course_forest_shore",
		"start": Vector3(-8, 0.28, -6),
		"gates": [
			{"p": Vector3(-8, 2.0, -14), "yaw": 0.0, "w": 4.5, "h": 3.0},
			{"p": Vector3(-6, 2.2, -20), "yaw": 0.0, "w": 4.5, "h": 3.0},
			{"p": Vector3(0, 2.4, -26), "yaw": 0.0, "w": 5.0, "h": 3.0},
		],
	},
	"forest_rocks": {
		"map": "forest",
		"label": "course_forest_rocks",
		"start": Vector3(0, 0.3, 4),
		"gates": [
			{"p": Vector3(0, 2.6, -2), "yaw": 0.0, "w": 5.0, "h": 2.6},
			{"p": Vector3(0, 2.8, -10), "yaw": 0.0, "w": 4.0, "h": 2.4},
			{"p": Vector3(0, 2.4, -16), "yaw": 0.0, "w": 5.0, "h": 3.0},
		],
	},
	"bridge_under": {
		"map": "bridge",
		"label": "course_bridge_under",
		"start": Vector3(0, 1.75, -13.2),
		"gates": [
			{"p": Vector3(0, 1.7, -18), "yaw": 0.0, "w": 4.2, "h": 2.0},
			{"p": Vector3(0, 1.7, -26), "yaw": 0.0, "w": 4.2, "h": 2.0},
			{"p": Vector3(0, 1.7, -34), "yaw": 0.0, "w": 4.2, "h": 2.0},
		],
	},
	"bridge_deck": {
		"map": "bridge",
		"label": "course_bridge_deck",
		"start": Vector3(0, 4.35, -11),
		"gates": [
			{"p": Vector3(0, 5.15, -16), "yaw": 0.0, "w": 3.2, "h": 1.5},
			{"p": Vector3(0, 5.15, -24), "yaw": 0.0, "w": 3.2, "h": 1.5},
			{"p": Vector3(0, 5.15, -34), "yaw": 0.0, "w": 3.2, "h": 1.5},
		],
	},
	"bridge_banks": {
		"map": "bridge",
		"label": "course_bridge_banks",
		"start": Vector3(-8, 0.28, -2),
		"gates": [
			{"p": Vector3(-8, 2.0, -10), "yaw": 0.0, "w": 4.0, "h": 3.0},
			{"p": Vector3(8, 2.0, -16), "yaw": 0.0, "w": 4.0, "h": 3.0},
			{"p": Vector3(-6, 2.2, -28), "yaw": 0.0, "w": 4.0, "h": 3.0},
		],
	},
}

static func for_map(map_id: String) -> Array[String]:
	# The menu has no map nodes. The yard scene always builds the stack, so the
	# orbit is offered for that map even before the flight scene exists.
	var chimney := map_id == "yard"
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.get_first_node_in_group("chimney") != null:
		chimney = true
	var out: Array[String] = []
	for id in ORDER:
		var item: Dictionary = COURSES[id]
		if str(item.get("map", "")) != map_id:
			continue
		if bool(item.get("soon", false)) and not chimney:
			continue
		if chimney and id == "yard_crane":
			continue
		out.append(id)
	return out

static func track(course_id: String) -> Dictionary:
	if not COURSES.has(course_id):
		return {}
	return COURSES[course_id]

static func forward(yaw_deg: float) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Vector3(0, 0, -1)

static func crossed(prev: Vector3, pos: Vector3, gate: Dictionary) -> bool:
	var yaw := float(gate.get("yaw", 0.0))
	var normal := forward(yaw)
	var side := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(1, 0, 0)
	var center: Vector3 = gate.get("p", Vector3.ZERO)
	var before := (prev - center).dot(normal)
	var after := (pos - center).dot(normal)
	if before >= -0.02 or after < 0.0:
		return false
	var denom := before - after
	if absf(denom) < 0.00001:
		return false
	var at := prev.lerp(pos, clampf(before / denom, 0.0, 1.0))
	var rel := at - center
	if absf(rel.dot(side)) > float(gate.get("w", 1.0)) * 0.5:
		return false
	if absf(rel.y) > float(gate.get("h", 1.0)) * 0.5:
		return false
	return true

static func new_state(gates: Array, laps: int) -> Dictionary:
	return {
		"gates": gates,
		"laps": laps,
		"next": 0,
		"done": 0,
		"started": false,
		"finished": false,
		"improved": false,
		"wrong": false,
		"t0": 0,
		"lap_t0": 0,
		"split_t0": 0,
		"splits": PackedFloat32Array(),
		"best": 0,
		"best_splits": PackedFloat32Array(),
		"total": 0,
		"prev": Vector3.ZERO,
		"have_prev": false,
	}

static func push(state: Dictionary, pos: Vector3, now_ms: int) -> void:
	state["wrong"] = false
	state["improved"] = false
	var gates: Array = state["gates"]
	if gates.is_empty() or bool(state["finished"]):
		state["prev"] = pos
		state["have_prev"] = true
		return
	if not bool(state["have_prev"]):
		state["prev"] = pos
		state["have_prev"] = true
		return
	var prev: Vector3 = state["prev"]
	var next := int(state["next"])
	var hit := false
	if next >= 0 and next < gates.size() and crossed(prev, pos, gates[next]):
		_advance(state, now_ms)
		hit = true
	if not hit:
		for i in gates.size():
			if i == next:
				continue
			if crossed(prev, pos, gates[i]):
				state["wrong"] = true
				break
	state["prev"] = pos

static func _advance(state: Dictionary, now_ms: int) -> void:
	var gates: Array = state["gates"]
	if not bool(state["started"]):
		state["started"] = true
		state["t0"] = now_ms
		state["lap_t0"] = now_ms
		state["split_t0"] = now_ms
		state["next"] = 1 % gates.size()
		return
	var splits: PackedFloat32Array = state["splits"]
	splits.append(float(now_ms - int(state["split_t0"])) / 1000.0)
	state["splits"] = splits
	state["split_t0"] = now_ms
	var next := int(state["next"]) + 1
	if next < gates.size():
		state["next"] = next
		return
	var lap_ms := now_ms - int(state["lap_t0"])
	var best := int(state["best"])
	if best <= 0 or lap_ms < best:
		state["best"] = lap_ms
		state["best_splits"] = PackedFloat32Array(splits)
		state["improved"] = true
	state["done"] = int(state["done"]) + 1
	state["splits"] = PackedFloat32Array()
	state["next"] = 0
	state["lap_t0"] = now_ms
	if int(state["done"]) >= int(state["laps"]):
		state["finished"] = true
		state["total"] = now_ms - int(state["t0"])

static func board_insert(rows: Array, total: int, best: int, splits: PackedFloat32Array) -> Array:
	var copy: Array = []
	for row in rows:
		if typeof(row) == TYPE_DICTIONARY:
			copy.append(row)
	copy.append({"total": total, "best": best, "splits": splits})
	copy.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("total", 0)) < int(b.get("total", 0))
	)
	while copy.size() > 10:
		copy.pop_back()
	return copy

static func self_test() -> bool:
	var gate := {"p": Vector3(0, 1, 0), "yaw": 0.0, "w": 4.0, "h": 3.0}
	if not crossed(Vector3(0, 1, 2), Vector3(0, 1, -1), gate):
		return false
	if crossed(Vector3(3, 1, 2), Vector3(3, 1, -1), gate):
		return false
	if crossed(Vector3(0, 1, -1), Vector3(0, 1, 2), gate):
		return false
	var gates: Array = [
		{"p": Vector3(0, 1, 0), "yaw": 0.0, "w": 4.0, "h": 3.0},
		{"p": Vector3(0, 1, -8), "yaw": 0.0, "w": 4.0, "h": 3.0},
	]
	var state := new_state(gates, 1)
	push(state, Vector3(0, 1, 3), 0)
	push(state, Vector3(0, 1, -1), 500)
	if not bool(state["started"]) or int(state["next"]) != 1 or bool(state["finished"]):
		return false
	push(state, Vector3(0, 1, 3), 800)
	push(state, Vector3(0, 1, -1), 900)
	if not bool(state["wrong"]) or int(state["next"]) != 1:
		return false
	push(state, Vector3(0, 1, -10), 1600)
	if not bool(state["finished"]) or int(state["best"]) != 1100 or int(state["total"]) != 1100:
		return false
	var multi := new_state(gates, 3)
	push(multi, Vector3(0, 1, 3), 0)
	push(multi, Vector3(0, 1, -1), 100)
	push(multi, Vector3(0, 1, -10), 400)
	if bool(multi["finished"]) or int(multi["done"]) != 1 or int(multi["next"]) != 0:
		return false
	var rows: Array = []
	for i in 12:
		rows = board_insert(rows, 1000 + i * 10, 400, PackedFloat32Array([1.0]))
	if rows.size() != 10 or int(rows[0].get("total", 0)) != 1000 or int(rows[9].get("total", 0)) != 1090:
		return false
	if for_map("yard").size() != 3 or for_map("forest").size() != 3 or for_map("bridge").size() != 3:
		return false
	if not for_map("yard").has("yard_stack") or for_map("yard").has("yard_crane"):
		return false
	if str(track("bridge_under").get("map", "")) != "bridge":
		return false
	return true
