extends RefCounted

# Closed chase routes. Y is the surface the car expects; runtime snap uses the ground ray.

const ORDER: Array[String] = [
	"yard_asphalt", "yard_pad",
	"forest_clearing", "forest_shore",
	"bridge_embankment", "bridge_deck",
]

const NEAR_M := 3.0
const FAR_M := 25.0
const CENTER := 0.55

static var _built := {}

static func for_map(map_id: String) -> Array[String]:
	var out: Array[String] = []
	for id in ORDER:
		if str(_spec(id).get("map", "")) == map_id:
			out.append(id)
	return out

static func spec(route_id: String) -> Dictionary:
	if not ORDER.has(route_id):
		return {}
	return _spec(route_id)

static func length(route_id: String) -> float:
	return float(_ensure(route_id).get("length", 0.0))

static func sample(route_id: String, dist: float) -> Vector3:
	var path: Dictionary = _ensure(route_id)
	var total := float(path.get("length", 0.0))
	if total < 0.01:
		return Vector3.ZERO
	var samples: PackedVector3Array = path["samples"]
	var cum: PackedFloat32Array = path["cum"]
	var d := fposmod(dist, total)
	var hi := cum.size() - 1
	var lo := 0
	while lo < hi:
		var mid := (lo + hi) >> 1
		if cum[mid] < d:
			lo = mid + 1
		else:
			hi = mid
	var idx := clampi(lo, 1, cum.size() - 1)
	var span := float(cum[idx] - cum[idx - 1])
	var t := 0.0 if span < 0.00001 else (d - cum[idx - 1]) / span
	return samples[idx - 1].lerp(samples[idx], clampf(t, 0.0, 1.0))

static func tangent(route_id: String, dist: float) -> Vector3:
	var ahead := sample(route_id, dist + 0.35)
	var behind := sample(route_id, dist - 0.35)
	var delta := ahead - behind
	delta.y *= 0.35
	if delta.length() < 0.0001:
		return Vector3(0, 0, -1)
	return delta.normalized()

static func curvature(route_id: String, dist: float) -> float:
	var a := tangent(route_id, dist)
	var b := tangent(route_id, dist + 1.2)
	return atan2(a.cross(b).y, clampf(a.dot(b), -1.0, 1.0)) / 1.2

static func speed_mps(route_id: String, dist: float, kmh: float, kind: String) -> float:
	var base := clampf(kmh, 40.0, 160.0) / 3.6
	if kind == "stroller":
		base *= 1.35
	var factor := clampf(1.0 - absf(curvature(route_id, dist)) * 5.0, 0.36, 1.0)
	return base * factor

static func basis_along(dir: Vector3, roll: float, pitch: float) -> Basis:
	var forward := dir
	forward.y = 0.0
	if forward.length() < 0.0001:
		forward = Vector3(0, 0, -1)
	forward = forward.normalized()
	var z_axis := -forward
	var x_axis := Vector3.UP.cross(z_axis).normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	var basis := Basis(x_axis, y_axis, z_axis)
	basis = basis.rotated(basis.z, roll)
	basis = basis.rotated(basis.x, pitch)
	return basis.orthonormalized()

static func frame_metrics(cam_pos: Vector3, cam_basis: Basis, fov_deg: float, keep_width: bool, aspect: float, car_pos: Vector3) -> Dictionary:
	var forward := -cam_basis.z.normalized()
	var rel := car_pos - cam_pos
	var dist := rel.length()
	var ahead := rel.dot(forward)
	var horizontal := fov_deg
	var safe_aspect := maxf(aspect, 0.2)
	if not keep_width:
		horizontal = rad_to_deg(2.0 * atan(tan(deg_to_rad(fov_deg) * 0.5) * safe_aspect))
	var in_frame := false
	var central := false
	if ahead > 0.05:
		var half_w := tan(deg_to_rad(horizontal) * 0.5) * ahead
		var half_h := half_w / safe_aspect
		if half_w > 0.001 and half_h > 0.001:
			var nx := rel.dot(cam_basis.x.normalized()) / half_w
			var ny := rel.dot(cam_basis.y.normalized()) / half_h
			in_frame = absf(nx) <= 1.0 and absf(ny) <= 1.0
			central = absf(nx) <= CENTER and absf(ny) <= CENTER
	var good_dist := dist >= NEAR_M and dist <= FAR_M
	var point := 0.0
	if central and good_dist:
		point = 1.0
	elif in_frame and good_dist:
		point = 0.45
	elif in_frame:
		point = 0.15
	return {
		"dist": dist,
		"in_frame": in_frame,
		"central": central,
		"good_dist": good_dist,
		"point": point,
	}

static func snap_hit(space: PhysicsDirectSpaceState3D, point: Vector3) -> Dictionary:
	if space == null:
		return {}
	var to := point + Vector3.DOWN * 12.0
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 8.0, to)
	query.collision_mask = 1
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return {}
	var pos: Vector3 = hit.get("position", point)
	if pos.y > point.y + 0.85:
		var again := PhysicsRayQueryParameters3D.create(pos + Vector3.DOWN * 0.35, to)
		again.collision_mask = 1
		var under := space.intersect_ray(again)
		if not under.is_empty():
			return under
	return hit

static func logic_test() -> bool:
	for id in ORDER:
		var total := length(id)
		if total < 24.0:
			return _fail("short " + id)
		var a := sample(id, 0.0)
		var b := sample(id, total)
		if a.distance_to(b) > 0.05:
			return _fail("open " + id + " " + str(a.distance_to(b)))
		var guard := 0
		var dist := 0.0
		var off := 0.0
		var slow := 1000.0
		var fast := 0.0
		while dist < total and guard < 20000:
			var step := speed_mps(id, dist, 120.0, "car") * (1.0 / 60.0)
			dist += maxf(step, 0.01)
			var p := sample(id, dist)
			off = maxf(off, _corridor(id, p))
			var v := speed_mps(id, dist, 120.0, "car")
			slow = minf(slow, v)
			fast = maxf(fast, v)
			guard += 1
		if guard >= 20000:
			return _fail("loop " + id)
		if off > 2.8:
			return _fail("corridor " + id + " " + str(off))
		if slow > fast * 0.92:
			return _fail("corner speed " + id)
		if speed_mps(id, 0.0, 80.0, "stroller") <= speed_mps(id, 0.0, 80.0, "car"):
			return _fail("stroller speed " + id)
	var car := Vector3(0, 1.2, 0)
	var cam := car + Vector3(0, 2.0, 8.0)
	var look := Basis.looking_at((car + Vector3(0, 0.4, 0)) - cam, Vector3.UP)
	var good: Dictionary = frame_metrics(cam, look, 90.0, true, 16.0 / 9.0, car)
	if float(good["point"]) < 0.99 or not bool(good["central"]) or not bool(good["good_dist"]):
		return _fail("score good " + str(good))
	var away := Basis.looking_at(Vector3(0, 0, 1), Vector3.UP)
	var missed: Dictionary = frame_metrics(cam, away, 90.0, true, 16.0 / 9.0, car)
	if float(missed["point"]) > 0.001:
		return _fail("score away")
	var close: Dictionary = frame_metrics(car + Vector3(0, 0.4, 1.2), look, 90.0, true, 16.0 / 9.0, car)
	if bool(close["good_dist"]):
		return _fail("score near")
	var far: Dictionary = frame_metrics(car + Vector3(0, 4.0, 40.0), look, 90.0, true, 16.0 / 9.0, car)
	if bool(far["good_dist"]):
		return _fail("score far")
	return true

static func probe(space: PhysicsDirectSpaceState3D, route_id: String) -> bool:
	var total := length(route_id)
	var dist := 0.0
	while dist <= total:
		var point := sample(route_id, dist)
		var hit := snap_hit(space, point)
		if hit.is_empty():
			return _fail("ground miss %s %s" % [route_id, str(point)])
		var hy := float((hit.get("position", point) as Vector3).y)
		if hy < -1.5:
			return _fail("ground low %s %.2f" % [route_id, hy])
		if absf(hy - point.y) > 1.35:
			return _fail("ground gap %s authored %.2f hit %.2f at %s" % [route_id, point.y, hy, str(point)])
		dist += 0.75
	return true

static func _fail(why: String) -> bool:
	print("CHASE FAIL ", why)
	return false

static func _spec(route_id: String) -> Dictionary:
	match route_id:
		"yard_asphalt":
			return {"map": "yard", "label": "chase_yard_asphalt"}
		"yard_pad":
			return {"map": "yard", "label": "chase_yard_pad"}
		"forest_clearing":
			return {"map": "forest", "label": "chase_forest_clearing"}
		"forest_shore":
			return {"map": "forest", "label": "chase_forest_shore"}
		"bridge_embankment":
			return {"map": "bridge", "label": "chase_bridge_bank"}
		"bridge_deck":
			return {"map": "bridge", "label": "chase_bridge_deck"}
		_:
			return {}

static func _raw(route_id: String) -> Array:
	match route_id:
		"yard_asphalt":
			return _oval(Vector3(18, 0.08, 4), 8.0, 6.5, 14)
		"yard_pad":
			return _oval(Vector3(50, 0.08, 6), 12.0, 8.0, 16)
		"forest_clearing":
			return [
				Vector3(-5.2, 0.08, 3.4), Vector3(-1.6, 0.08, 3.4), Vector3(1.6, 0.08, 3.4), Vector3(5.2, 0.08, 3.4),
				Vector3(6.3, 0.08, 2.2), Vector3(6.3, 0.08, 1.0),
				Vector3(5.2, 0.08, -0.2), Vector3(1.6, 0.08, -0.2), Vector3(-1.6, 0.08, -0.2), Vector3(-5.2, 0.08, -0.2),
				Vector3(-6.3, 0.08, 1.0), Vector3(-6.3, 0.08, 2.2),
			]
		"forest_shore":
			return [
				Vector3(-8, 0.08, -4), Vector3(-2, 0.08, -6), Vector3(6, 0.08, -5),
				Vector3(8, 0.08, -1), Vector3(2, 0.08, 2), Vector3(-6, 0.08, 1),
			]
		"bridge_embankment":
			return _oval(Vector3(0, 0.08, 24), 16.0, 9.0, 16)
		"bridge_deck":
			return [
				Vector3(-0.85, 3.82, -15), Vector3(-0.85, 3.82, -22),
				Vector3(-0.85, 3.82, -29), Vector3(0.0, 3.82, -33),
				Vector3(0.85, 3.82, -29), Vector3(0.85, 3.82, -22),
				Vector3(0.85, 3.82, -15), Vector3(0.0, 3.82, -13),
			]
		_:
			return []

static func _oval(center: Vector3, rx: float, rz: float, count: int) -> Array:
	var out: Array = []
	for i in count:
		var ang := TAU * float(i) / float(count)
		out.append(center + Vector3(cos(ang) * rx, 0.0, sin(ang) * rz))
	return out

static func _ensure(route_id: String) -> Dictionary:
	if _built.has(route_id):
		return _built[route_id]
	var pts: Array = _raw(route_id)
	var n := pts.size()
	var samples := PackedVector3Array()
	var cum := PackedFloat32Array()
	if n < 3:
		_built[route_id] = {"samples": samples, "cum": cum, "length": 0.0}
		return _built[route_id]
	var steps := 10
	var total := 0.0
	var first := _catmull(pts[n - 1], pts[0], pts[1], pts[2], 0.0)
	samples.append(first)
	cum.append(0.0)
	for i in n:
		var p0: Vector3 = pts[(i - 1 + n) % n]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[(i + 1) % n]
		var p3: Vector3 = pts[(i + 2) % n]
		var prev := _catmull(p0, p1, p2, p3, 0.0)
		for s in steps:
			var cur := _catmull(p0, p1, p2, p3, float(s + 1) / float(steps))
			total += prev.distance_to(cur)
			samples.append(cur)
			cum.append(total)
			prev = cur
	_built[route_id] = {"samples": samples, "cum": cum, "length": total, "pts": pts}
	return _built[route_id]

static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)

static func _corridor(route_id: String, point: Vector3) -> float:
	var pts: Array = _ensure(route_id).get("pts", [])
	var best := 1000.0
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		best = minf(best, _seg_xz(point, a, b))
	return best

static func _seg_xz(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var den := ab.length_squared()
	var t := 0.0 if den < 0.00001 else clampf(ap.dot(ab) / den, 0.0, 1.0)
	var q := Vector2(a.x, a.z) + ab * t
	return Vector2(p.x, p.z).distance_to(q)
