extends RefCounted

const WATER = preload("res://scripts/water_profile.gd")
const CELL := 48.0
const PIXELS := 32
const PAD := 1
const SLOT := PIXELS + PAD * 2
const PAGE_COLUMNS := 56
const ATLAS_PATH := "res://assets/world/backdrop/road-surface.res"

static var surface: Resource
static var _grid: Image
static var _ink: Image
static var _extent: Rect2i
static var _has_grade := false
static var _bed: Image

static func _load_atlas() -> void:
	if surface != null or not ResourceLoader.exists(ATLAS_PATH): return
	surface = load(ATLAS_PATH)
	_extent = surface.get_meta("extent")
	_grid = surface.get_meta("grid").get_image()
	_ink = surface.get_meta("ink").get_image()
	_has_grade = surface.get_meta("has_grade", false)
	if surface.has_meta("bed"):
		var bed_texture: Texture2D = surface.get_meta("bed")
		_bed = bed_texture.get_image()

static func configure(material: ShaderMaterial) -> void:
	_load_atlas()
	if surface == null: return
	material.set_shader_parameter("road_grid", surface.get_meta("grid"))
	material.set_shader_parameter("road_ink", surface.get_meta("ink"))
	var wear: Texture2D = surface.get_meta("wear") if surface.has_meta("wear") else null
	material.set_shader_parameter("road_wear_atlas", wear)
	material.set_shader_parameter("paint_road_wear", wear != null)
	material.set_shader_parameter("road_domain_origin", Vector2(_extent.position))
	material.set_shader_parameter("road_domain_size", Vector2(_extent.size))
	material.set_shader_parameter("road_page_size", surface.get_meta("ink_size"))
	material.set_shader_parameter("paint_world_roads", true)

static func on_road(point: Vector2) -> bool:
	if _grid == null: return false
	var cell := Vector2i((point / CELL).floor())
	if not _extent.has_point(cell): return false
	var page: Color = _grid.get_pixelv(cell - _extent.position)
	if page.r8 == 0: return false
	var pixel := Vector2i(((point / CELL - Vector2(cell)) * PIXELS).floor()) + Vector2i.ONE * PAD
	pixel += Vector2i(page.r8 - 1, page.g8 - 1) * SLOT
	return _ink.get_pixelv(pixel).r > 0.53

static func height_offset(point: Vector2) -> float:
	_load_atlas()
	if not _has_grade: return 0.0
	var cell := Vector2i((point / CELL).floor())
	if not _extent.has_point(cell): return 0.0
	var page := _grid.get_pixelv(cell - _extent.position)
	if page.r8 == 0: return 0.0
	var sample_at := (point / CELL - Vector2(cell)) * PIXELS + Vector2.ONE * (PAD - 0.5)
	var texel := Vector2i(sample_at.floor())
	var fraction := sample_at - Vector2(texel)
	texel += Vector2i(page.r8 - 1, page.g8 - 1) * SLOT
	var a := lerpf(_ink.get_pixelv(texel).a8, _ink.get_pixelv(texel + Vector2i.RIGHT).a8, fraction.x)
	var b := lerpf(_ink.get_pixelv(texel + Vector2i.DOWN).a8, _ink.get_pixelv(texel + Vector2i.ONE).a8, fraction.x)
	var wear := (lerpf(a, b, fraction.y) - 128.0) / 360.0
	if _bed == null: return wear
	var top := lerpf(_bed.get_pixelv(texel).r, _bed.get_pixelv(texel + Vector2i.RIGHT).r, fraction.x)
	var bottom := lerpf(_bed.get_pixelv(texel + Vector2i.DOWN).r, _bed.get_pixelv(texel + Vector2i.ONE).r, fraction.x)
	return wear + lerpf(top, bottom, fraction.y)

static func has_height_page(key: Vector2i) -> bool:
	_load_atlas()
	return _has_grade and _extent.has_point(key) and _grid.get_pixelv(key - _extent.position).r8 != 0

static func network(atlas) -> Array:
	var plans: Dictionary = load("res://scripts/fixed_world.gd").TERRAIN_PLANS
	var roads := []
	var capital_plans := {}
	for id in ["alderhaven", "bellcrown"]:
		var path := "res://scripts/alderhaven_riverplan.gd" if id == "alderhaven" else "res://scripts/bellcrown_capital.gd"
		if ResourceLoader.exists(path):
			capital_plans[id] = load(path)
	for r in atlas.roads():
		var width := 3.35 if r.kind == "road" else (2.55 if r.kind == "castle_path" else 1.85)
		roads.append({"a": r.a, "b": r.b, "half": width, "wagon": r.kind == "road",
			"stone": 0.63 if r.kind == "castle_path" else 0.0, "bed": true,
			"mountain": r.name == "Fizzpeak summit trail" or r.kind == "castle_path"})
	for site in atlas.sites():
		var center: Vector2 = site.pos
		if plans.has(site.id):
			for r in plans[site.id][0].streets():
				var width := float(r.width) * 0.5
				var kind: String = r.get("kind", "lane")
				var stone := 0.0
				if site.kind == "city":
					stone = 0.98 if kind == "spine" or width >= 3.5 else (0.88 if kind != "walk" else 0.6)
				roads.append({"a": center + r.a, "b": center + r.b, "half": width, "stone": stone, "bed": true, "built_up": true})
			if site.id in ["fizzbridge", "grahamglen", "ironbell", "reedford", "millbrook", "sunspire", "oasisrest", "saffroncross", "prismarion"]:
				for court in plans[site.id][0].courts():
					var start := _point(court.entry[0])
					var end := _point(court.entry[1])
					if site.id == "sunspire" and court.kind == "water": end = Vector2(47, 1)
					roads.append({"a": center + start, "b": center + end, "half": 1.6})
			if capital_plans.has(site.id):
				for place in capital_plans[site.id].places():
					if place.kind not in ["market", "plaza"]: continue
					var span := Vector2(place.size.x * 0.5, 0)
					roads.append({"a": center + place.p - span, "b": center + place.p + span,
						"half": place.size.y * 0.5, "plaza": true, "stone": 0.91})
		elif site.kind in ["town", "city"]:
			var arm := float(site.clearance) - 0.1
			for axis in [Vector2.RIGHT, Vector2.DOWN]:
				roads.append({"a": center - axis * arm, "b": center + axis * arm, "half": 2.9})
	roads.append_array([
		{"a": atlas.nodes.brindlewick + Vector2(-11, 0), "b": atlas.nodes.brindlewick + Vector2(11, 0), "half": 10.5, "plaza": true, "stone": 0.82},
		{"a": atlas.nodes.frostharbor + Vector2(-10.5, -12), "b": atlas.nodes.frostharbor + Vector2(10.5, -12), "half": 10.0, "plaza": true, "stone": 0.82},
		{"a": atlas.nodes.fizzbridge + Vector2(-12, -8), "b": atlas.nodes.fizzbridge + Vector2(12, -8), "half": 16.0, "plaza": true, "stone": 0.82},
		{"a": atlas.nodes.grahamglen + Vector2(-12, -12), "b": atlas.nodes.grahamglen + Vector2(12, -12), "half": 12.0, "plaza": true, "stone": 0.82},
	])
	if not capital_plans.has("bellcrown"):
		_add_plaza(roads, atlas.nodes.bellcrown, Vector2(27, 28))
	if not capital_plans.has("alderhaven"):
		_add_plaza(roads, atlas.nodes.alderhaven, Vector2(16, 17))
	elif capital_plans.alderhaven.gates().size() > 2:
		var origin: Vector2 = atlas.nodes.alderhaven
		roads.append({"a": origin + Vector2(-111, 36), "b": origin + Vector2(-113, 44), "half": 1.55, "stone": 0.55})
		roads.append({"a": origin + Vector2(-118, 44), "b": origin + Vector2(-108, 44), "half": 1.4, "stone": 0.55})
	for lane in [
		["brindlewick", Vector2(35, 32), Vector2(58, 32), 1.25],
		["brindlewick", Vector2(58, 32), Vector2(58, 27), 1.25],
		["brindlewick", Vector2(33, -30), Vector2(33, -24), 1.6],
		["sunspire", Vector2(-34, 15), Vector2(-20, 15), 6.5],
		["sunspire", Vector2(-71, -31), Vector2(-65, -28), 4.0],
		["oasisrest", Vector2(-23, -36), Vector2(-17, -36), 3.5],
		["saffroncross", Vector2(2, 18), Vector2(12, 18), 6.0],
		["saffroncross", Vector2(-43, 3), Vector2(-36, 3), 4.5],
	]:
		var origin: Vector2 = atlas.nodes[lane[0]]
		roads.append({"a": origin + lane[1], "b": origin + lane[2], "half": lane[3]})
	return roads

static func _add_plaza(roads: Array, center: Vector2, extent: Vector2) -> void:
	var arm := Vector2(extent.x, 0)
	roads.append({"a": center - arm, "b": center + arm, "half": extent.y, "plaza": true, "stone": 0.82})

static func _point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])

static func bake(atlas) -> Resource:
	var fixed = load("res://scripts/fixed_world.gd")
	var domain: Rect2i = fixed.chunk_extent()
	var ground: Callable = fixed.terrain_height_without_road_relief
	var roads := network(atlas)
	var cells := {}
	for road in roads:
		if road.get("bed", false): prepare_bed(road, ground)
		var bounds := Rect2(road.a, Vector2.ZERO).expand(road.b).grow(road.half + 5.6)
		road["paint_bounds"] = bounds
		var first := Vector2i((bounds.position / CELL).floor()).max(domain.position)
		var last := Vector2i((bounds.end / CELL).floor()).min(domain.end - Vector2i.ONE)
		for z in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var cell := Vector2i(x, z)
				if not cells.has(cell): cells[cell] = []
				cells[cell].append(road)
	var grid := Image.create_empty(domain.size.x, domain.size.y, false, Image.FORMAT_RGBA8)
	var rows := ceili(float(cells.size()) / PAGE_COLUMNS)
	var ink := Image.create_empty(PAGE_COLUMNS * SLOT, rows * SLOT, false, Image.FORMAT_RGBA8)
	var weathering := Image.create_empty(ink.get_width(), ink.get_height(), false, Image.FORMAT_RGB8)
	var bed := Image.create_empty(ink.get_width(), ink.get_height(), false, Image.FORMAT_RH)
	var cursor := 0
	for key: Vector2i in cells:
		var u := cursor % PAGE_COLUMNS
		var v := cursor / PAGE_COLUMNS
		var p := key - domain.position
		grid.set_pixel(p.x, p.y, Color(float(u + 1) / 255.0, float(v + 1) / 255.0, 0.0))
		for z in SLOT:
			var row_z := key.y * CELL + (z - PAD + 0.5) * CELL / PIXELS
			var candidates: Array = cells[key].filter(func (r): return row_z >= r.paint_bounds.position.y and row_z <= r.paint_bounds.end.y)
			for x in SLOT:
				var world := Vector2(key) * CELL + (Vector2(x, z) - Vector2.ONE * (PAD - 0.5)) * (CELL / PIXELS)
				var texel := Vector2i(u * SLOT + x, v * SLOT + z)
				var paint := coverage(world, candidates)
				ink.set_pixelv(texel, paint)
				var elevation := bed_offset(world, candidates, ground)
				if absf(elevation) > 0.001:
					bed.set_pixelv(texel, Color(elevation, 0, 0))
				if paint.g > 0.001:
					weathering.set_pixelv(texel, wear_mask(world, candidates, paint))
		cursor += 1
	var result := Resource.new()
	result.set_meta("extent", domain)
	result.set_meta("ink_size", Vector2(ink.get_size()))
	result.set_meta("ink", ImageTexture.create_from_image(ink))
	result.set_meta("wear", ImageTexture.create_from_image(weathering))
	result.set_meta("bed", ImageTexture.create_from_image(bed))
	result.set_meta("grid", ImageTexture.create_from_image(grid))
	result.set_meta("painted_cells", cells.size())
	result.set_meta("has_grade", true)
	return result


static func coverage(point: Vector2, roads: Array) -> Color:
	var edge := -INF
	var stone := 0.0
	var relief := 0.0
	for road in roads:
		if road.has("paint_bounds") and not road.paint_bounds.has_point(point): continue
		var at := Geometry2D.get_closest_point_to_segment(point, road.a, road.b)
		var distance := point.distance_to(at)
		var half := float(road.half)
		var reach := half - distance


		var depth := 0.18
		if road.get("stone", 0.0) > 0.5:
			depth = 0.14
		var cut := depth * (1.0 - smoothstep(half * 0.32, half + 0.95, distance))
		if road.get("plaza", false):
			var axis: Vector2 = (road.b - road.a).normalized()
			var local: Vector2 = point - (road.a + road.b) * 0.5
			var extent := Vector2(road.a.distance_to(road.b) * 0.5, half)
			var corner := minf(4.0, minf(extent.x, extent.y) * 0.4)
			var q := Vector2(absf(local.dot(axis)), absf(local.cross(axis))) - extent + Vector2.ONE * corner
			reach = corner - q.max(Vector2.ZERO).length() - minf(maxf(q.x, q.y), 0.0)
			cut = 0.12 * smoothstep(-0.75, 1.75, reach)
		elif road.get("wagon", false):
			var track := 1.0 - smoothstep(0.18, 1.02, absf(distance - half * 0.48))
			cut += track * 0.075
		edge = maxf(edge, reach)
		relief = minf(relief, -cut)
		stone = maxf(stone, float(road.get("stone", 0.0)) * smoothstep(-0.35, 0.85, reach))
	if edge < -2.0:
		return Color(0, 0, 0, 128.0 / 255.0)
	if absf(relief) > 0.002 and not WATER.sample(point).is_empty():
		relief = 0.0
	return Color(smoothstep(-0.18, 0.91, edge), smoothstep(-1.85, 0.15, edge), stone,
		(128.0 + relief * 360.0) / 255.0)




static func wear_mask(point: Vector2, roads: Array, paint: Color) -> Color:
	var wagon_tracks := 0.0
	var foot_tread := 0.0
	for road in roads:
		if road.get("plaza", false): continue
		if road.has("paint_bounds") and not road.paint_bounds.has_point(point): continue
		var distance := point.distance_to(Geometry2D.get_closest_point_to_segment(point, road.a, road.b))
		var half := float(road.half)
		if distance >= half + 0.5: continue
		if road.get("wagon", false):
			var track := 1.0 - smoothstep(0.27, 1.15, absf(distance - half * 0.48))
			wagon_tracks = maxf(wagon_tracks, track)
		elif float(road.get("stone", 0.0)) < 0.5:
			var tread := 1.0 - smoothstep(half * 0.18, half * 0.82, distance)
			foot_tread = maxf(foot_tread, tread)
	var exposed_dirt := paint.r * (1.0 - smoothstep(0.08, 0.65, paint.b))
	var stone_edge := smoothstep(0.1, 0.32, paint.b) * (1.0 - smoothstep(0.66, 1.0, paint.r))
	return Color(wagon_tracks * exposed_dirt, foot_tread * exposed_dirt, stone_edge)




static func prepare_bed(road: Dictionary, ground: Callable) -> void:
	var a: Vector2 = road.a
	var b: Vector2 = road.b
	var along := (b - a).normalized()
	if along.is_zero_approx(): return
	var side := along.orthogonal() * 3.0
	var level_a := float(ground.call(a))
	var level_b := float(ground.call(b))
	var middle := a.lerp(b, 0.5)
	var slope := absf(float(ground.call(middle + side)) - float(ground.call(middle - side))) / 6.0
	var steep := absf(level_b - level_a) / a.distance_to(b)
	if slope < 0.09 and steep < 0.16: return
	var built: bool = road.get("built_up", false)
	var span := 2.8 if built else 5.25
	road["profile"] = Vector2(smooth_station(a, along * span, ground), smooth_station(b, along * span, ground))
	road["apron"] = 3.25 if built else 5.4
	var mountain: bool = road.get("mountain", false)
	road["max_edit"] = 1.25 if built else (10.0 if mountain and slope > 0.7 else (7.0 if mountain else 3.4))
	road["tread_apron"] = 3.75 if mountain and slope > 0.5 else 3.2

static func smooth_station(point: Vector2, step: Vector2, ground: Callable) -> float:
	var height: float = ground.call(point)
	var neighbors := (float(ground.call(point - step)) + float(ground.call(point + step))) * 0.5
	return height + clampf((neighbors - height) * 0.45, -1.6, 1.6)

static func bed_offset(point: Vector2, roads: Array, ground: Callable) -> float:
	var weight := 0.0
	var target := 0.0
	var coverage_factor := 0.0
	var edit_limit := 0.0
	for road in roads:
		if not road.has("profile") or not road.paint_bounds.has_point(point): continue
		var a: Vector2 = road.a
		var b: Vector2 = road.b
		var at := Geometry2D.get_closest_point_to_segment(point, a, b)
		var distance := point.distance_to(at)
		var half: float = road.half
		var apron: float = road.apron
		if distance > half + apron: continue
		var tread_apron: float = road.tread_apron
		var influence := 1.0 - smoothstep(maxf(half + 0.75, tread_apron), half + apron, distance)
		var t := a.distance_to(at) / a.distance_to(b)
		var profile: Vector2 = road.profile
		var shoulder := smoothstep(half * 0.62, half + 1.15, distance) * 0.19
		var share := influence / pow(0.45 + distance * distance, 1.35)
		var seat_height := lerpf(profile.x, profile.y, t) + shoulder
		target += seat_height * share
		weight += share
		edit_limit = maxf(edit_limit, road.max_edit)
		coverage_factor = maxf(coverage_factor, influence)
	if weight < 0.001 or not WATER.sample(point).is_empty(): return 0.0
	var natural: float = ground.call(point)
	return clampf(target / weight - natural, -edit_limit, edit_limit) * coverage_factor
