extends SceneTree

const Fixed = preload("res://scripts/fixed_world.gd")
const Relocate = preload("res://scripts/atlas_relocation.gd")
const Water = preload("res://scripts/water_profile.gd")
const PATH := "res://assets/world/fixed/"
const ORIGIN := Vector2(-2118, -2733)
const WIDTH := 3715
const HEIGHT := 2269

func _initialize() -> void:
	var target := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(target)
	var map := Fixed.metadata()
	var old_origin: Vector2 = map.origin
	var old_size := Vector2i(map.width, map.height)
	var terrain := {"origin": xy(ORIGIN), "size": [WIDTH, HEIGHT], "old_origin": xy(old_origin), "old_size": [old_size.x, old_size.y],
		"towns": [], "roads": [], "rivers": [], "lakes": [], "cliffs": [], "gates": [], "regions": []}
	for key in Relocate.TOWNS:
		var pad: Array = Relocate.TOWNS[key]
		terrain.towns.append([key, xy(pad[0]), xy(pad[1]), pad[2]])
	for site in map.sites:
		site.pos = Relocate.point(site.pos)
		map.nodes[site.id] = site.pos
	for key in map.nodes:
		if not Relocate.TOWNS.has(key): map.nodes[key] = Relocate.point(map.nodes[key])
	if Relocate.TOWNS.has("blackthornkeep"): map.nodes.blackthornkeep = Relocate.TOWNS.blackthornkeep[1]
	map.spawn = Relocate.point(map.spawn)
	map.wizard_tower = Relocate.point(map.wizard_tower)
	for group in map.sky:
		group.pos = Relocate.point(group.pos)
		group.lower_pos = Relocate.point(group.lower_pos)
	for kind in ["quest_points", "cache_points", "gates"]:
		for key in map[kind]:
			map[kind][key] = Relocate.point(map[kind][key])
			if kind == "gates": terrain.gates.append([key, xy(map[kind][key])])
	for cliff in map.cliffs:
		cliff.pos = map.gates.get(cliff.id, Relocate.point(cliff.pos))
		terrain.cliffs.append([cliff.id, xy(cliff.pos), cliff.yaw, cliff.rise, cliff.base])
	for region in map.regions:
		var outline := PackedVector2Array()
		for i in region.polygon.size():
			var a: Vector2 = region.polygon[i]
			var b: Vector2 = region.polygon[(i + 1) % region.polygon.size()]
			var steps := maxi(1, ceili(a.distance_to(b) / 110.0))
			for step in steps: outline.append(Relocate.point(a.lerp(b, float(step) / steps)))
		region.polygon = outline
		terrain.regions.append([region.id, Array(outline).map(xy)])
	for road in map.roads:
		road.a = Relocate.point(road.a)
		road.b = Relocate.point(road.b)
		road.bounds = Rect2(road.a, Vector2.ZERO).expand(road.b).grow(12)
		terrain.roads.append([road.name, road.kind, xy(road.a), xy(road.b), road.ah, road.bh])
	for record in map.get("volcanic_fire", []):
		var at: Vector2 = Relocate.point(Vector2(record.point.x, record.point.z))
		record.point = Vector3(at.x, 0, at.y)
	var liquid := {"rivers": Water.watercourses().duplicate(true), "lakes": Water.lakes().duplicate(true), "rebuilt": true}
	for river in liquid.rivers:
		var rows := []
		var distance := 0.0
		var last := Vector2.INF
		for step in river.sections:
			var source: Vector2 = step.get("channel_center", (step.left + step.right) * 0.5)
			var p := Relocate.point(source)
			step.left = p + step.left - source
			step.right = p + step.right - source
			step.channel_center = p
			if last.is_finite(): distance += p.distance_to(last)
			last = p
			step.distance = distance
			step.erase("in_lake")
			rows.append([xy(p), xy(step.left), xy(step.right), step.height])
		river.terrain_fitted = true
		terrain.rivers.append([river.get("id", ""), river.kind, rows])
	for lake in liquid.lakes:
		var offset: Vector2 = Relocate.point(lake.pos) - lake.pos
		lake.pos += offset
		var outline := PackedVector2Array()
		for p in lake.outline: outline.append(p + offset)
		lake.outline = outline
		lake.terrain_fitted = true
		terrain.lakes.append([lake.get("id", ""), lake.kind, xy(lake.pos), Array(outline).map(xy), lake.height])
	for spec in [
		["frostharbor_tarn", Vector2(-1360, -1710), Vector2(116, 68), 142.0, "water"],
		["cirque_lake", Vector2(-930, -2040), Vector2(143, 88), 253.0, "water"],
		["windbell_cutoff", Vector2(3200, 1700), Vector2(145, 57), 32.0, "water"],
		["prism_spring", Vector2(5010, 983), Vector2(96, 62), 65.0, "water"],
	]:
		var outline := PackedVector2Array()
		var center: Vector2 = spec[1]
		var radius: Vector2 = spec[2]
		for i in 96:
			var a := TAU * i / 96.0
			var shore := 0.89 + 0.11 * sin(3 * a + 1.2) + 0.07 * cos(5 * a)
			outline.append(center + Vector2(cos(a), sin(a)).rotated(-0.25) * radius * shore)
		liquid.lakes.append({"id": spec[0], "pos": center, "outline": outline, "extent": radius * 1.3,
			"kind": spec[4], "height": spec[3], "depth": 9.0, "terrain_fitted": true, "natural_shore": true})
		terrain.lakes.append([spec[0], spec[4], xy(center), Array(outline).map(xy), spec[3]])
	map.origin = ORIGIN
	map.width = WIDTH
	map.height = HEIGHT
	map.scale = 1.0 / 48.0
	map.rebuilt_atlas = true
	map.landscape_revision = 36
	map.erase("waters")
	map.erase("lakes")
	FileAccess.open(target.path_join("map.bin"), FileAccess.WRITE).store_var(map)
	FileAccess.open(target.path_join("water.bin"), FileAccess.WRITE).store_var(liquid)
	FileAccess.open(target.path_join("layout.json"), FileAccess.WRITE).store_string(JSON.stringify(terrain))
	_relocate_sectors(target)
	print("ATLAS_LAYOUT ", map.sites.size(), " settlements, ", map.gates.size(), " entrances, ", map.regions.size(), " regions")
	quit()

func xy(p: Vector2) -> Array:
	return [p.x, p.y]

func _relocate_sectors(target: String) -> void:
	var sectors := {}
	for filename in DirAccess.get_files_at(PATH):
		if not filename.begins_with("sector_"): continue
		var contents: Dictionary = FileAccess.open(PATH + filename, FileAccess.READ).get_var()
		for key in contents:
			var record: Dictionary = contents[key]
			for kind in ["items", "loose", "trees"]:
				for row in record.get(kind, []):
					var p: Vector3 = row.point
					var at := Relocate.point(Vector2(key * 48) + Vector2(p.x, p.z))
					var new_key := Vector2i((at / 48).floor())
					var local := at - Vector2(new_key * 48)
					var result: Dictionary = row.duplicate()
					result.point = Vector3(local.x, p.y, local.y)
					if not result.has("id"):
						var prefix: String = {"items": "atlas_item", "loose": "atlas_loose", "trees": "atlas_tree"}[kind]
						result.id = "%s_%s_%s_%s" % [prefix, key.x, key.y, row.slot]
					var sector := Vector2i((Vector2(new_key) / 32).floor())
					if not sectors.has(sector): sectors[sector] = {}
					if not sectors[sector].has(new_key): sectors[sector][new_key] = {"cover": posmod(new_key.x * 7 + new_key.y * 11, 16)}
					var cell: Dictionary = sectors[sector][new_key]
					if not cell.has(kind): cell[kind] = []
					cell[kind].append(result)
	for key in sectors:
		FileAccess.open(target.path_join("sector_%d_%d.bin" % [key.x, key.y]), FileAccess.WRITE).store_var(sectors[key])
