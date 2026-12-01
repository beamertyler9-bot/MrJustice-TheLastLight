extends RefCounted

const CENTER = Vector2(2075, 633)
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const PURCHASES = {0: "trader", 1: "general", 2: "grocer", 3: "general", 4: "blacksmith", 5: "trader", 10: "trader"}
const PURPOSES = ["inn", "stores", "stores", "stores", "workshop", "stores", "home", "home", "home", "library", "stores", "library"]
const ROAD_EXITS = {"Meadow Trade Road": Vector2.LEFT, "Ironbell Road": Vector2.RIGHT}
const ROAD_EDGE = 64.0
static var _courts: Array = []
static var _plots: Array = []
static var _streets: Array = []
static var _pads: Dictionary = {}

static func _load() -> void:
	if not _plots.is_empty(): return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/reedford_plan.json"))
	_courts = data.courts
	for row in data.plots:
		var index = int(row.number) - 1
		var size = Vector2(row.footprint[0], row.footprint[1])
		var point = Vector2(row.position[0], row.position[1])
		var heading = float(row.heading)
		var forward = Vector2(sin(heading), cos(heading))
		var side = Vector2(forward.y, -forward.x)
		var bounds = side.abs() * size.x + forward.abs() * size.y
		_plots.append({
			"index": index, "district": 0, "p": point, "footprint": bounds,
			"w": size.x, "d": size.y, "heading": heading, "rotated_footprint": true,
			"approach": vector(row.approach), "title": row.title, "purpose": PURPOSES[index],
			"shop": PURCHASES.get(index, "")
		})
		var half = size * 0.5 + Vector2.ONE * 1.8
		var pad = {"p": point, "half": half, "side": side, "forward": forward}
		var envelope = side.abs() * half.x + forward.abs() * half.y
		for key in Shared._cells(Rect2(point - envelope, envelope * 2).grow(5)):
			if not _pads.has(key): _pads[key] = []
			_pads[key].append(pad)
	for road in data.roads:
		for index in range(road.points.size() - 1):
			_streets.append({"a": vector(road.points[index]), "b": vector(road.points[index + 1]), "width": float(road.width)})

static func vector(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])

static func courts() -> Array:
	_load()
	return _courts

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
		if not ROAD_EXITS.has(road.name):
			kept.append(road)
			continue
		var axis: Vector2 = ROAD_EXITS[road.name]
		var a: Vector2 = road.a - CENTER
		var b: Vector2 = road.b - CENTER
		var a_distance = a.dot(axis)
		var b_distance = b.dot(axis)
		var a_out = a_distance >= ROAD_EDGE
		var b_out = b_distance >= ROAD_EDGE
		if a_out and b_out:
			kept.append(road)
		elif a_out != b_out:
			var cut = road.duplicate()
			var endpoint = CENTER + a.lerp(b, (ROAD_EDGE - a_distance) / (b_distance - a_distance))
			if a_out: cut.b = endpoint
			else: cut.a = endpoint
			if cut.a.distance_squared_to(cut.b) > 0.0001:
				cut.bounds = Rect2(cut.a, Vector2.ZERO).expand(cut.b).grow(12)
				kept.append(cut)
	return kept

static func affects(world_point: Vector2) -> bool:
	var p = (world_point - CENTER).abs()
	return p.x < 79 and p.y < 67

static func grade(p: Vector2) -> float:
	return 31.72 + 0.12 * smoothstep(-42.0, 44.0, p.y)

static func terrain_height(world_point: Vector2, original: float) -> float:
	if not affects(world_point): return original
	var p = world_point - CENTER
	var blend = 1.0 - smoothstep(0.0, 15.0, maxf(absf(p.x) - 63.0, absf(p.y) - 51.0))
	var result = lerpf(original, grade(p), blend)
	var cell = Vector2i((p / 32).floor())
	for pad in _pads.get(cell, []):
		var offset: Vector2 = p - pad.p
		var delta = Vector2(offset.dot(pad.side), offset.dot(pad.forward)).abs() - pad.half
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
	if local.length() > 97 + padding: return false
	if path_distance(CENTER + local) < 4.5 + padding: return true
	for plot in _plots:
		var half: Vector2 = plot.footprint * 0.5
		if Rect2(plot.p - half, half * 2).grow(padding + 1).has_point(local): return true
	for court in _courts:
		if local.distance_to(vector(court.position)) < float(court.radius) + padding + 1: return true
	return false

static func seat(world, p: Vector2) -> Vector3:
	var point = CENTER + p
	return Vector3(p.x, world.surface_height_at(point.x, point.y), p.y)

static func free_site(world, point: Vector2, size: Vector2) -> bool:
	return not Occupancy.conflicts(world.state, Rect2(CENTER + point - size * 0.5, size))

static func infrastructure(world, parent: Node3D, site: Dictionary) -> void:
	var places = load("res://scripts/locations.gd")
	for marker in [Vector2(-60, -13), Vector2(59, 33)]:
		if free_site(world, marker, Vector2(4, 2)):
			places.signboard(parent, seat(world, marker) + Vector3.UP * 2.2, "Reedford", 0, 4, "settlement_entrance")

static func residents() -> Array:
	return [
		["resident_2", "Linden Reed", 0, "merchant", "dwarf"],
		["resident_3", "Bram Reed", 1, "merchant", "orc"],
		["merchant", "Ari Reed", 2, "merchant", "human"],
		["resident_4", "Mira Reed", 3, "merchant", "smallfolk"],
		["smith", "Fenna Reed", 4, "smith", "elf"],
		["resident_6", "Tamsin Reed", 5, "merchant", "elf"],
		["resident_7", "Nella Reed", 6, "neighbor", "dwarf"],
		["resident_8", "Corin Reed", 7, "gardener", "orc"],
		["resident_9", "Edda Reed", 8, "neighbor", "smallfolk"],
		["resident_11", "Sylva Reed", 9, "neighbor", "elf"],
		["hay_keeper", "Ada Hayfield", 10, "merchant", "human"],
		["meadow_watch", "Rook Vale", 11, "neighbor", "human"]
	]
