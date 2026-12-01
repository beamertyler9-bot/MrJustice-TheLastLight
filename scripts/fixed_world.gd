extends RefCounted

const PATH = "res://assets/world/fixed/"
const TERRAIN_PLANS := {
	"brindlewick": [preload("res://scripts/brindlewick_masterplan.gd"), Vector2(135, 140)],
	"bellcrown": [preload("res://scripts/bellcrown_masterplan.gd"), Vector2(150, 150)],
	"frostharbor": [preload("res://scripts/frostharbor_masterplan.gd"), Vector2(79, 110)],
	"fizzbridge": [preload("res://scripts/fizzbridge_masterplan.gd"), Vector2(82, 80)],
	"grahamglen": [preload("res://scripts/grahamglen_masterplan.gd"), Vector2(69, 83)],
	"ironbell": [preload("res://scripts/ironbell_masterplan.gd"), Vector2(100, 100)],
	"reedford": [preload("res://scripts/reedford_masterplan.gd"), Vector2(79, 67)],
	"millbrook": [preload("res://scripts/millbrook_masterplan.gd"), Vector2(107, 75)],
	"sunspire": [preload("res://scripts/sunspire_masterplan.gd"), Vector2(113, 101)],
	"oasisrest": [preload("res://scripts/oasisrest_masterplan.gd"), Vector2(75, 75)],
	"saffroncross": [preload("res://scripts/saffroncross_masterplan.gd"), Vector2(82, 76)],
	"prismarion": [preload("res://scripts/prismarion_masterplan.gd"), Vector2(146, 105)],
	"alderhaven": [preload("res://scripts/alderhaven_masterplan.gd"), Vector2(215, 190)]
}
static var _terrain_grid: Dictionary = {}
static var _terrain_bounds: Dictionary = {}
static var _map: Dictionary = {}
static var _heights := PackedByteArray()
static var _height_scale := 1.0 / 64.0
static var _sectors: Dictionary = {}
static var _order: Array = []
static var _cliffs: Dictionary = {}
static var _feature_grid: Dictionary = {}
static var _road_grid: Dictionary = {}
static var _gate_grid: Dictionary = {}
static var _reserve_grid: Dictionary = {}
static var _region_grid: Dictionary = {}
static var _region_centers: Array[Vector2] = []
static var _alderhaven_center := Vector2.INF
static var _alderhaven_floor := 0.0
const STREAM_HEIGHTS := "res://assets/world/fixed/stream-heights.bin"
static var _stream_heights: Dictionary = {}
static var _stream_heights_loaded := false

static func stream_height(slot: Vector2i) -> float:
	if not _stream_heights_loaded:
		_stream_heights_loaded = true
		_load()
		var file := FileAccess.open_compressed(STREAM_HEIGHTS, FileAccess.READ)
		if file != null:
			var data: Variant = file.get_var()
			if data is Dictionary: _stream_heights = data
	var point := Vector2(slot) * 3.0
	if _stream_heights.is_empty(): return height_at(point)
	var sample := slot - Vector2i(_map.origin / 3.0)
	var width: int = _map.width
	if sample.x < 0 or sample.y < 0 or sample.x >= width - 1 or sample.y >= int(_map.height) - 1:
		return height_at(point)
	var key := Vector2i((Vector2(slot) / 16.0).floor())
	if _stream_heights.has(key):
		var local := slot - key * 16
		var page: PackedFloat32Array = _stream_heights[key]
		return page[local.y * 16 + local.x]
	return -128.0 + _heights.decode_u16((sample.y * width + sample.x) * 2) * _height_scale

static func needs_stream_height_page(key: Vector2i) -> bool:
	_load()
	if preload("res://scripts/road_surface.gd").has_height_page(key): return true
	if preload("res://scripts/local_roadbed_fits.gd").has_height_page(key): return true
	for offset in [Vector2i.ZERO, Vector2i(45, 0), Vector2i(0, 45), Vector2i(45, 45)]:
		if _terrain_grid.has(Vector2i((Vector2(key * 48 + offset) / 128.0).floor())): return true
	return false
static func _load() -> void:
	if not _map.is_empty(): return
	_map = FileAccess.open(PATH + "map.bin", FileAccess.READ).get_var()
	_height_scale = float(_map.get("scale", 1.0 / 64.0))
	_heights = FileAccess.get_file_as_bytes(PATH + "heightfield.bin")
	assert(_heights.size() == int(_map.width) * int(_map.height) * 2, "Incomplete fixed world height field")
	if _map.get("rebuilt_atlas", false):
		_alderhaven_center = _map.nodes.alderhaven
		_alderhaven_floor = _original_height(_alderhaven_center)
		preload("res://scripts/alderhaven_masterplan.gd").configure(_alderhaven_center, _alderhaven_floor)
		preload("res://scripts/brindlewick_masterplan.gd").configure(_map.nodes.brindlewick, _original_height(_map.nodes.brindlewick))
		preload("res://scripts/bellcrown_masterplan.gd").configure(_map.nodes.bellcrown, _original_height(_map.nodes.bellcrown), _map.cliffs)
	else:
		for site in _map.sites:
			if str(site.id) == "alderhaven":
				site.pos += preload("res://scripts/alderhaven_masterplan.gd").ORIGIN_OFFSET
				site.clearance = 150.0
				_map.nodes["alderhaven"] = site.pos
				_alderhaven_center = site.pos
				_alderhaven_floor = _original_height(site.pos)
				preload("res://scripts/alderhaven_masterplan.gd").configure(site.pos, _alderhaven_floor)
				break
		var brindle = preload("res://scripts/brindlewick_masterplan.gd")
		brindle.configure(_map.nodes.brindlewick, _original_height(_map.nodes.brindlewick))
		_map.roads = brindle.reroute(_map.roads)
		var bell = preload("res://scripts/bellcrown_masterplan.gd")
		for site in _map.sites:
			if site.id == "bellcrown":
				site.pos += bell.ORIGIN_OFFSET; site.clearance = 110.0; _map.nodes.bellcrown = site.pos
				bell.configure(site.pos, _original_height(site.pos), _map.cliffs)
		_map.roads = bell.reroute(_map.roads)
		_map.roads = preload("res://scripts/frostharbor_masterplan.gd").reroute(_map.roads)
		_map.roads = preload("res://scripts/fizzbridge_masterplan.gd").reroute(_map.roads)
		_map.roads = preload("res://scripts/grahamglen_masterplan.gd").reroute(_map.roads)
		_map.roads = preload("res://scripts/ironbell_masterplan.gd").reroute(_map.roads)
		_map.roads = preload("res://scripts/reedford_masterplan.gd").reroute(_map.roads)
		_map.roads = preload("res://scripts/millbrook_masterplan.gd").reroute(_map.roads)
		_map.roads = preload("res://scripts/sunspire_masterplan.gd").reroute(_map.roads)
		_map.roads = preload("res://scripts/oasisrest_masterplan.gd").reroute(_map.roads)
		_map.roads = preload("res://scripts/saffroncross_masterplan.gd").reroute(_map.roads)
		_map.roads = preload("res://scripts/prismarion_masterplan.gd").reroute(_map.roads)
		_rebuild_fizzpeak_route()
	for id in TERRAIN_PLANS:

		var entry: Array = TERRAIN_PLANS[id]
		var center: Vector2 = _map.nodes[id] if id in ["alderhaven", "brindlewick", "bellcrown"] else entry[0].CENTER
		var extent: Vector2 = entry[1]
		var bounds := Rect2(center - extent, extent * 2)
		_terrain_bounds[id] = bounds
		var first := Vector2i((bounds.position / 128.0).floor())
		var last := Vector2i((bounds.end / 128.0).floor())
		for z in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var key := Vector2i(x, z)
				if not _terrain_grid.has(key): _terrain_grid[key] = []
				_terrain_grid[key].append(id)
	for c in _map.cliffs:
		_cliffs[c.id] = c
		for z in range(floori((c.pos.y - 140) / 128), ceili((c.pos.y + 140) / 128) + 1):
			for x in range(floori((c.pos.x - 140) / 128), ceili((c.pos.x + 140) / 128) + 1):
				var key = Vector2i(x, z)
				if not _feature_grid.has(key): _feature_grid[key] = []
				_feature_grid[key].append(c)
	_fit_fizzpeak_approach()
	_align_bridge_roads()
	for site in _map.sites:
		var reach := maxf(float(site.clearance), 365.0 if site.id in ["bellcrown", "alderhaven"] else 256.0) + 16.0
		var first := Vector2i(((site.pos - Vector2.ONE * reach) / 128.0).floor())
		var last := Vector2i(((site.pos + Vector2.ONE * reach) / 128.0).floor())
		for z in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				_reserve_grid.get_or_add(Vector2i(x, z), []).append(site)
	for r in _map.roads:
		var bounds: Rect2 = r.bounds.grow(4)
		for z in range(floori(bounds.position.y / 128), floori(bounds.end.y / 128) + 1):
			for x in range(floori(bounds.position.x / 128), floori(bounds.end.x / 128) + 1):
				var key = Vector2i(x, z)
				if not _road_grid.has(key): _road_grid[key] = []
				_road_grid[key].append(r)
	for p in _map.gates.values():
		for z in range(floori((p.y - 45) / 128), floori((p.y + 45) / 128) + 1):
			for x in range(floori((p.x - 45) / 128), floori((p.x + 45) / 128) + 1):
				var key = Vector2i(x, z)
				if not _gate_grid.has(key): _gate_grid[key] = []
				_gate_grid[key].append(p)
	for region in _map.regions:
		var first_point: Vector2 = region.polygon[0]
		var extent := Rect2(first_point, Vector2.ZERO)
		var center := Vector2.ZERO
		for p in region.polygon:
			extent = extent.expand(p)
			center += p
		_region_centers.append(center / region.polygon.size())
		var first := Vector2i((extent.position / 256.0).floor())
		var last := Vector2i((extent.end / 256.0).floor())
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var key := Vector2i(x, y)
				if not _region_grid.has(key): _region_grid[key] = []
				_region_grid[key].append(region)

static func _rebuild_fizzpeak_route() -> void:
	const route_path := "res://assets/world/fizzpeak_terrain_route.json"
	if not FileAccess.file_exists(route_path): return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(route_path))
	if not data is Dictionary or data.get("points", []).size() < 2: return
	_map.roads = _map.roads.filter(func (road): return road.name != "Fizzpeak summit trail")
	for index in range(data.points.size() - 1):
		var pair: Array = data.points[index]
		var next: Array = data.points[index + 1]
		var a := Vector2(pair[0], pair[1])
		var b := Vector2(next[0], next[1])
		_map.roads.append({
			"name": "Fizzpeak summit trail", "kind": "trail", "a": a, "b": b,
			"ah": _original_height(a), "bh": _original_height(b),
			"bounds": Rect2(a, Vector2.ZERO).expand(b).grow(12.0)
		})

static func _align_bridge_roads() -> void:
	var layouts := preload("res://scripts/bridge_road_layout.gd").layouts()
	if layouts.is_empty(): return
	var roads: Array = _map.roads
	var result := []
	var index := 0
	while index < roads.size():
		var road: Dictionary = roads[index]
		var layout: Dictionary = layouts.get(road.name, {})
		if not layout.is_empty() and road.a.is_equal_approx(layout.points[0]):
			var stop := index
			while stop < roads.size() and roads[stop].name == road.name:
				if roads[stop].b.is_equal_approx(layout.points[-1]): break
				stop += 1
			if stop < roads.size() and roads[stop].name == road.name:
				for i in range(layout.points.size() - 1):
					var a: Vector2 = layout.points[i]
					var b: Vector2 = layout.points[i + 1]
					var segment := road.duplicate()
					segment.merge({"a": a, "b": b, "ah": _original_height(a), "bh": _original_height(b),
						"bounds": Rect2(a, Vector2.ZERO).expand(b).grow(12.0)}, true)
					result.append(segment)
				index = stop + 1
				continue
		result.append(road)
		index += 1
	_map.roads = result



static func _fizzpeak_approach_point(p: Vector2) -> Vector2:
	var influence := 1.0 - smoothstep(5.0, 33.0, p.distance_to(Vector2(73, 1011)))
	return p + Vector2(2.85, -5.1) * influence

static func _fit_fizzpeak_approach() -> void:
	for road in _map.roads:
		if road.name != "Fizzpeak summit trail": continue
		var a: Vector2 = _fizzpeak_approach_point(road.a)
		var b: Vector2 = _fizzpeak_approach_point(road.b)
		if a == road.a and b == road.b: continue
		road.a = a
		road.b = b
		road.ah = _original_height(a)
		road.bh = _original_height(b)
		road.bounds = Rect2(a, Vector2.ZERO).expand(b).grow(12.0)

static func rebuilt() -> bool:
	_load()
	return _map.get("rebuilt_atlas", false)

static func metadata() -> Dictionary:
	_load(); return _map.duplicate(true)
static func town_plots(id: String) -> Array:
	_load(); return _map.town_plots.get(id, []).duplicate(true)
static func deep_plan(id: String) -> Dictionary:
	_load(); return _map.deep_plans.get(id, {}).duplicate(true)
static func gates() -> Dictionary:
	_load(); return _map.gates.duplicate(true)
static func spawn() -> Vector2:
	_load()
	if bool(ProjectSettings.get_setting("application/config/brindlewick_preview", false)):
		return _map.nodes.brindlewick + Vector2(13, 72)
	if bool(ProjectSettings.get_setting("application/config/alderhaven_preview", false)):
		return _alderhaven_center + Vector2(0, 112)
	return _map.spawn
static func wizard_anchor() -> Vector2:
	_load(); return _map.wizard_tower
static func service_points(kind: String) -> Dictionary:
	_load(); return _map.get(kind, {}).duplicate(true)
static func settlement_terrain_bounds() -> Dictionary:
	_load()
	return _terrain_bounds.duplicate()

static func height_at(p: Vector2) -> float:
	return preload("res://scripts/local_roadbed_fits.gd").height_at(p, height_without_local_roadbed)

static func height_without_local_roadbed(p: Vector2) -> float:
	return terrain_height_without_road_relief(p) + preload("res://scripts/road_surface.gd").height_offset(p)

static func terrain_height_without_road_relief(p: Vector2) -> float:
	_load()
	var height := _original_height(p)
	var cell := Vector2i((p / 128.0).floor())
	if not _terrain_grid.has(cell): return height
	for id in _terrain_grid[cell]:
		if id == "alderhaven":
			height = TERRAIN_PLANS[id][0].terrain_height(p, height, _alderhaven_center, _alderhaven_floor)
		else:
			height = TERRAIN_PLANS[id][0].terrain_height(p, height)
	return height

static func terrain_adjustment(p: Vector2) -> float:
	return height_at(p) - _original_height(p)

static func _original_height(p: Vector2) -> float:
	var q = (p - _map.origin) / 3.0
	q.x = clampf(q.x, 0, int(_map.width) - 1.001); q.y = clampf(q.y, 0, int(_map.height) - 1.001)
	var x = floori(q.x); var z = floori(q.y); var u = q.x - x; var v = q.y - z; var index = (z * int(_map.width) + x) * 2
	var a = _heights.decode_u16(index); var b = _heights.decode_u16(index + 2)
	var c = _heights.decode_u16(index + int(_map.width) * 2); var d = _heights.decode_u16(index + int(_map.width) * 2 + 2)
	var h = lerpf(lerpf(a, b, u), lerpf(c, d, u), v)
	return -128.0 + h * _height_scale
static func bounds() -> Rect2:
	_load(); return Rect2(_map.origin, Vector2(int(_map.width) - 1, int(_map.height) - 1) * 3)
static func contains(p: Vector2) -> bool:
	_load(); return Rect2(_map.origin, Vector2(int(_map.width) - 1, int(_map.height) - 1) * 3).has_point(p)
static func chunk_extent() -> Rect2i:
	_load()
	return Rect2i(Vector2i((_map.origin / 48).floor()), Vector2i(ceili((int(_map.width) - 1) * 3.0 / 48), ceili((int(_map.height) - 1) * 3.0 / 48)) + Vector2i.ONE)
static func chunk(key: Vector2i) -> Dictionary:
	return _chunk_record(key).duplicate(true)
static func _chunk_record(key: Vector2i) -> Dictionary:
	_load(); var sector = Vector2i(floori(key.x / 32.0), floori(key.y / 32.0))
	if not _sectors.has(sector):
		var path = PATH + "sector_%d_%d.bin" % [sector.x, sector.y]
		if not FileAccess.file_exists(path): return {}
		if _order.size() >= 4: _sectors.erase(_order.pop_front())
		_sectors[sector] = FileAccess.open(path, FileAccess.READ).get_var(); _order.append(sector)
	return _sectors[sector].get(key, {})
static func cover_tile(index: int) -> Array:
	_load(); return _map.ground_tiles[index]
static func cliff(id: String) -> Dictionary:
	_load(); return _cliffs.get(id, {}).duplicate(true)
static func cliff_at(p: Vector2) -> Dictionary:
	_load()
	for c in _feature_grid.get(Vector2i(floori(p.x / 128), floori(p.y / 128)), []):
		if c.pos.distance_to(p) < 1: return c.duplicate(true)
	return {}
static func cliff_paint(p: Vector2) -> float:
	_load(); var strength = 0.0
	for c in _feature_grid.get(Vector2i(floori(p.x / 128), floori(p.y / 128)), []):
		var q = (p - c.pos).rotated(c.yaw); var back = -q.y
		var mask = (1 - smoothstep(35, 57, absf(q.x))) * smoothstep(2, 9, back) * (1 - smoothstep(55, 88, back))
		mask = maxf(mask, (1 - smoothstep(3.5, 7, absf(q.x))) * smoothstep(-2, 1, back) * (1 - smoothstep(7, 11, back)))
		strength = maxf(strength, mask)
	return strength
static func region_at(p: Vector2) -> int:
	_load()
	for region in _region_grid.get(Vector2i((p / 256.0).floor()), []):
		if Geometry2D.is_point_in_polygon(p, region.polygon): return region.id
	var nearest := INF
	var selected := 9
	for i in _region_centers.size():
		var distance := p.distance_squared_to(_region_centers[i])
		if distance < nearest:
			nearest = distance
			selected = _map.regions[i].id
	return selected
static func roads_in_cell(key: Vector2i) -> Array:
	_load()
	return _road_grid.get(key, [])

static func path_distance(p: Vector2) -> float:
	_load(); var best = minf(preload("res://scripts/alderhaven_masterplan.gd").path_distance(p), preload("res://scripts/brindlewick_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/bellcrown_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/frostharbor_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/fizzbridge_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/grahamglen_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/ironbell_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/reedford_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/millbrook_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/sunspire_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/oasisrest_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/saffroncross_masterplan.gd").path_distance(p))
	best = minf(best, preload("res://scripts/prismarion_masterplan.gd").path_distance(p))
	for r in _road_grid.get(Vector2i(floori(p.x / 128), floori(p.y / 128)), []): best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, r.a, r.b)))
	return best
static func liquid_at(p: Vector2) -> bool:
	return not load("res://scripts/water_profile.gd").liquid_at(p).is_empty()
static func reserved(p: Vector2, padding: float = 0) -> bool:
	_load()
	var sites: Array = _reserve_grid.get(Vector2i((p / 128.0).floor()), []) if padding <= 16.0 else _map.sites
	for s in sites:
		if s.id == "prismarion":
			if preload("res://scripts/prismarion_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "saffroncross":
			if preload("res://scripts/saffroncross_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "oasisrest":
			if preload("res://scripts/oasisrest_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "sunspire":
			if preload("res://scripts/sunspire_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "millbrook":
			if preload("res://scripts/millbrook_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "reedford":
			if preload("res://scripts/reedford_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "ironbell":
			if preload("res://scripts/ironbell_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "grahamglen":
			if preload("res://scripts/grahamglen_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "fizzbridge":
			if preload("res://scripts/fizzbridge_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "frostharbor":
			if preload("res://scripts/frostharbor_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "bellcrown":
			if preload("res://scripts/bellcrown_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "brindlewick":
			if preload("res://scripts/brindlewick_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		if s.id == "alderhaven":
			if preload("res://scripts/alderhaven_masterplan.gd").reserved(p - s.pos, padding): return true
			continue
		var q = (p - s.pos).abs()
		if maxf(q.x, q.y) < s.clearance + padding: return true
	for c in _feature_grid.get(Vector2i(floori(p.x / 128), floori(p.y / 128)), []):
		var q = (p - c.pos).rotated(c.yaw)
		if absf(q.x) < c.width + padding and q.y > -c.depth - padding and q.y < 12 + padding: return true
	for at in _gate_grid.get(Vector2i(floori(p.x / 128), floori(p.y / 128)), []):
		if p.distance_to(at) < 14 + padding: return true
	for group in _map.sky:
		if p.distance_to(group.lower_pos) < 12 + padding: return true
	var castle = (p - _map.nodes.blackthornkeep)
	return (absf(castle.x) < 85 + padding and absf(castle.y) < 83 + padding) or (absf(castle.x) < 16 + padding and castle.y > 30 and castle.y < 170 + padding)



static func cover_count(key: Vector2i, quality: int) -> int:
	var record = _chunk_record(key)
	if not record.has("cover_patches"): return [19, 58, 88][quality]
	var count = 0
	for encoded in record.cover_patches:
		if posmod(int(encoded), 128) < [22, 74, 96][quality]: count += 1
	return count
static func cover_record(key: Vector2i, index: int, tile: int = 0, include_blades: bool = true) -> Dictionary:
	var saved = _chunk_record(key)
	if not saved.has("cover_patches"): return cover_tile(tile)[index]
	var encoded = int(saved.cover_patches[index]); var patch = posmod(encoded, 128); var source_key = Vector2i(encoded / 32768 - 64, posmod(encoded / 128, 256) - 96)
	var original: Dictionary = cover_tile(posmod(source_key.x * 7 + source_key.y * 11, 16))[patch]
	var result = original.duplicate()
	result.decor = original.decor.duplicate(true)
	if include_blades: result.blades = original.blades.duplicate(true)
	else: result.blades = []
	var origin = Vector2(source_key) * 48; var offset = Vector2(key) * 48
	var conversion = load("res://scripts/compact_geography.gd")
	result.center = conversion.point(origin + original.center) - offset
	var stable_ids = []
	for kind in ["blades", "decor"]:
		for row in result[kind]:
			var old = Vector2(row[0], row[1]); var p = conversion.point(origin + old) - offset
			if kind == "decor": stable_ids.append("ground_stone_%d_%d_%d_%d" % [source_key.x, source_key.y, roundi(old.x * 256), roundi(old.y * 256)])
			row[0] = p.x; row[1] = p.y
	result.pebble_ids = stable_ids
	return result


static func tree_ground(point: Vector2, height: float, region: int) -> bool:
	if height > (315.0 if region == 9 else 465.0) or height < 7.0: return false
	var slope := maxf(absf(height_at(point + Vector2(5.0, 0.0)) - height),
		absf(height_at(point + Vector2(0.0, 5.0)) - height))
	return slope < 3.7
