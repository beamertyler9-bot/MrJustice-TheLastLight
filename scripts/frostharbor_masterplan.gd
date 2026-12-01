extends RefCounted

const CENTER = Vector2(-1140, -1398)
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const PURCHASES = {4: "alchemist", 5: "general", 6: "grocer", 7: "blacksmith", 10: "trader"}
const ROLES = ["library", "library", "stores", "stores", "inn", "stores", "bakery", "workshop", "home", "home", "stores", "home"]
const ROAD_JOIN_Z = 72.0
static var _plots: Array = []
static var _streets: Array = []
static var _pads: Dictionary = {}

static func _load() -> void:
	if not _plots.is_empty(): return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/frostharbor_plan.json"))
	for row in data.plots:
		var index = int(row.number) - 1
		var size = Vector2(row.footprint[0], row.footprint[1])
		var point = Vector2(row.position[0], row.position[1])
		var rotated = row.door in ["W", "E"]
		_plots.append({
			"index": index, "district": 0, "p": point, "footprint": size,
			"w": size.y if rotated else size.x, "d": size.x if rotated else size.y,
			"approach": Vector2(row.approach[0], row.approach[1]),
			"heading": {"N": PI, "S": 0.0, "E": PI / 2, "W": -PI / 2}[row.door],
			"title": row.title, "purpose": ROLES[index], "shop": PURCHASES.get(index, "")
		})
		var pad = {"p": point, "half": size * 0.5 + Vector2.ONE * 1.4}
		for key in Shared._cells(Rect2(point - pad.half, pad.half * 2).grow(5)):
			if not _pads.has(key): _pads[key] = []
			_pads[key].append(pad)
	for road in data.roads:
		var a = Vector2(road.points[0][0], road.points[0][1])
		var b = Vector2(road.points[1][0], road.points[1][1])
		_streets.append({"a": a, "b": b, "width": float(road.width)})

static func plots() -> Array:
	_load()
	return _plots.duplicate(true)

static func streets() -> Array:
	_load()
	return _streets

static func reroute(roads: Array) -> Array:
	_load()
	var kept: Array = []
	for road in roads:
		if road.name != "Frostharbor Road":
			kept.append(road)
			continue
		var a: Vector2 = road.a - CENTER
		var b: Vector2 = road.b - CENTER
		if a.y >= ROAD_JOIN_Z and b.y >= ROAD_JOIN_Z:
			kept.append(road)
		elif maxf(a.y, b.y) >= ROAD_JOIN_Z:
			var join = a.lerp(b, (ROAD_JOIN_Z - a.y) / (b.y - a.y))
			var outside: Vector2 = road.a if a.y >= ROAD_JOIN_Z else road.b
			var cut = road.duplicate()
			cut.a = outside
			cut.b = CENTER + join
			cut.bounds = Rect2(cut.a, Vector2.ZERO).expand(cut.b).grow(12)
			kept.append(cut)
			_streets.append({"a": Vector2(0, ROAD_JOIN_Z), "b": join, "width": 6.0})
	return kept

static func affects(world_point: Vector2) -> bool:
	var p = (world_point - CENTER).abs()
	return p.x < 79 and p.y < 110

static func grade(p: Vector2) -> float:
	return 117.23 + 1.6 * (1.0 - smoothstep(-48, -21, p.y)) - 2.4 * smoothstep(20, 58, p.y) - 10.5 * smoothstep(62, 94, p.y)

static func terrain_height(world_point: Vector2, original: float) -> float:
	if not affects(world_point): return original
	var p = world_point - CENTER
	var blend = 1.0 - smoothstep(0.0, 29.0, maxf(absf(p.x) - 49.0, absf(p.y) - 75.0))
	var result = lerpf(original, grade(p), blend)
	var cell = Vector2i((p / 32).floor())
	for pad in _pads.get(cell, []):
		var delta = (p - pad.p).abs() - pad.half
		var weight = 1.0 - smoothstep(0.0, 4.5, maxf(delta.x, delta.y))
		result = lerpf(result, grade(pad.p), weight)
	return result

static func path_distance(point: Vector2) -> float:
	if not affects(point): return INF
	var local = point - CENTER
	var closest = INF
	for road in _streets:
		var near = Geometry2D.get_closest_point_to_segment(local, road.a, road.b)
		closest = minf(closest, local.distance_to(near))
	return closest

static func reserved(local: Vector2, padding: float) -> bool:
	return Rect2(-50, -74, 100, 151).grow(padding).has_point(local)

static func seat(world, p: Vector2) -> Vector3:
	var point = CENTER + p
	return Vector3(p.x, world.surface_height_at(point.x, point.y), p.y)

static func free_site(world, point: Vector2, size: Vector2) -> bool:
	return not Occupancy.conflicts(world.state, Rect2(CENTER + point - size * 0.5, size))

static func infrastructure(world, parent: Node3D, site: Dictionary) -> void:
	var places = load("res://scripts/locations.gd")
	for p in [Vector2(-12, -22), Vector2(12, -2), Vector2(-12, 2), Vector2(12, 22)]:
		if free_site(world, p, Vector2.ONE): places.lantern(parent, seat(world, p))
	var entrance = Vector2(5, 68)
	if free_site(world, entrance, Vector2(4, 2)):
		places.signboard(parent, seat(world, entrance) + Vector3.UP * 2.2, "Frostharbor", 0, 4, "settlement_entrance")

static func residents() -> Array:
	return [
		["resident_2", "Linden Reed", 0, "mason", "dwarf"],
		["resident_3", "Bram Reed", 1, "forester", "human"],
		["resident_4", "Mira Reed", 2, "forester", "human"],
		["resident_6", "Tamsin Reed", 3, "weaver", "human"],
		["resident_7", "Nella Reed", 4, "merchant", "human"],
		["merchant", "Ari Reed", 5, "merchant", "human"],
		["resident_8", "Corin Reed", 6, "baker", "human"],
		["smith", "Fenna Reed", 7, "smith", "elf"],
		["resident_9", "Edda Reed", 8, "neighbor", "human"],
		["resident_11", "Sylva Reed", 9, "weaver", "elf"],
		["caravan_keeper", "Caravan keeper", 10, "porter", "human"]
	]
