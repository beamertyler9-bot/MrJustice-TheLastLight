extends RefCounted

const CENTER = Vector2(557, 1776)
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const PURCHASES = {1: "grocer", 2: "trader", 3: "alchemist", 4: "grocer", 5: "blacksmith", 7: "general", 8: "trader", 9: "general"}
const ROLES = ["home", "bakery", "inn", "stores", "bakery", "workshop", "home", "stores", "stores", "stores", "library", "library"]
const TIE_SIDE = {"Graham Road": -1, "Alderhaven Road": 1, "Orchard Trade Road": 1}
const JOIN_X = 64.0
static var _courts: Array = []
static var _plots: Array = []
static var _streets: Array = []
static var _pads: Dictionary = {}

static func _load() -> void:
	if not _plots.is_empty(): return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/fizzbridge_plan.json"))
	_courts = data.courts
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
		if not TIE_SIDE.has(road.name):
			kept.append(road)
			continue
		var a: Vector2 = road.a - CENTER
		var b: Vector2 = road.b - CENTER

		var side: int = TIE_SIDE[road.name]
		var a_out = side * a.x >= JOIN_X
		var b_out = side * b.x >= JOIN_X
		if a_out and b_out:
			kept.append(road)
		elif a_out != b_out:
			var endpoint = a.lerp(b, (side * JOIN_X - a.x) / (b.x - a.x))
			var cut = road.duplicate()
			if a_out:
				cut.b = CENTER + endpoint
			else:
				cut.a = CENTER + endpoint
			if cut.a.distance_squared_to(cut.b) > 0.0001:
				cut.bounds = Rect2(cut.a, Vector2.ZERO).expand(cut.b).grow(12)
				kept.append(cut)
	return kept

static func affects(world_point: Vector2) -> bool:
	var p = (world_point - CENTER).abs()
	return p.x < 82 and p.y < 80

static func grade(p: Vector2) -> float:
	return 46.0 + 0.24 * (1.0 - smoothstep(-47, -12, p.y))

static func terrain_height(world_point: Vector2, original: float) -> float:
	if not affects(world_point): return original
	var p = world_point - CENTER
	var blend = 1.0 - smoothstep(0.0, 15.0, maxf(absf(p.x) - 66.0, absf(p.y) - 62.0))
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
	return Rect2(-53, -59, 106, 126).grow(padding).has_point(local) or path_distance(CENTER + local) < 3.5 + padding

static func seat(world, p: Vector2) -> Vector3:
	var point = CENTER + p
	return Vector3(p.x, world.surface_height_at(point.x, point.y), p.y)

static func free_site(world, point: Vector2, size: Vector2) -> bool:
	return not Occupancy.conflicts(world.state, Rect2(CENTER + point - size * 0.5, size))

static func infrastructure(world, parent: Node3D, site: Dictionary) -> void:
	var places = load("res://scripts/locations.gd")
	for x in [-12, 12]:
		var point = Vector2(x, 7)
		if free_site(world, point, Vector2.ONE): places.lantern(parent, seat(world, point))
	for entrance in [Vector2(-59, 37), Vector2(62, 24)]:
		if free_site(world, entrance, Vector2(4, 2)):
			places.signboard(parent, seat(world, entrance) + Vector3.UP * 2.2, "Fizzbridge", 0, 4, "settlement_entrance")

static func residents() -> Array:
	return [
		["resident_2", "Linden Reed", 0, "gardener", "dwarf"],
		["resident_3", "Bram Reed", 1, "merchant", "orc"],
		["resident_4", "Mira Reed", 2, "merchant", "smallfolk"],
		["resident_6", "Tamsin Reed", 3, "merchant", "elf"],
		["resident_7", "Nella Reed", 4, "baker", "dwarf"],
		["smith", "Fenna Reed", 5, "smith", "elf"],
		["resident_8", "Corin Reed", 6, "neighbor", "orc"],
		["merchant", "Ari Reed", 7, "merchant", "human"],
		["resident_9", "Edda Reed", 8, "porter", "smallfolk"],
		["resident_11", "Sylva Reed", 9, "merchant", "elf"],
		["waypost_keeper", "Waypost keeper", 10, "neighbor", "human"],
		["orchard_watch", "Orchard watch", 11, "neighbor", "human"]
	]
