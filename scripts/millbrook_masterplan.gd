extends RefCounted

const CENTER = Vector2(3702, 2946)
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const Builds = preload("res://scripts/build.gd")
const PURCHASES = {0: "trader", 1: "general", 2: "blacksmith", 4: "grocer"}
const PURPOSES = ["inn", "stores", "stores", "mill", "bakery", "home", "home", "home", "home", "stores"]
const WATER_LEVEL = 39.47
const GRADE = 41.08
const BRIDGE_TOP = GRADE + 0.08
const CHANNEL_HALF_WIDTH = 2.35
const WHEEL_CENTER = Vector2(66.0, 4.45)
const WHEEL_RIM_RADIUS = 2.55
const WHEEL_WIDTH = 1.3
const PADDLE_DEPTH = 0.72
const ROAD_EDGE = -58.0
const SIGN = Vector2(-52, -53)
static var _ponds: Array = []
static var _channel: Array[Vector2] = []
static var _courts: Array = []
static var _plots: Array = []
static var _streets: Array = []
static var _pads: Dictionary = {}

static func _load() -> void:
	if not _plots.is_empty(): return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/millbrook_plan.json"))
	_courts = data.courts
	for pond in data.ponds:
		_ponds.append({"center": vector(pond[0]), "radii": Vector2(pond[1], pond[2])})
	for pair in data.channel:
		_channel.append(vector(pair))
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
		if road.name != "Brook Road":
			kept.append(road)
			continue
		var a: Vector2 = road.a - CENTER
		var b: Vector2 = road.b - CENTER
		var a_out = a.x <= ROAD_EDGE
		var b_out = b.x <= ROAD_EDGE
		if a_out and b_out:
			kept.append(road)
		elif a_out != b_out:
			var cut = road.duplicate()
			var endpoint = CENTER + a.lerp(b, (ROAD_EDGE - a.x) / (b.x - a.x))
			if a_out: cut.b = endpoint
			else: cut.a = endpoint
			cut.bounds = Rect2(cut.a, Vector2.ZERO).expand(cut.b).grow(12)
			kept.append(cut)
	return kept

static func affects(world_point: Vector2) -> bool:
	var p = world_point - CENTER
	return p.x > -78 and p.x < 107 and absf(p.y) < 75

static func terrain_height(world_point: Vector2, original: float) -> float:
	if not affects(world_point): return original
	_load()
	var p = world_point - CENTER
	var edge = maxf(maxf(-p.x - 60, p.x - 92), absf(p.y) - 58)
	var result = lerpf(original, GRADE, 1.0 - smoothstep(0.0, 16.0, edge))
	for pad in _pads.get(Vector2i((p / 32).floor()), []):
		var offset: Vector2 = p - pad.p
		var delta = Vector2(offset.dot(pad.side), offset.dot(pad.forward)).abs() - pad.half
		result = lerpf(result, GRADE, 1.0 - smoothstep(0.0, 4.5, maxf(delta.x, delta.y)))
	if watermill_bank(p): return result
	var shore = water_distance(p)
	return lerpf(result, WATER_LEVEL - 1.25, 1.0 - smoothstep(-2.5, 1.15, shore))

static func watermill_bank(local: Vector2) -> bool:
	return local.x >= 69 and absf(local.y) <= 9


static func water_distance(p: Vector2) -> float:
	if p.x < 56: return INF
	var distance = INF
	for pond in _ponds:
		var delta: Vector2 = (p - pond.center) / pond.radii
		distance = minf(distance, (delta.length() - 1.0) * minf(pond.radii.x, pond.radii.y))
	for i in range(_channel.size() - 1):
		var near = Geometry2D.get_closest_point_to_segment(p, _channel[i], _channel[i + 1])
		distance = minf(distance, p.distance_to(near) - CHANNEL_HALF_WIDTH)
	return distance

static func ponds() -> Array:
	_load()
	var result = []
	for i in range(_ponds.size()):
		var pond: Dictionary = _ponds[i]
		var outline = PackedVector2Array()
		for j in range(40):
			var angle = TAU * float(j) / 40.0
			outline.append(CENTER + pond.center + Vector2(cos(angle), sin(angle)) * pond.radii)
		result.append({"id": "millbrook_pool_%d" % i, "kind": "water", "pos": CENTER + pond.center,
			"extent": pond.radii, "height": WATER_LEVEL, "outline": outline, "depth": 0.0,
			"natural_shore": true, "terrain_fitted": true})
	return result

static func millrace() -> Dictionary:
	_load()
	var sections = []
	var distance := 0.0
	for i in range(_channel.size()):
		var point = _channel[i]
		var a = _channel[maxi(0, i - 1)]
		var b = _channel[mini(_channel.size() - 1, i + 1)]
		if i > 0: distance += point.distance_to(a)
		var across = (b - a).normalized().orthogonal() * CHANNEL_HALF_WIDTH
		sections.append({"left": CENTER + point + across, "right": CENTER + point - across,
			"channel_center": CENTER + point, "height": WATER_LEVEL - 0.025, "distance": distance})
	var points: Array[Vector2] = []
	var heights: Array[float] = []
	for section in sections:
		points.append(section.channel_center)
		heights.append(section.height)
	return {"id": "millbrook_millrace", "kind": "water", "sections": sections, "terrain_fitted": true,
		"points": points, "heights": heights, "width": CHANNEL_HALF_WIDTH * 2}

static func path_distance(point: Vector2) -> float:
	if not affects(point): return INF
	var local = point - CENTER
	var crossing = Geometry2D.get_closest_point_to_segment(local, Vector2(54.7, -0.5), Vector2(70.1, 0))
	var closest = local.distance_to(crossing)
	for road in _streets:
		var near = Geometry2D.get_closest_point_to_segment(local, road.a, road.b)
		closest = minf(closest, local.distance_to(near))
	return closest

static func reserved(local: Vector2, padding: float) -> bool:
	if not Rect2(-78, -75, 185, 150).grow(padding).has_point(local): return false
	if water_distance(local) < 1.5 + padding: return true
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
	if free_site(world, SIGN, Vector2(4, 2)):
		places.signboard(parent, seat(world, SIGN) + Vector3.UP * 2.2, "Millbrook", 0, 4, "settlement_entrance")
	build_crossing(world, parent)
	build_waterwheel(world, parent)

static func build_crossing(world, parent: Node3D) -> void:
	var center = Vector2(65.5, 0.0)
	if not free_site(world, center, Vector2(10, 3.5)): return
	var bridge = Node3D.new()
	bridge.name = "MillFootbridge"
	parent.add_child(bridge)
	bridge.position = Vector3(center.x, BRIDGE_TOP, center.y)
	var timber = Builds.world_surface("timber", "#92704e")
	Builds.box(bridge, Vector3(0, -0.15, 0), Vector3(10, 0.3, 2.8), timber, true).name = "BridgeDeck"
	for side in [-1.0, 1.0]:
		var landing: Vector3 = bridge.to_global(Vector3(side * (5.0), 0, 0))
		var shore: Vector3 = bridge.to_global(Vector3(side * (5.0 + 3.0), 0, 0))
		var wet := preload("res://scripts/water_profile.gd").liquid_at(Vector2(shore.x, shore.z))
		shore.y = world.surface_height_at(shore.x, shore.z)
		if wet.is_empty() or shore.y >= float(wet.height):
			preload("res://scripts/road_crossings.gd").build_approach(bridge, world, shore, landing, timber, 2.8)
	for x in range(-4, 5):
		Builds.box(bridge, Vector3(x * 1.03, 0, 0), Vector3(1, 0.06, 2.74), timber)
	for edge in [-1.36, 1.36]:
		for x in [-4.6, 0, 4.6]:
			Builds.box(bridge, Vector3(x, 0.46, edge), Vector3(0.16, 1.08, 0.16), timber, true)
		Builds.box(bridge, Vector3(0, 0.88, edge), Vector3(9.4, 0.15, 0.16), timber, true)

static func build_waterwheel(world, parent: Node3D) -> void:
	var wall_plot: Dictionary = _plots[3]
	var front = Vector2(sin(wall_plot.heading), cos(wall_plot.heading))
	var wall: Vector2 = wall_plot.p + front * (wall_plot.d * 0.5)
	var wall_x: float = wall.x - front.y * (WHEEL_CENTER.y - wall.y) / front.x
	var axle_start = WHEEL_CENTER.x - 0.9
	var axle_end = wall_x + 0.4
	var axle_mid = (axle_start + axle_end) * 0.5
	var clearance = Rect2(Vector2(axle_start, WHEEL_CENTER.y - 2.8), Vector2(axle_end - axle_start, 5.6))
	if not free_site(world, clearance.get_center(), clearance.size): return
	var wheel = Node3D.new()
	wheel.name = "MillWaterwheel"
	parent.add_child(wheel)
	wheel.position = Vector3(WHEEL_CENTER.x, WATER_LEVEL + 2.64, WHEEL_CENTER.y)
	var oak = Builds.world_surface("timber", "#624735")
	var paddles = Builds.world_surface("timber", "#ad8355")
	var metal = Builds.mat("#594741", 0.45)
	var axle = Builds.cyl(wheel, Vector3(axle_mid - WHEEL_CENTER.x, 0, 0), 0.17, axle_end - axle_start, oak)
	axle.name = "MillAxle"
	axle.rotation.z = PI / 2.0
	var hub = Builds.cyl(wheel, Vector3.ZERO, 0.35, 1.62, metal)
	hub.rotation.z = PI / 2.0
	for i in range(16):
		var angle = TAU * float(i) / 16.0
		var rim = Vector3(0, cos(angle), sin(angle)) * WHEEL_RIM_RADIUS
		for side in [-0.57, 0.57]:
			var rim_piece = Builds.box(wheel, rim + Vector3.RIGHT * side, Vector3(0.16, 0.23, 1.03), oak)
			rim_piece.rotation.x = angle
		Builds.box(wheel, rim, Vector3(WHEEL_WIDTH, 0.1, PADDLE_DEPTH), paddles).rotation.x = angle + PI / 2.0
		if i % 2 == 0:
			Builds.box(wheel, rim * 0.52, Vector3(0.21, 2.45, 0.17), oak).rotation.x = angle
	Builds.merge_colored(wheel)
	var turn = wheel.create_tween().set_loops()
	turn.tween_property(wheel, "rotation:x", TAU, 11.0).from(0.0)
	var pier = Builds.world_surface("stone", "#7c7763")
	Builds.box(parent, Vector3(wall_x - 0.37, GRADE - 0.12, WHEEL_CENTER.y), Vector3(0.65, 3.5, 1.3), pier, true)

static func residents() -> Array:
	return [
		["resident_2", "Linden Brook", 0, "merchant", "dwarf"],
		["merchant", "Ari Brook", 1, "merchant", "human"],
		["smith", "Fenna Brook", 2, "smith", "elf"],
		["resident_3", "Bram Millward", 3, "neighbor", "orc"],
		["resident_4", "Mira Crumb", 4, "merchant", "smallfolk"],
		["resident_6", "Tamsin Millward", 5, "neighbor", "elf"],
		["resident_7", "Nella Appleby", 6, "gardener", "dwarf"],
		["resident_8", "Corin Brook", 7, "neighbor", "orc"],
		["resident_9", "Edda Threadwell", 8, "neighbor", "smallfolk"],
		["resident_11", "Sylva Seedwell", 9, "neighbor", "elf"]
	]

static func furnish_mill(parent: Node3D, width: float, depth: float) -> void:
	var stone = Builds.world_surface("stone", "#858174")
	var timber = Builds.world_surface("timber", "#79563e")
	var local = Vector3(-width * 0.25, 0, -depth * 0.27)
	var millstone = Node3D.new()
	millstone.name = "GrainMillstone"
	millstone.position = local
	parent.add_child(millstone)
	Builds.cyl(millstone, Vector3(0, 0.38, 0), 0.88, 0.74, timber, true)
	Builds.cyl(millstone, Vector3(0, 0.92, 0), 0.98, 0.39, stone, true)
	Builds.cyl(millstone, Vector3(0, 1.55, 0), 0.11, 0.92, timber)
	Builds.box(millstone, Vector3(0, 2.05, 0), Vector3(0.8, 0.22, 0.78), timber)
	var props = preload("res://scripts/world_overhaul.gd")
	for z in [-1.5, -0.6, 0.4]:
		props.fit(millstone, "qprop_bag", Vector3(1.2, 0.01, z), Vector3(0.57, 0.71, 0.58))
