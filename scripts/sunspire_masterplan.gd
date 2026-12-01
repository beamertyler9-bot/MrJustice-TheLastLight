extends RefCounted

const CENTER = Vector2(6759, 2109)
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const Art = preload("res://scripts/build.gd")
const Wall = preload("res://scripts/sunspire_wall.gd")
const Props = preload("res://scripts/world_overhaul.gd")
const PURCHASES = {
	0: "alchemist", 1: "trader", 2: "general", 3: "grocer", 4: "grocer", 5: "general",
	8: "curio", 10: "general", 11: "alchemist", 14: "curio", 16: "blacksmith"
}
const PURPOSES = [
	"inn", "stores", "stores", "stores", "bakery", "stores", "library", "home",
	"library", "library", "stores", "inn", "home", "home", "stores", "home",
	"workshop", "home", "home", "home", "home", "home", "home", "home"
]
const ROAD_EXITS = {
	"Sunspire Trade Road": [Vector2.LEFT, 87.0],
	"Caravan Road": [Vector2.RIGHT, 88.0],
	"Oasis Road": [Vector2.DOWN, 72.0]
}
const GRADE := 27.24
const OASIS := Vector2(48, 10)
const OASIS_RADIUS := 7.1
const WATER_LEVEL := 26.55
static var _courts: Array = []
static var _plots: Array = []
static var _streets: Array = []
static var _pads: Dictionary = {}

static func _load() -> void:
	if not _plots.is_empty(): return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/sunspire_plan.json"))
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
			"index": index, "district": int(row.district), "p": point, "footprint": bounds,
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
		var axis: Vector2 = ROAD_EXITS[road.name][0]
		var edge: float = ROAD_EXITS[road.name][1]
		var a: Vector2 = road.a - CENTER
		var b: Vector2 = road.b - CENTER
		var a_distance = a.dot(axis)
		var b_distance = b.dot(axis)
		var a_out = a_distance >= edge
		var b_out = b_distance >= edge
		if a_out and b_out:
			kept.append(road)
		elif a_out != b_out:
			var cut = road.duplicate()
			var endpoint = CENTER + a.lerp(b, (edge - a_distance) / (b_distance - a_distance))
			if a_out: cut.b = endpoint
			else: cut.a = endpoint
			if cut.a.distance_squared_to(cut.b) > 0.0001:
				cut.bounds = Rect2(cut.a, Vector2.ZERO).expand(cut.b).grow(12)
				kept.append(cut)
	return kept

static func affects(world_point: Vector2) -> bool:
	var p = (world_point - CENTER).abs()
	return p.x < 113 and p.y < 101

static func terrain_height(world_point: Vector2, original: float) -> float:
	if not affects(world_point): return original
	var p = world_point - CENTER
	var edge = maxf(absf(p.x) - 87, absf(p.y) - 72)
	var result = lerpf(original, GRADE, 1.0 - smoothstep(0.0, 24.0, edge))
	for pad in _pads.get(Vector2i((p / 32).floor()), []):
		var offset: Vector2 = p - pad.p
		var delta = Vector2(offset.dot(pad.side), offset.dot(pad.forward)).abs() - pad.half
		var weight = 1.0 - smoothstep(0.0, 4.5, maxf(delta.x, delta.y))
		result = lerpf(result, GRADE, weight)
	var basin = 1.0 - smoothstep(OASIS_RADIUS - 2.2, OASIS_RADIUS + 1.4, p.distance_to(OASIS))
	return lerpf(result, WATER_LEVEL - 1.05, basin)

static func oasis() -> Dictionary:
	var outline = PackedVector2Array()
	for i in range(48):
		var angle = TAU * float(i) / 48.0
		outline.append(CENTER + OASIS + Vector2(cos(angle), sin(angle)) * OASIS_RADIUS)
	return {"id": "sunspire_city_oasis", "kind": "water", "pos": CENTER + OASIS,
		"extent": Vector2.ONE * OASIS_RADIUS, "height": WATER_LEVEL, "outline": outline,
		"depth": 0.0, "natural_shore": true, "terrain_fitted": true, "distant_shore_cutout": false}

static func path_distance(point: Vector2) -> float:
	if not affects(point): return INF
	var local = point - CENTER
	var closest = INF
	for road in _streets:
		var near = Geometry2D.get_closest_point_to_segment(local, road.a, road.b)
		closest = minf(closest, local.distance_to(near))
	return closest

static func reserved(local: Vector2, padding: float) -> bool:
	if local.length() > 133 + padding: return false
	if Wall.reserved(local, padding): return true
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
	Wall.build(world, parent, CENTER)
	build_tower(world, parent)
	var places = load("res://scripts/locations.gd")
	for marker in [[Vector2(-80, -17), "Sunspire / Ironbell"], [Vector2(89, -36), "Saffron Cross"], [Vector2(11, 69), "Oasis Rest"]]:
		if free_site(world, marker[0], Vector2(4, 2)):
			places.signboard(parent, seat(world, marker[0]) + Vector3.UP * 2.2, marker[1], 0, 4, "settlement_entrance")

static func build_tower(world, parent: Node3D) -> void:
	var at := Vector2(9, -35)
	if not free_site(world, at, Vector2(6.2, 6.2)): return
	var tower = Node3D.new()
	tower.name = "Windcatcher"
	tower.position = seat(world, at)
	parent.add_child(tower)
	var stone = Art.world_surface("stone", "#c99260")
	var trim = Art.world_surface("stone", "#edc38d")
	var teal = Art.world_surface("plaster", "#4e8b81")
	Art.box(tower, Vector3(0, 0.3, 0), Vector3(5.6, 0.6, 5.6), trim, true)
	Art.box(tower, Vector3(0, 4.0, 0), Vector3(3.65, 8, 3.65), stone, true)
	Art.box(tower, Vector3(0, 7.9, 0), Vector3(4.0, 0.45, 4.0), trim, true)
	for x in [-1.58, 1.58]:
		for z in [-1.58, 1.58]:
			Art.box(tower, Vector3(x, 9.25, z), Vector3(0.55, 2.65, 0.55), stone, true)
	for x in [-0.88, 0, 0.88]:
		Art.box(tower, Vector3(x, 9.19, 0), Vector3(0.29, 2.2, 3.18), trim)
	Art.box(tower, Vector3(0, 10.59, 0), Vector3(4.0, 0.35, 4.0), trim, true)
	Art.ball(tower, Vector3(0, 10.78, 0), Vector3(3.2, 1.65, 3.2), teal)
	Art.batch_static(tower)

static func residents() -> Array:
	return [
		["caravan_keeper", "Nima Dunewalker", 0, "merchant", "human"],
		["packkeeper", "Dori Reedstrap", 1, "merchant", "dwarf"],
		["merchant", "Mara Sunthread", 2, "merchant", "human"],
		["spice_seller", "Saffi Amberjar", 3, "merchant", "smallfolk"],
		["baker", "Pella Hearthsand", 4, "merchant", "smallfolk"],
		["potter", "Rhea Clayhand", 5, "merchant", "human"],
		["map_keeper", "Ilyra Dunescribe", 8, "merchant", "elf"],
		["stone_worker", "Tarek Warmstone", 10, "merchant", "orc"],
		["hostel_keeper", "Ada Sunshade", 11, "merchant", "human"],
		["gardener", "Nella Datebloom", 12, "gardener", "smallfolk"],
		["perfumer", "Junia Oasisleaf", 14, "merchant", "elf"],
		["smith", "Hester Copperstrand", 16, "smith", "dwarf"],
		["weaver", "Edda Sunthread", 18, "neighbor", "elf"]
	]
