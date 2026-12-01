extends SceneTree

const Water = preload("res://scripts/water_profile.gd")
const Fixed = preload("res://scripts/fixed_world.gd")
const Millbrook = preload("res://scripts/millbrook_masterplan.gd")
const FITS := "res://assets/world/roadbed_fits.json"
const SPANS := "res://assets/world/road_bridge_spans.json"
const CHANNEL_RADIUS := 42.0
var base_fits := {}
var targets := {}
var spans := []

func _initialize() -> void:
	for row in JSON.parse_string(FileAccess.get_file_as_string(FITS)):
		base_fits[Vector2i(int(row[0]), int(row[1]))] = float(row[2])
	var atlas := preload("res://scripts/world_atlas.gd").new()
	var roads: Array = atlas.roads()
	var mill := Millbrook.CENTER
	var prism := preload("res://scripts/prismarion_masterplan.gd")
	var prism_ends := prism.bridge_points()
	var city_bridges := [
		{"name": "Millbrook", "a": mill + Vector2(60.5, 0), "b": mill + Vector2(70.5, 0)},
		{"name": "Prismarion", "a": prism.CENTER + prism_ends[0], "b": prism.CENTER + prism_ends[1]},
		{"name": "Alderhaven", "a": atlas.nodes.alderhaven + Vector2(-143, -40), "b": atlas.nodes.alderhaven + Vector2(-110, -40)},
	]
	var crossings := roads + city_bridges
	for river in atlas.watercourses():
		if river.kind == "lava": continue
		var sections: Array = river.sections
		for i in range(sections.size() - 1):
			var a: Dictionary = sections[i]
			var b: Dictionary = sections[i + 1]
			if a.get("in_lake", false) and b.get("in_lake", false): continue
			var start := center(a)
			var finish := center(b)
			var bounds := Rect2(start, Vector2.ZERO).expand(finish).grow(0.2)
			for road in crossings:
				if not bounds.intersects(Rect2(road.a, Vector2.ZERO).expand(road.b).grow(0.2)): continue
				var hit: Variant = Geometry2D.segment_intersects_segment(start, finish, road.a, road.b)
				if hit == null: continue
				var p: Vector2 = hit
				var is_city: bool = city_bridges.has(road)
				if not is_city:
					var along: Vector2 = (road.b - road.a).normalized()
					spans.append([road.name, p.x, p.y, along.x, along.y, road.kind])
				print("Surveyed ", road.name, " at ", p)
				cut_channel(sections, i, p, road.name == "Millbrook")
	write_fits()
	write_json(SPANS, spans)
	print("Baked ", targets.size(), " channel vertices for ", spans.size(), " atlas road crossings")
	quit()

func center(section: Dictionary) -> Vector2:
	return section.get("channel_center", (section.left + section.right) * 0.5)

func cut_channel(sections: Array, index: int, cross: Vector2, millrace: bool) -> void:
	var first := index
	var last := index + 1
	while first > 0 and center(sections[first]).distance_to(cross) < CHANNEL_RADIUS:
		first -= 1
	while last < sections.size() - 1 and center(sections[last]).distance_to(cross) < CHANNEL_RADIUS:
		last += 1
	for i in range(first, last):
		var a: Dictionary = sections[i]
		var b: Dictionary = sections[i + 1]
		if a.get("in_lake", false) and b.get("in_lake", false): continue
		var bounds := Rect2(a.left, Vector2.ZERO).expand(a.right).expand(b.left).expand(b.right).grow(1.7)
		var start := Vector2i((bounds.position / 3.0).floor())
		var end := Vector2i((bounds.end / 3.0).ceil())
		var ca := center(a)
		var cb := center(b)
		if ca.is_equal_approx(cb): continue
		for z in range(start.y, end.y + 1):
			for x in range(start.x, end.x + 1):
				var key := Vector2i(x, z)
				var at := Vector2(key) * 3
				if millrace and Millbrook.watermill_bank(at - Millbrook.CENTER): continue
				var longitudinal := 1.0 - smoothstep(25.0, CHANNEL_RADIUS, cross.distance_to(at))
				if longitudinal <= 0.0: continue
				var t := clampf((at - ca).dot(cb - ca) / ca.distance_squared_to(cb), 0.0, 1.0)
				var axis := ca.lerp(cb, t)
				var bank_a: Vector2 = a.left.lerp(b.left, t)
				var bank_b: Vector2 = a.right.lerp(b.right, t)
				var across := (bank_b - bank_a).normalized()
				var offset := (at - axis).dot(across)
				var bank := bank_b if offset >= 0.0 else bank_a
				var half_width := absf((bank - axis).dot(across))
				var projected := ca + (cb - ca) * t
				if at.distance_to(projected + across * offset) > 2.0: continue
				var blend := 1.0 - smoothstep(half_width * 0.78, half_width + 1.4, absf(offset))
				if blend <= 0.0: continue
				var waterline := lerpf(a.height, b.height, t)
				var depth := lerpf(1.7, 0.72, smoothstep(0.0, maxf(half_width, 0.01), absf(offset)))
				var original := Fixed.height_without_local_roadbed(at) + float(base_fits.get(key, 0.0))
				var fitted := lerpf(original, minf(original, waterline - depth), blend * longitudinal)
				if original - fitted > 0.01:
					targets[key] = minf(targets.get(key, INF), fitted)

func write_fits() -> void:
	var result := []
	for key: Vector2i in targets:
		var delta := float(targets[key]) - Fixed.height_without_local_roadbed(Vector2(key) * 3)
		result.append([key.x, key.y, snappedf(delta, 0.001)])
	write_json("res://assets/world/bridge_channel_fits.json", result)

func write_json(path: String, data: Array) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data) + "\n")
