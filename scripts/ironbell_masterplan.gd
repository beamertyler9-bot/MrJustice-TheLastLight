extends RefCounted

const Expansion = preload("res://scripts/settlement_expansion.gd")

const CENTER = Vector2(3033, 1041)
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const PURCHASES = {0: "trader", 2: "general", 3: "general", 4: "trader", 5: "trader", 6: "general", 7: "grocer", 8: "general", 13: "general", 16: "alchemist", 19: "trader", 20: "trader", 21: "grocer", 22: "trader", 23: "blacksmith", 24: "grocer", 25: "trader"}
const DISTRICTS = [
	{"name": "Bell Lane", "p": Vector2(-24, -43)},
	{"name": "Market Crescent", "p": Vector2(12, 4)},
	{"name": "Willow and Forge Lanes", "p": Vector2(-4, 37)}
]

const ROAD_EXITS = {
	"Ironbell Road": Vector2.LEFT,
	"Hollowmourn Approach": Vector2.UP,
	"Prismere Trade Road": Vector2.RIGHT,
	"Sunspire Trade Road": Vector2.RIGHT,
	"Windmill Road": Vector2.DOWN
}
const ROAD_EDGE = 84.0
static var _courts: Array = []
static var _plots: Array = []
static var _streets: Array = []
static var _pads: Dictionary = {}

static func _load() -> void:
	if not _plots.is_empty(): return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/ironbell_plan.json"))
	_courts = data.courts
	for row in data.plots:
		var index = int(row.number) - 1
		var size = Vector2(row.footprint[0], row.footprint[1])
		var point = Vector2(row.position[0], row.position[1])
		var heading = float(row.heading)
		var forward = Vector2(sin(heading), cos(heading))
		var side = Vector2(forward.y, -forward.x)
		var bounds = side.abs() * size.x + forward.abs() * size.y
		var purpose: String = {"home": "home", "civic": "library", "work": "stores", "trade": "stores"}[row.type]
		if index in [0, 22]: purpose = "inn"
		elif index == 7: purpose = "bakery"
		elif index == 23: purpose = "workshop"
		var district = 0 if index in [0, 1, 2, 3, 4, 5, 10, 11, 12, 13] else 1 if index in [6, 7, 8, 9, 23] else 2
		_plots.append({
			"index": index, "district": district, "p": point, "footprint": bounds,
			"w": size.x, "d": size.y, "heading": heading, "rotated_footprint": true,
			"approach": vector(row.approach), "title": row.title, "purpose": purpose,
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
	Expansion.append_to("ironbell", _plots, _streets)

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
	return p.x < 100 and p.y < 100

static func grade(p: Vector2) -> float:
	return 32.54 + 0.24 * (1.0 - smoothstep(-65.0, -20.0, p.y))

static func terrain_height(world_point: Vector2, original: float) -> float:
	if not affects(world_point): return original
	var p = world_point - CENTER
	var blend = 1.0 - smoothstep(0.0, 15.0, maxf(absf(p.x) - 82.0, absf(p.y) - 82.0))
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
	if Expansion.reserved("ironbell", local, padding): return true
	if local.length() > 132 + padding: return false
	if path_distance(CENTER + local) < 4.5 + padding: return true
	for plot in _plots:
		if plot.get("expansion", false): continue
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
	var bell_point = Vector2(6, -27)
	if free_site(world, bell_point, Vector2(4, 3)):
		var bell = Node3D.new()
		bell.name = "IronbellCivicBell"
		bell.position = seat(world, bell_point)
		parent.add_child(bell)
		var B = preload("res://scripts/build.gd")
		var oak = B.world_surface("timber", "#65534a")
		var stone = B.world_surface("stone", "#a5a391")
		var bronze = B.mat("#ae8651", 0.46)
		B.box(bell, Vector3(0, 0.18, 0), Vector3(3.2, 0.55, 1.9), stone, true)
		for x in [-1.25, 1.25]:
			B.box(bell, Vector3(x, 1.95, 0), Vector3(0.24, 3.45, 0.24), oak, true)
		B.box(bell, Vector3(0, 3.72, 0), Vector3(3.0, 0.28, 0.36), oak)
		B.cyl(bell, Vector3(0, 2.53, 0), 0.72, 1.25, bronze, false, 0.32)
		B.cyl(bell, Vector3(0, 1.95, 0), 0.81, 0.16, bronze)
		B.cyl(bell, Vector3(0, 1.79, 0), 0.15, 0.23, oak)
	for marker in [Vector2(-73, -60), Vector2(73, -5), Vector2(-9, 79)]:
		if free_site(world, marker, Vector2(4, 2)):
			places.signboard(parent, seat(world, marker) + Vector3.UP * 2.2, "Ironbell", 0, 4, "settlement_entrance")

static func residents() -> Array:
	return [
		["merchant", "Mara of the Market", 6, "merchant", "human"],
		["smith", "Hester Ironhand", 23, "smith", "dwarf"],
		["resident", "Bellkeeper Oren", 10, "forester", "human"],
		["gardener", "Sable Willow", 16, "gardener", "elf"],
		["mason", "Dori Copperbraid", 3, "mason", "dwarf"],
		["baker", "Pella Crumb", 7, "baker", "smallfolk"],
		["weaver", "Ilyra Threadsong", 5, "weaver", "elf"],
		["porter", "Gorrin Goodbarrel", 20, "porter", "orc"],
		["innkeeper", "Leona Fields", 0, "merchant", "human"],
		["gate_watch", "Rook Vale", 9, "neighbor", "human"],
		["willow_neighbor", "Ada Reed", 17, "neighbor", "human"],
		["south_innkeeper", "Della Green", 22, "merchant", "human"],
		["weighkeeper", "Tamsin Moss", 25, "merchant", "elf"]
	]
