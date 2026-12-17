extends SceneTree


const Atlas = preload("res://scripts/world_atlas.gd")
const Fixed = preload("res://scripts/fixed_world.gd")
const Water = preload("res://scripts/water_profile.gd")
const Crossing = preload("res://scripts/road_crossings.gd")
const RoadSurveyStep := 12.0
const UphillThreshold := 0.25
const Grades := [0.08, 0.12, 0.3]

func _initialize() -> void:
	var atlas := Atlas.new()
	var bridge_rows := []
	for crossing in Crossing.survey(atlas.roads()):
		var points: Array = crossing.points
		bridge_rows.append({"road": crossing.name, "start": _xz(points.front()), "end": _xz(points.back())})
	var result := {
		"map_bounds": [_xz(Fixed.bounds().position), _xz(Fixed.bounds().end)],
		"roads": _roads(atlas), "watercourses": _water(atlas),
		"terrain": _windows(atlas), "crossings": bridge_rows
	}
	var args := OS.get_cmdline_user_args()
	var position := args.find("--output")
	if position < 0 or position + 1 >= args.size():
		print(JSON.stringify(result, "  "))
	else:
		var out := FileAccess.open(args[position + 1], FileAccess.WRITE)
		if out == null:
			push_error("Cannot write survey output")
			quit(FileAccess.get_open_error())
			return
		out.store_string(JSON.stringify(result, "  "))
		out.close()
	quit()

func _roads(atlas) -> Array:
	var groups := {}
	for segment in atlas.roads():
		if not groups.has(segment.name): groups[segment.name] = []
		groups[segment.name].append(segment)
	var result := []
	for name in groups:
		var prior := Vector2.INF
		var accumulated := RoadSurveyStep
		var start := Vector2.INF
		var peaks := []
		var totals := [0, 0, 0]
		var samples := 0
		var run_count := 0
		for segment in groups[name]:
			if not prior.is_finite() or prior.distance_to(segment.a) > 0.15:
				accumulated = RoadSurveyStep
				start = Vector2.INF
				run_count += 1
			var length: float = segment.a.distance_to(segment.b)
			var used := 0.0
			while used + accumulated <= length:
				used += accumulated
				var p: Vector2 = segment.a.lerp(segment.b, used / length)
				if start.is_finite() and prior.is_finite() and p.distance_to(start) < RoadSurveyStep + 0.02 and p.distance_to(start) >= 5.0:
					var h := Water.terrain_height(p)
					var baseline := Water.terrain_height(start)
					var grade := absf(h - baseline) / p.distance_to(start)
					if Water.liquid_at(p).is_empty() and Water.liquid_at(start).is_empty():
						samples += 1
						for i in Grades.size():
							if grade > Grades[i]: totals[i] += 1
						peaks.append({"grade": grade, "mid": _xz((p + start) * 0.5)})
				start = p
				accumulated = RoadSurveyStep
			accumulated -= length - used
			prior = segment.b
		peaks.sort_custom(func (a, b): return a.grade > b.grade)
		result.append({"name": name, "survey_samples": samples, "above_screening_grade": totals, "runs": run_count, "steepest": peaks.slice(0, 3)})
	return result

func _water(atlas) -> Array:
	var profiles := []
	for water in atlas.watercourses():
		var uphill := []
		var max_gain := 0.0
		for i in range(water.sections.size() - 1):
			var a: Dictionary = water.sections[i]
			var b: Dictionary = water.sections[i + 1]
			if a.get("in_lake", false) or b.get("in_lake", false): continue
			var gain: float = b.height - a.height
			if gain <= UphillThreshold: continue
			var p: Vector2 = b.get("channel_center", (b.left + b.right) * 0.5)
			max_gain = maxf(max_gain, gain)
			uphill.append({"gain_m": gain, "point": _xz(p)})
		uphill.sort_custom(func (a, b): return a.gain_m > b.gain_m)
		profiles.append({"type": "channel", "id": water.get("id", "main_river"), "kind": water.kind,
			"sections": water.sections.size(), "rises_over_025m": uphill.size(), "largest_rise_m": max_gain,
			"rises": uphill.slice(0, 8)})
	for lake in atlas.lakes():
		var low := 0
		for p in lake.outline:
			if Water.terrain_height(p) < float(lake.height) - 0.3: low += 1
		profiles.append({"type": "basin", "id": lake.get("id", "unnamed"), "kind": lake.kind,
			"center": _xz(lake.pos), "level_m": lake.height, "shore_vertices": lake.outline.size(),
			"shore_below_water_030m": low, "natural_shore": lake.get("natural_shore", false)})
	return profiles

func _windows(atlas) -> Array:
	var targets := [
		["Valley", atlas.nodes.brindlewick + Vector2(85, -70), 450.0],
		["Candy watershed", Vector2(100, 1520), 710.0],
		["Plains", atlas.nodes.millbrook, 485.0],
		["Ashfall", Vector2(6300, -1310), 1150.0]
	]
	var result := []
	for target in targets:
		var p: Vector2 = target[1]
		var width: float = target[2]
		var size := 121
		var field := []
		var wet := []
		for row in size:
			for col in size:
				var at := p + (Vector2(col, row) / float(size - 1) - Vector2(0.5, 0.5)) * (width * 2)
				field.append(Fixed.height_at(at))
				wet.append(0 if Water.liquid_at(at).is_empty() else 1)
		var roads := []
		var extent := Rect2(p - Vector2.ONE * width, Vector2.ONE * width * 2.0)
		for r in atlas.roads():
			if extent.grow(12.0).has_point(r.a) or extent.grow(12.0).has_point(r.b): roads.append([_xz(r.a), _xz(r.b)])
		result.append({"name": target[0], "center": _xz(p), "half_width": width, "size": size, "height": field, "wet": wet, "roads": roads})
	return result

func _xz(point: Vector2) -> Array:
	return [point.x, point.y]
