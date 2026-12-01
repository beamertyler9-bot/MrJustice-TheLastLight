extends RefCounted

const CENTER = Vector2(4833, 396)
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const Art = preload("res://scripts/build.gd")
const Wall = preload("res://scripts/prismarion_wall.gd")
const PURCHASES = {2: "curio", 3: "general", 4: "blacksmith", 7: "curio", 9: "alchemist", 10: "trader", 11: "general", 12: "alchemist", 14: "angler", 15: "general", 21: "grocer", 22: "general"}
const PURPOSES = ["library", "library", "stores", "stores", "stores", "library", "library", "stores", "home",
	"inn", "stores", "stores", "inn", "home", "stores", "stores", "home", "home", "home", "home", "home", "bakery", "stores", "home"]
const ROAD_EXITS = {"Mirror Quays Road": [Vector2.RIGHT, 91.0], "Chime Road": [Vector2.RIGHT, 91.0], "Amethyst Road": [Vector2.DOWN, 84.0]}
const GRADE := 31.27
const INNER_RISE := 2.2
const WATER_LEVEL := 28.6267
const BRIDGE_TOP := 31.42
const DOCK_TOP := 29.99
static var _canal := PackedVector2Array()
static var _bridge := PackedVector2Array()
static var _dock := PackedVector2Array()
static var _courts: Array = []
static var _plots: Array = []
static var _streets: Array = []
static var _pads: Dictionary = {}

static func _load() -> void:
	if not _plots.is_empty(): return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/prismarion_plan.json"))
	_courts = data.courts
	for point in data.canal.points: _canal.append(vector(point))
	for point in data.bridges[0].points: _bridge.append(vector(point))
	for point in data.dock.points: _dock.append(vector(point))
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
		var a: Vector2 = road.a - CENTER
		var b: Vector2 = road.b - CENTER
		var axis: Vector2 = ROAD_EXITS[road.name][0]
		var edge: float = ROAD_EXITS[road.name][1]

		if road.name == "Mirror Quays Road" and minf(a.y, b.y) > 105.0:
			kept.append(road)
			continue
		var a_dist := a.dot(axis)
		var b_dist := b.dot(axis)
		var a_out := a_dist >= edge
		var b_out := b_dist >= edge
		if a_out and b_out:
			kept.append(road)
		elif a_out != b_out:
			var cut = road.duplicate()
			var endpoint = CENTER + a.lerp(b, (edge - a_dist) / (b_dist - a_dist))
			if a_out: cut.b = endpoint
			else: cut.a = endpoint
			cut.bounds = Rect2(cut.a, Vector2.ZERO).expand(cut.b).grow(12)
			kept.append(cut)
	return kept

static func affects(point: Vector2) -> bool:
	var p = point - CENTER
	return p.x > -146 and p.x < 115 and absf(p.y) < 105

static func terrace(p: Vector2) -> float:
	return GRADE + INNER_RISE * (1.0 - smoothstep(27.0, 67.0, p.length()))

static func canal_distance(p: Vector2) -> float:
	var closest := INF
	for i in range(_canal.size() - 1):
		closest = minf(closest, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _canal[i], _canal[i + 1])))
	return closest

static func terrain_height(point: Vector2, original: float) -> float:
	if not affects(point): return original
	_load()
	var p = point - CENTER
	var edge = maxf(maxf(-p.x - 99, p.x - 91), absf(p.y) - 84)
	var result = lerpf(original, terrace(p), 1.0 - smoothstep(0.0, 16.0, edge))
	var nearest := INF
	var pad_height: float = result
	for pad in _pads.get(Vector2i((p / 32).floor()), []):
		var offset: Vector2 = p - pad.p
		var delta = Vector2(offset.dot(pad.side), offset.dot(pad.forward)).abs() - pad.half
		var edge_distance := maxf(delta.x, delta.y)
		if edge_distance >= nearest: continue
		nearest = edge_distance
		pad_height = terrace(pad.p)
	if is_finite(nearest): result = lerpf(result, pad_height, 1.0 - smoothstep(0.0, 3.8, nearest))
	var distance := canal_distance(p)
	var inlet_bank := (1.0 - smoothstep(12.0, 19.0, absf(p.x + 100.0))) * smoothstep(4.75, 7.5, distance)
	result = lerpf(result, maxf(result, WATER_LEVEL + 0.72), inlet_bank)
	var cut = 1.0 - smoothstep(2.75, 5.25, distance)
	return lerpf(result, minf(result, WATER_LEVEL - 1.2), cut)

static func bridge_points() -> PackedVector2Array:
	_load()
	return _bridge.duplicate()

static func dock_points() -> PackedVector2Array:
	_load()
	return _dock.duplicate()

static func path_distance(point: Vector2) -> float:
	if not affects(point): return INF
	var local = point - CENTER
	var closest = INF
	for road in _streets:
		var near = Geometry2D.get_closest_point_to_segment(local, road.a, road.b)
		closest = minf(closest, local.distance_to(near))
	return closest

static func reserved(local: Vector2, padding: float) -> bool:
	if local.length() > 151 + padding: return false
	if Wall.reserved(local, padding): return true
	if path_distance(CENTER + local) < 4.5 + padding or canal_distance(local) < 6.0 + padding: return true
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
	for segment in [[_bridge, 2.6, BRIDGE_TOP, "CanalFootbridge"], [_dock, 4.2, DOCK_TOP, "LakeDock"]]:
		deck(world, parent, segment[0], segment[1], segment[2], segment[3])
	Wall.build(world, parent, CENTER)
	aurora_prism(world, parent)
	observatory(world, parent)
	var places = load("res://scripts/locations.gd")
	for marker in [[Vector2(86, -58), "Chimecross"], [Vector2(86, 34), "Opalbrook"], [Vector2(82, 79), "Crystal Sands"]]:
		if free_site(world, marker[0], Vector2(3, 2)):
			places.signboard(parent, seat(world, marker[0]) + Vector3.UP * 2.0, marker[1], 0, 3, "settlement_entrance")

static func deck(world, parent: Node3D, points: PackedVector2Array, width: float, top: float, title: String) -> void:
	var a := points[0]
	var b := points[1]
	var middle := (a + b) * 0.5
	var length := a.distance_to(b)
	if not free_site(world, middle, (a - b).abs() + Vector2.ONE * width): return
	var root := Node3D.new()
	root.name = title
	parent.add_child(root)
	root.position = Vector3(middle.x, top, middle.y)
	var delta = b - a
	root.rotation.y = atan2(-delta.y, delta.x)
	var timber = Art.world_surface("timber", "#776477")
	var trim = Art.world_surface("timber", "#a18c99")
	Art.box(root, Vector3(0, -0.15, 0), Vector3(length, 0.3, width), timber, true)
	for side in [-1.0, 1.0]:
		var landing: Vector3 = root.to_global(Vector3(side * (length * 0.5), 0, 0))
		var shore: Vector3 = root.to_global(Vector3(side * (length * 0.5 + 3.0), 0, 0))
		var wet := preload("res://scripts/water_profile.gd").liquid_at(Vector2(shore.x, shore.z))
		shore.y = world.surface_height_at(shore.x, shore.z)
		if wet.is_empty() or shore.y >= float(wet.height):
			preload("res://scripts/road_crossings.gd").build_approach(root, world, shore, landing, timber, width)
	var count := ceili(length / 0.55)
	for i in range(count):
		var x := -length * 0.5 + (i + 0.5) * length / count
		Art.box(root, Vector3(x, -0.009, 0), Vector3(length / count - 0.019, 0.05, width - 0.08), trim)
	for side in [-1, 1]:
		var z: float = side * (width * 0.5 - 0.12)
		Art.box(root, Vector3(0, 0.82, z), Vector3(length - 0.48, 0.15, 0.14), timber, true)
		for x in [-length * 0.36, 0, length * 0.36]:
			var at = root.to_global(Vector3(x, 0, z))
			var bed: float = world.surface_height_at(at.x, at.z) - top - 0.3
			Art.box(root, Vector3(x, (bed + 0.92) * 0.5, z), Vector3(0.22, 0.92 - bed, 0.23), timber, true)
	Art.batch_static(root)

static func aurora_prism(world, parent: Node3D) -> void:
	var center := Vector2(0, -1)
	if not free_site(world, center, Vector2(22, 22)): return
	var rotunda := Node3D.new()
	rotunda.name = "AuroraRotunda"
	rotunda.position = seat(world, center)
	parent.add_child(rotunda)
	var stone = Art.world_surface("stone", "#8782ac")
	var metal = Art.mat("#b4bfd8", 0.52)
	Art.cyl(rotunda, Vector3(0, 0.28, 0), 8.3, 0.58, stone, true)
	Art.cyl(rotunda, Vector3(0, 0.63, 0), 6.95, 0.24, Art.world_surface("stone", "#b6aec9"), true)
	Art.ring(rotunda, Vector3(0, 0.78, 0), 6.67, 0.08, metal)
	for i in range(8):
		var angle := TAU * i / 8
		var anchor := Vector3(cos(angle) * 9.35, 0, sin(angle) * 9.35)
		Art.box(rotunda, anchor + Vector3.UP * 0.35, Vector3(0.92, 0.7, 0.92), stone, true)
		Art.facet(rotunda, anchor + Vector3.UP * 1.4, Vector3(0.75, 1.6, 0.75), Art.mat("#a7d6d8", 0.32))
	var crystal := Art.facet(rotunda, Vector3(0, 10.4, 0), Vector3(8.8, 14.0, 8.8), Art.mat("#9edcd8", 0.25))
	crystal.name = "SuspendedAuroraPrism"
	var light := OmniLight3D.new()
	light.light_color = Color("#acdadf")
	light.light_energy = 0.65
	light.omni_range = 16
	light.position = Vector3(0, 5.2, 0)
	rotunda.add_child(light)
	var spin := crystal.create_tween().set_loops()
	spin.tween_property(crystal, "rotation:y", TAU, 72.0).from(0.0)
	for i in range(3):
		var a := TAU * i / 3
		var p := Vector3(cos(a) * 6.7, 4.1, sin(a) * 6.7)
		Art.facet(rotunda, p, Vector3(1.35, 3.2, 1.35), Art.mat(["#c698d5", "#b7d7e7", "#a7d8cd"][i], 0.32))

static func observatory(world, parent: Node3D) -> void:
	var at := Vector2(-4, -53)
	if not free_site(world, at, Vector2(3.6, 3.6)): return
	var mount := Node3D.new()
	mount.name = "ObservatoryTelescope"
	mount.position = seat(world, at)
	parent.add_child(mount)
	var stone = Art.world_surface("stone", "#a9a2bb")
	var bronze = Art.mat("#ad916e", 0.58)
	Art.cyl(mount, Vector3(0, 0.2, 0), 1.25, 0.42, stone, true)
	Art.cyl(mount, Vector3(0, 0.94, 0), 0.21, 1.33, bronze, true)
	Art.branch(mount, Vector3(-0.3, 1.35, 0.82), Vector3(0.5, 3.15, -0.95), 0.27, bronze, 1.0)
	Art.ball(mount, Vector3(0.49, 3.14, -0.94), Vector3(0.51, 0.51, 0.51), Art.mat("#8bb1ce", 0.44))

static func dress(life) -> void:
	var desert = load("res://scripts/sunspire_courts.gd")
	for point in [Vector2(-91, 7), Vector2(-86, 8), Vector2(-91, 1)]:
		var count: int = life.get_meta("new_market_count", 0)
		if desert.stall(life, point, count):
			load("res://scripts/settlement_density.gd").worker(life, point + Vector2(0, -1.2), count)
			life.set_meta("new_market_count", count + 1)
	for point in [Vector2(39, -41), Vector2(45, -42), Vector2(47, -37),
		Vector2(-10, -54), Vector2(-4, -57), Vector2(-7, -48), Vector2(9, 14), Vector2(-11, 13), Vector2(10, -15), Vector2(-12, -13)]:
		if not life.clear_spot(point, Vector2(2, 2)): continue
		var index: int = life.placements.size()
		Art.facet(life, life.ground(point) + Vector3.UP * 1.25, Vector3(1.05, 2.5, 1.04),
			Art.mat(["#a5d8cf", "#d3b7e8", "#adc6ea"][index % 3], 0.22))
		life.placements.append({"p": point, "size": Vector2(2, 2), "asset": "prism_garden"})
	for p in [Vector2(40, -35), Vector2(-11, -49), Vector2(-84, 13), Vector2(-18, 13), Vector2(15, -10)]:
		life.prop("qprop_bench", p, Vector3(2.15, 0.62, 0.54), PI / 2)
	life.prop("qprop_crate_wooden", Vector2(-104, 13), Vector3(1.21, 0.98, 1.12))

static func residents() -> Array:
	return [
		["archivist", "Junia Starwell", 0, "neighbor", "elf"],
		["reader", "Orin Opalhand", 1, "neighbor", "human"],
		["gemcutter", "Dori Gemward", 2, "merchant", "dwarf"],
		["lapidary", "Tarek Prismwell", 3, "merchant", "orc"],
		["smith", "Hester Silverglow", 4, "smith", "dwarf"],
		["astronomer", "Ilyra Starwatch", 5, "neighbor", "elf"],
		["cartographer", "Galen Mirrorlake", 6, "neighbor", "human"],
		["chimeglass", "Saffi Bellglass", 7, "merchant", "smallfolk"],
		["keeper", "Edda Chimeleaf", 8, "neighbor", "elf"],
		["chime_innkeeper", "Pella Dawnchime", 9, "merchant", "smallfolk"],
		["broker", "Nima Opalbrook", 10, "merchant", "human"],
		["merchant", "Mara Pearlreed", 11, "merchant", "human"],
		["quay_innkeeper", "Rhea Glassleaf", 12, "merchant", "human"],
		["canal_keeper", "Bram Mirrorwater", 13, "neighbor", "dwarf"],
		["angler", "Ada Reedglass", 14, "merchant", "human"],
		["bridgewright", "Tamsin Ribbonstone", 15, "merchant", "elf"],
		["opal_neighbor", "Cora Opalhome", 16, "neighbor", "elf"],
		["baker", "Nella Rosequartz", 21, "merchant", "smallfolk"],
		["gate_trader", "Rook Amethyst", 22, "merchant", "human"]
	]
