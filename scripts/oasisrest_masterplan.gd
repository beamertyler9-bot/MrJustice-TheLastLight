extends RefCounted

const CENTER = Vector2(6921, 2634)
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const Art = preload("res://scripts/build.gd")
const Props = preload("res://scripts/world_overhaul.gd")
const DesertCourts = preload("res://scripts/sunspire_courts.gd")
const PURCHASES = {0: "alchemist", 1: "trader", 3: "blacksmith", 4: "grocer", 5: "general"}
const PURPOSES = ["inn", "stores", "home", "stores", "stores", "stores", "home", "home", "home", "home", "home", "stores"]
const ROAD_EDGE := -61.0
const GRADE := 45.42
const WATER_LEVEL := 44.7
static var _pool_center := Vector2.ZERO
static var _pool_radii := Vector2.ONE
static var _spring_walk := PackedVector2Array()
static var _courts: Array = []
static var _plots: Array = []
static var _streets: Array = []
static var _pads: Dictionary = {}

static func _load() -> void:
	if not _plots.is_empty(): return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/oasisrest_plan.json"))
	_courts = data.courts
	_pool_center = vector(data.pools[0].center)
	_pool_radii = vector(data.pools[0].radii)
	for point in data.spring_walk:
		_spring_walk.append(vector(point))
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
		if road.name != "Oasis Road":
			kept.append(road)
			continue
		var a: Vector2 = road.a - CENTER
		var b: Vector2 = road.b - CENTER
		var a_out = a.y <= ROAD_EDGE
		var b_out = b.y <= ROAD_EDGE
		if a_out and b_out:
			kept.append(road)
		elif a_out != b_out:
			var cut = road.duplicate()
			var endpoint = CENTER + a.lerp(b, (ROAD_EDGE - a.y) / (b.y - a.y))
			if a_out: cut.b = endpoint
			else: cut.a = endpoint
			cut.bounds = Rect2(cut.a, Vector2.ZERO).expand(cut.b).grow(12)
			kept.append(cut)
	return kept

static func affects(world_point: Vector2) -> bool:
	var p = world_point - CENTER
	return p.x > -73 and p.x < 75 and p.y > -69 and p.y < 75

static func terrain_height(world_point: Vector2, original: float) -> float:
	if not affects(world_point): return original
	var p = world_point - CENTER
	var edge = maxf(maxf(-p.x - 55, p.x - 57), maxf(-p.y - 51, p.y - 57))
	var result = lerpf(original, GRADE, 1.0 - smoothstep(0.0, 17.0, edge))

	var approach = 1.0 - smoothstep(4.0, 9.0, absf(p.x - p.y / 14.0))
	var approach_fade = smoothstep(-69.0, -60.0, p.y) * (1.0 - smoothstep(-52.0, -48.0, p.y))
	result = lerpf(result, GRADE, approach * approach_fade)
	for pad in _pads.get(Vector2i((p / 32).floor()), []):
		var offset: Vector2 = p - pad.p
		var delta = Vector2(offset.dot(pad.side), offset.dot(pad.forward)).abs() - pad.half
		var weight = 1.0 - smoothstep(0.0, 4.5, maxf(delta.x, delta.y))
		result = lerpf(result, GRADE, weight)
	var distance = ((p - _pool_center) / _pool_radii).length()
	var basin = 1.0 - smoothstep(0.7, 1.22, distance)
	return lerpf(result, WATER_LEVEL - 1.05, basin)

static func oasis() -> Dictionary:
	_load()
	var outline = PackedVector2Array()
	for i in range(48):
		var angle = TAU * float(i) / 48.0
		outline.append(CENTER + _pool_center + Vector2(cos(angle), sin(angle)) * _pool_radii)
	return {"id": "oasisrest_spring", "kind": "water", "pos": CENTER + _pool_center,
		"extent": _pool_radii, "height": WATER_LEVEL, "outline": outline, "depth": 0.0,
		"natural_shore": true, "terrain_fitted": true, "distant_shore_cutout": false}

static func spring_walk() -> PackedVector2Array:
	_load()
	return _spring_walk.duplicate()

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
	var paths = load("res://scripts/building_paths.gd")
	var walk = Node3D.new()
	walk.name = "SpringFootpath"
	parent.add_child(walk)
	var points := PackedVector2Array()
	for local in spring_walk(): points.append(site.pos + local)
	var ribbon = paths._ribbon(world, points, Vector3.ZERO, walk.global_transform.affine_inverse(), 1.0)
	var mesh = paths._paint(ribbon, world, walk.global_transform)
	var art = Art.mesh(walk, mesh, paths.surface_material(world.ground_mat))
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var marker := Vector2(-8, -55)
	if free_site(world, marker, Vector2(4, 2)):
		var places = load("res://scripts/locations.gd")
		places.signboard(parent, seat(world, marker) + Vector3.UP * 2.2, "Oasis Rest / Sunspire", 0, 4, "settlement_entrance")

static func dress(life) -> void:
	for p in [Vector2(-14, 2), Vector2(12, -5), Vector2(-11, 13), Vector2(10, 15),
		Vector2(12, 21), Vector2(15, 28), Vector2(18, 22), Vector2(-45, 21), Vector2(43, 22)]:
		DesertCourts.palm(life, p)
	for p in [Vector2(-8, -11), Vector2(6, -11), Vector2(-5, 19)]:
		shelter(life, p)
	for p in [Vector2(11, -11), Vector2(-11, 17), Vector2(14, 14), Vector2(16, 27), Vector2(-14, -6)]:
		life.prop("qprop_pot_1_lid", p, Vector3(0.85, 0.92, 0.79))
	for p in [Vector2(-17, 5), Vector2(16, 5), Vector2(0, 21)]:
		life.prop("qprop_bench", p, Vector3(2.1, 0.62, 0.56), PI / 2.0)
	trough(life, Vector2(-20, -39))
	DesertCourts.pack_camel(life, Vector2(-23, -34))
	life.prop("small_cart_1_a", Vector2(-16, -34), Vector3(2.65, 1.55, 2.9), 0.25)
	life.prop("qprop_bag", Vector2(-20, -34), Vector3(0.75, 0.9, 0.78))
	var garden := Vector2(-23, 53)
	if life.clear_spot(garden, Vector2(6, 5)):
		load("res://scripts/settlement_density.gd").garden(life, garden, 0)
		life.placements.append({"p": garden, "size": Vector2(6, 5), "asset": "kitchen_garden"})
	life.prop("qprop_farmcrate_empty", Vector2(18, 26), Vector3(1.3, 0.66, 0.76))
	life.prop("qprop_shelf_simple", Vector2(19, 27.5), Vector3(1.6, 1.22, 0.55))

static func shelter(life, p: Vector2) -> void:
	var footprint := Vector2(4.2, 3.2)
	if not life.clear_spot(p, footprint): return
	var roof = Node3D.new()
	roof.name = "SpringShadeShelter"
	roof.position = life.ground(p)
	life.add_child(roof)
	var timber = Art.world_surface("timber", "#765642")
	var cloths = [Art.world_surface("cloth", "#87a9a2"), Art.world_surface("cloth", "#d0bb96")]
	for x in [-1.8, 1.8]:
		for z in [-1.3, 1.3]:
			Art.box(roof, Vector3(x, 1.4, z), Vector3(0.15, 2.8, 0.15), timber, true)
	for i in range(8):
		Art.box(roof, Vector3(-1.75 + i * 0.5, 2.8, 0), Vector3(0.51, 0.08, 3.0), cloths[i % 2])
	Props.fit(roof, "qprop_bench", Vector3(0, 0, -0.72), Vector3(2.3, 0.61, 0.52))
	life.placements.append({"p": p, "size": footprint, "asset": "spring_shelter"})

static func trough(life, p: Vector2) -> void:
	var footprint := Vector2(4.1, 1.9)
	if not life.clear_spot(p, footprint): return
	var basin = Node3D.new()
	basin.name = "PackyardTrough"
	basin.position = life.ground(p)
	life.add_child(basin)
	var stone = Art.world_surface("stone", "#b6956d")
	var water = Art.mat("#5b9896", 0.18)
	Art.box(basin, Vector3(0, 0.23, 0), Vector3(3.8, 0.46, 1.55), stone, true)
	for x in [-1.8, 1.8]:
		Art.box(basin, Vector3(x, 0.62, 0), Vector3(0.25, 0.42, 1.55), stone, true)
	for z in [-0.67, 0.67]:
		Art.box(basin, Vector3(0, 0.62, z), Vector3(3.6, 0.42, 0.22), stone, true)
	Art.box(basin, Vector3(0, 0.69, 0), Vector3(3.36, 0.025, 1.12), water)
	life.placements.append({"p": p, "size": footprint, "asset": "packyard_trough"})

static func residents() -> Array:
	return [
		["innkeeper", "Nima Wellshade", 0, "merchant", "human"],
		["resident_2", "Bram Packward", 1, "merchant", "dwarf"],
		["resident_3", "Rhea Springkeeper", 2, "neighbor", "human"],
		["smith", "Tarek Clayhand", 3, "smith", "orc"],
		["resident_4", "Saffi Datebloom", 4, "merchant", "smallfolk"],
		["merchant", "Mara Dustwalk", 5, "merchant", "human"],
		["resident_6", "Edda Duneside", 6, "neighbor", "elf"],
		["resident_7", "Pella Shadeleaf", 7, "neighbor", "smallfolk"],
		["resident_8", "Cora Palmshade", 8, "neighbor", "elf"],
		["resident_9", "Nella Datebloom", 9, "gardener", "dwarf"],
		["resident_11", "Ada Greenjar", 10, "gardener", "human"],
		["cistern_keeper", "Galen Sandwell", 11, "neighbor", "human"]
	]
