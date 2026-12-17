extends RefCounted

const P = preload("res://scripts/locations.gd")
const B = preload("res://scripts/build.gd")

static func junctions(roads: Array) -> Array:
	var points := {}
	for road in roads:
		for pair in [[road.a, road.b], [road.b, road.a]]:
			var p: Vector2 = pair[0]
			var key := Vector2i(roundi(p.x), roundi(p.y))
			if not points.has(key): points[key] = {"p": p, "arms": [], "routes": []}
			var direction: Vector2 = (pair[1] - p).normalized()
			if points[key].arms.any(func (arm): return arm.dot(direction) > 0.98): continue
			points[key].arms.append(direction)
			points[key].routes.append(road.name)
	return points.values().filter(func (j): return j.arms.size() >= 3)

static func build(parent: Node3D, world) -> void:
	var points := junctions(world.atlas.roads())
	for j in points:
		var p: Vector2 = j.p
		if world.atlas.sites().any(func (site): return p.distance_to(site.pos) < 65.0): continue
		var pos := _shoulder(world, p, j.arms)
		if pos.is_finite(): _post(parent, world, pos, j)
	for route in world.atlas.data.routes:
		for pair in [[route.a, route.b], [route.b, route.a]]:
			if not world.atlas.nodes.has(pair[0]) or not world.atlas.nodes.has(pair[1]): continue
			var site: Dictionary = {}
			for candidate in world.atlas.sites():
				if candidate.id != pair[0]: continue
				site = candidate
				break
			if site.is_empty(): continue
			var out := _approach(world.atlas.roads(), route.name, site.pos)
			if out.is_empty(): continue
			var pos := _shoulder(world, out.p, [out.direction, -out.direction])
			if not pos.is_finite(): continue
			var destination := str(pair[1]).replace("_", " ").capitalize()
			for candidate in world.atlas.sites():
				if candidate.id == pair[1]: destination = candidate.name; break
			_post(parent, world, pos, {"p": out.p, "arms": [out.direction, -out.direction], "routes": [destination, site.name]})

static func _approach(roads: Array, route: String, center: Vector2) -> Dictionary:
	var chosen := {}
	var best := INF
	for road in roads:
		if road.name != route: continue
		var p: Vector2 = (road.a + road.b) * 0.5
		var distance := center.distance_to(p)
		if distance < 66 or distance > 220: continue
		var score := absf(distance - 102.0)
		if score >= best: continue
		var direction: Vector2 = (road.b - road.a).normalized()
		if direction.dot(p - center) < 0: direction = -direction
		best = score
		chosen = {"p": p, "direction": direction}
	return chosen

static func _shoulder(world, center: Vector2, arms: Array) -> Vector2:
	var ground: float = world.surface_height_at(center.x, center.y)
	for arm in arms:
		for side in [-1, 1]:
			var point: Vector2 = center + arm.orthogonal() * side * 5.1
			if world.atlas.path_distance(point) < 3.5 or not world.atlas.liquid_at(point).is_empty(): continue
			if absf(world.surface_height_at(point.x, point.y) - ground) <= 2.0: return point
	return Vector2.INF

static func _post(parent: Node3D, world, point: Vector2, record: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "RouteFingerpost"
	root.add_to_group("wayfinding_sign")
	root.set_meta("sign_placement", "crossroads")
	root.set_meta("sign_title", "Road directions")
	root.set_meta("destinations", record.routes)
	root.position = Vector3(point.x, world.surface_height_at(point.x, point.y), point.y)
	parent.add_child(root)
	var oak := B.world_surface("timber", "#72513a")
	var iron := B.mat("#575045", 0.57)
	var stone := B.world_surface("stone", "#a2977c")
	B.box(root, Vector3(0, 1.32, 0), Vector3(0.23, 2.77, 0.24), oak, true)
	B.box(root, Vector3(0, 0.2, 0), Vector3(0.4, 0.46, 0.41), stone, true)
	var finish := B.box(root, Vector3(0, 2.72, 0), Vector3(0.31, 0.15, 0.31), iron)
	finish.rotation.y = PI * 0.25
	for i in record.arms.size():
		var arm: Vector2 = record.arms[i]
		var plank := Node3D.new()
		plank.position.y = 2.51 - i * 0.42
		plank.rotation.y = atan2(-arm.y, arm.x)
		root.add_child(plank)
		var title: String = record.routes[i]
		var length := clampf(title.length() * 0.13, 1.48, 3.1)
		B.box(plank, Vector3(length * 0.45, 0, 0), Vector3(length, 0.31, 0.11), oak)
		var point_cap := B.box(plank, Vector3(length * 0.96, 0, 0), Vector3(0.22, 0.22, 0.12), oak)
		point_cap.rotation.z = PI * 0.25
		for z in [-1, 1]:
			var label := Label3D.new()
			label.text = title
			label.font = preload("res://assets/fonts/body.ttf")
			label.font_size = 42
			label.pixel_size = minf(0.0054, length / (maxi(title.length(), 8) * 26.0))
			label.outline_size = 5
			label.modulate = Color("#ffe4a9")
			label.double_sided = false
			label.position = Vector3(length * 0.45, 0, z * 0.066)
			label.rotation.y = 0.0 if z == 1 else PI
			plank.add_child(label)
	B.merge_colored(root)
	P.cull_art(root, 135)
