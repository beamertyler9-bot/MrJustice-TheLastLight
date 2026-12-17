extends RefCounted

const CENTER = Vector2(7935, 1830)
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const Art = preload("res://scripts/build.gd")
const Props = preload("res://scripts/world_overhaul.gd")
const DesertCourts = preload("res://scripts/sunspire_courts.gd")
const PURCHASES = {0: "alchemist", 1: "grocer", 2: "trader", 3: "blacksmith", 4: "curio", 5: "general", 6: "general", 11: "grocer"}
const PURPOSES = ["inn", "stores", "stores", "stores", "stores", "stores", "stores", "home", "home", "home", "home", "bakery"]
const ROAD_EXITS = {"Caravan Road": Vector2.LEFT, "Crystal Sands Road": Vector2.LEFT, "Eastern Ash Trail": Vector2.UP}
const ROAD_EDGE := 62.0
const GRADE := 34.48
static var _windbreaks: Array = []
static var _courts: Array = []
static var _plots: Array = []
static var _streets: Array = []
static var _pads: Dictionary = {}

static func _load() -> void:
	if not _plots.is_empty(): return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/saffroncross_plan.json"))
	_courts = data.courts
	_windbreaks = data.windbreaks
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
		var a: Vector2 = road.a - CENTER
		var b: Vector2 = road.b - CENTER
		var axis: Vector2 = ROAD_EXITS[road.name]
		var a_dist := a.dot(axis)
		var b_dist := b.dot(axis)
		var a_out := a_dist >= ROAD_EDGE
		var b_out := b_dist >= ROAD_EDGE
		if a_out and b_out:
			kept.append(road)
		elif a_out != b_out:
			var cut = road.duplicate()
			var endpoint = CENTER + a.lerp(b, (ROAD_EDGE - a_dist) / (b_dist - a_dist))
			if a_out: cut.b = endpoint
			else: cut.a = endpoint
			cut.bounds = Rect2(cut.a, Vector2.ZERO).expand(cut.b).grow(12)
			kept.append(cut)
	return kept

static func affects(world_point: Vector2) -> bool:
	var p = world_point - CENTER
	return absf(p.x) < 82 and absf(p.y) < 76

static func terrain_height(world_point: Vector2, original: float) -> float:
	if not affects(world_point): return original
	var p = world_point - CENTER
	var edge = maxf(absf(p.x) - 60.0, absf(p.y) - 58.0)
	var result = lerpf(original, GRADE, 1.0 - smoothstep(0.0, 17.0, edge))
	for pad in _pads.get(Vector2i((p / 32).floor()), []):
		var offset: Vector2 = p - pad.p
		var delta = Vector2(offset.dot(pad.side), offset.dot(pad.forward)).abs() - pad.half
		var weight = 1.0 - smoothstep(0.0, 4.5, maxf(delta.x, delta.y))
		result = lerpf(result, GRADE, weight)
	return result

static func windbreaks() -> Array:
	_load()
	return _windbreaks

static func path_distance(point: Vector2) -> float:
	if not affects(point): return INF
	var local = point - CENTER
	var closest = INF
	for road in _streets:
		var near = Geometry2D.get_closest_point_to_segment(local, road.a, road.b)
		closest = minf(closest, local.distance_to(near))
	return closest

static func reserved(local: Vector2, padding: float) -> bool:
	if local.length() > 95 + padding: return false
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
	for wall in windbreaks():
		build_windbreak(world, parent, wall)
	var places = load("res://scripts/locations.gd")
	for marker in [[Vector2(-60, 16), "Sunspire"], [Vector2(-60, -14), "Crystal Sands"], [Vector2(26, -59), "Eastern Ash"]]:
		if free_site(world, marker[0], Vector2(3, 2)):
			places.signboard(parent, seat(world, marker[0]) + Vector3.UP * 2.1, marker[1], 0, 3, "settlement_entrance")

static func build_windbreak(world, parent: Node3D, wall: Dictionary) -> void:
	var root := Node3D.new()
	root.name = str(wall.name).replace(" ", "")
	parent.add_child(root)
	var stone = Art.world_surface("stone", "#c09874")
	var cap = Art.world_surface("stone", "#d6b385")
	for i in range(wall.points.size() - 1):
		var a = vector(wall.points[i])
		var b = vector(wall.points[i + 1])
		var mid = (a + b) * 0.5
		var length = a.distance_to(b)
		if not free_site(world, mid, (b - a).abs() + Vector2.ONE * 0.9): continue
		var block = Node3D.new()
		root.add_child(block)
		var floor_y = minf(seat(world, a).y, seat(world, b).y) - 0.2
		block.position = Vector3(mid.x, floor_y, mid.y)
		var delta = b - a
		block.rotation.y = atan2(-delta.y, delta.x)
		Art.box(block, Vector3(0, 1.32, 0), Vector3(length + 0.4, 2.64, 0.95), stone, true)
		Art.box(block, Vector3(0, 2.64, 0), Vector3(length + 0.42, 0.18, 1.07), cap)
	Art.batch_static(root)

static func dress(life) -> void:
	for point in [Vector2(3, 14), Vector2(11, 13), Vector2(9, 22), Vector2(3, 24)]:
		var count: int = life.get_meta("new_market_count", 0)
		if DesertCourts.stall(life, point, count):
			load("res://scripts/settlement_density.gd").worker(life, point + Vector2(0, -1.2), count)
			life.set_meta("new_market_count", count + 1)
	DesertCourts.pack_camel(life, Vector2(-43, 0))
	DesertCourts.pack_camel(life, Vector2(-43, 7))
	life.prop("small_cart_1_a", Vector2(-37, 5), Vector3(2.7, 1.55, 2.9), 0.25)
	life.prop("qprop_crate_wooden", Vector2(-39, -2), Vector3(1.35, 1.03, 1.25))
	life.prop("qprop_bag", Vector2(-39, 1.1), Vector3(0.75, 0.9, 0.78))
	life.picnic(Vector2(27, 23))
	life.prop("qprop_pot_1_lid", Vector2(31, 25), Vector3(0.86, 0.96, 0.82))
	life.prop("qprop_bench", Vector2(23, 24), Vector3(2.1, 0.62, 0.56), PI / 2.0)

static func residents() -> Array:
	return [
		["innkeeper", "Nima Threeways", 0, "merchant", "human"],
		["merchant", "Mara Saffron", 1, "merchant", "human"],
		["resident_2", "Bram Packward", 2, "merchant", "dwarf"],
		["smith", "Tarek Copperstrap", 3, "smith", "orc"],
		["resident_3", "Ilyra Gemtrade", 4, "merchant", "elf"],
		["resident_4", "Saffi Windthread", 5, "merchant", "smallfolk"],
		["resident_6", "Dori Dunewalk", 6, "merchant", "dwarf"],
		["resident_7", "Pella Shadeleaf", 7, "neighbor", "smallfolk"],
		["resident_8", "Cora Hearthsand", 8, "neighbor", "elf"],
		["resident_9", "Nella Trailstep", 9, "neighbor", "dwarf"],
		["resident_11", "Ada Spiceleaf", 10, "gardener", "human"],
		["baker", "Galen Hearthstone", 11, "merchant", "human"]
	]
