extends SceneTree

const W = preload("res://scripts/water_profile.gd")
const CROSS = preload("res://scripts/road_crossings.gd")
const SOURCE := "res://assets/world/road_bridge_spans.json"
const OUTPUT := "res://assets/world/bridge_road_alignments.json"
const APRON := 12.0

func _initialize() -> void:
	var map: Dictionary = FileAccess.open("res://assets/world/fixed/map.bin", FileAccess.READ).get_var()
	var result := {}
	for site in JSON.parse_string(FileAccess.get_file_as_string(SOURCE)):
		var route := design(map.roads, site)
		if route.is_empty():
			push_error("Could not align " + str(site[0]))
			quit(1)
			return
		result[site[0]] = route
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t") + "\n")
	quit()

func design(roads: Array, site: Array) -> Dictionary:
	var center := Vector2(site[1], site[2])
	var original_index := closest_segment(roads, site[0], center)
	if original_index < 0: return {}
	var original: Dictionary = roads[original_index]
	var original_axis: Vector2 = (original.b - original.a).normalized()
	var width := CROSS.ROAD_WIDTH if original.kind == "road" else 3.2
	var axis := river_axis(center).orthogonal()
	if axis.dot(original_axis) < 0: axis = -axis
	var start := CROSS._bank(center, -axis, width)
	var finish := CROSS._bank(center, axis, width)
	if not start.is_finite() or not finish.is_finite(): return {}
	var land_a := start - axis * APRON
	var land_b := finish + axis * APRON
	var reach := 74.0 if original_axis.dot(axis) < 0.8 else 54.0
	var source := road_chain(roads, original_index, center, reach)
	var points := PackedVector2Array()
	var first: Vector2 = source[0]
	var last: Vector2 = source[1]
	add_curve(points, first, source[2], land_a, axis)
	var start_index := points.size()
	points.append_array(PackedVector2Array([start, finish, land_b]))
	add_curve(points, land_b, axis, last, source[3], false)
	var sampled := []
	for p in points: sampled.append(pair(p))
	print(site[0], ": span ", snappedf(start.distance_to(finish), 0.1), "m, joins ", first, " and ", last)
	return {"center": pair(center), "deck_index": start_index, "points": sampled}

func closest_segment(roads: Array, name: String, center: Vector2) -> int:
	var closest := INF
	var middle := -1
	for i in roads.size():
		var segment: Dictionary = roads[i]
		if segment.name != name: continue
		var near := Geometry2D.get_closest_point_to_segment(center, segment.a, segment.b)
		if near.distance_squared_to(center) < closest:
			middle = i
			closest = near.distance_squared_to(center)
	return middle

func road_chain(roads: Array, middle: int, center: Vector2, reach: float) -> Array:
	var name: String = roads[middle].name
	var left := middle
	var right := middle
	while left > 0 and roads[left - 1].name == name and center.distance_to(roads[left].a) < reach:
		left -= 1
	while right < roads.size() - 1 and roads[right + 1].name == name and center.distance_to(roads[right].b) < reach:
		right += 1
	var before: Dictionary = roads[left - 1] if left > 0 and roads[left - 1].name == name else roads[left]
	var after: Dictionary = roads[right + 1] if right < roads.size() - 1 and roads[right + 1].name == name else roads[right]
	var first: Vector2 = roads[left].a
	var last: Vector2 = roads[right].b
	return [first, last, (before.b - before.a).normalized(), (after.b - after.a).normalized()]

func river_axis(center: Vector2) -> Vector2:
	var closest := INF
	var direction := Vector2.RIGHT
	for river in W.watercourses():
		if river.kind == "lava": continue
		var sections: Array = river.sections
		for i in range(sections.size() - 1):
			var a := section_center(sections[i])
			var b := section_center(sections[i + 1])
			if a.is_equal_approx(b): continue
			var hit := Geometry2D.get_closest_point_to_segment(center, a, b)
			if hit.distance_squared_to(center) >= closest: continue
			closest = hit.distance_squared_to(center)
			var upstream := i
			var downstream := i + 1
			while upstream > 0 and section_center(sections[upstream]).distance_to(center) < 8.0:
				upstream -= 1
			while downstream < sections.size() - 1 and section_center(sections[downstream]).distance_to(center) < 8.0:
				downstream += 1
			direction = (section_center(sections[downstream]) - section_center(sections[upstream])).normalized()
	return direction

func section_center(section: Dictionary) -> Vector2:
	return section.get("channel_center", (section.left + section.right) * 0.5)

func pair(p: Vector2) -> Array:
	return [p.x, p.y]

func add_curve(out: PackedVector2Array, a: Vector2, heading_a: Vector2, b: Vector2, heading_b: Vector2, include_a: bool = true) -> void:
	var distance := a.distance_to(b)
	var count := maxi(2, ceili(distance / 2.6))

	var control_a := a + heading_a * distance * 0.36
	var control_b := b - heading_b * distance * 0.36
	for i in range(0 if include_a else 1, count + 1):
		out.append(a.bezier_interpolate(control_a, control_b, b, float(i) / count))
