extends SceneTree
const Water = preload("res://scripts/water_profile.gd")
const Layout = preload("res://scripts/bridge_road_layout.gd")
const Cross = preload("res://scripts/road_crossings.gd")
const World = preload("res://scripts/world.gd")
const State = preload("res://scripts/state.gd")
var errors := 0
var aligned_segments := 0
var deck_probes := 0
var flow_probes := 0
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var state := State.new()
	state.expanded_world = true
	var world := World.new()
	world.setup(state)
	var bridges := Node3D.new()
	root.add_child(bridges)
	var surveyed := Cross.survey(world.atlas.roads())
	check(surveyed.size() == 5, "Expected five atlas road crossings")
	for bridge in surveyed:
		Cross.build(bridges, world, bridge)
	await physics_frame
	await physics_frame
	for i in surveyed.size():
		var bridge: Dictionary = surveyed[i]
		check_approach_alignment(world.atlas.roads(), bridge)
		var node := bridges.get_child(i) as Node3D
		var deck: PackedVector3Array = node.get_meta("deck_stations")
		var axis: Vector2 = (bridge.finish - bridge.start).normalized()
		var side := axis.orthogonal()
		var space := node.get_world_3d().direct_space_state
		for row in range(1, 20):
			var p: Vector2 = bridge.start.lerp(bridge.finish, float(row) / 20)
			for column in [-0.34, 0.0, 0.34]:
				var at: Vector2 = p + side * float(bridge.width) * column
				var deck_y := deck[1].y
				var from := Vector3(at.x, deck_y + 0.4, at.y)
				var to := Vector3(at.x, deck_y - 0.04, at.y)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
				check(not hit.is_empty() and absf(hit.position.y - deck_y) < 0.016, "Deck physics at %s %s" % [bridge.name, at])
				check(Water.terrain_height(at) < deck_y + 0.015, "Terrain clips %s at %s" % [bridge.name, at])
				deck_probes += 1
		for side_index in [0, 3]:
			var edge_idx: int = 1 if side_index == 0 else 2
			var grade: float = absf(deck[edge_idx].y - deck[side_index].y) / Vector2(deck[edge_idx].x - deck[side_index].x, deck[edge_idx].z - deck[side_index].z).length()
			print(bridge.name, " landing grade ", snappedf(grade, 0.01), " from ", deck[side_index], " to ", deck[edge_idx])
		audit_flow(world, bridge.name, bridge.center, 12.0, space)
	var mill := preload("res://scripts/millbrook_masterplan.gd").CENTER
	audit_flow(world, "Millbrook", mill + Vector2(66, 0), 8.0, null, 0.12)
	audit_flow(world, "Alderhaven", world.atlas.nodes.alderhaven + Vector2(-117.6, -40), 12.0)
	for at in [Vector2(4730.39, 420.5), Vector2(4730.39, 422.0), Vector2(4730.39, 423.5)]:
		var water := Water.liquid_at(at)
		check(not water.is_empty() and water.height - Water.terrain_height(at) > 0.65, "Prismarion canal below footbridge")
		flow_probes += 1
	print("BRIDGE QA ", aligned_segments, " aligned road segments, ", deck_probes, " deck probes, ", flow_probes, " water probes, ", errors, " failures")
	world.free()
	quit(1 if errors else 0)
func check_approach_alignment(roads: Array, bridge: Dictionary) -> void:
	var design: Dictionary = Layout.layouts()[bridge.name]
	var points: PackedVector2Array = design.points
	var deck_index: int = design.deck_index
	var start := -1
	for i in roads.size():
		if roads[i].name == bridge.name and roads[i].a.is_equal_approx(points[0]):
			start = i
			break
	check(start >= 0, bridge.name + " joins the atlas road")
	if start < 0: return
	var deck_heading: Vector2 = (bridge.finish - bridge.start).normalized()
	for i in range(points.size() - 1):
		var at: Dictionary = roads[start + i]
		check(at.a.is_equal_approx(points[i]) and at.b.is_equal_approx(points[i + 1]), bridge.name + " road follows new alignment")
		var dir := (points[i + 1] - points[i]).normalized()
		if i >= deck_index - 1 and i <= deck_index + 1:
			check(dir.dot(deck_heading) > 0.9999, bridge.name + " straight approach")
		else:
			for t in [0.15, 0.5, 0.85]:
				var p := points[i].lerp(points[i + 1], t)
				check(Water.sample(p).is_empty(), bridge.name + " approach curves on dry ground")
		if i > 0:
			var previous := (points[i] - points[i - 1]).normalized()
			check(absf(previous.angle_to(dir)) < deg_to_rad(16.0), bridge.name + " gradual road curve")
		aligned_segments += 1

func audit_flow(world, title: String, center: Vector2, distance: float, space: PhysicsDirectSpaceState3D = null, half_width: float = 0.26) -> void:
	var best := INF
	var course := {}
	var chain_distance := 0.0
	for river in world.atlas.watercourses():
		if river.kind == "lava": continue
		for i in range(river.sections.size() - 1):
			var a: Dictionary = river.sections[i]
			var b: Dictionary = river.sections[i + 1]
			var ca := midpoint(a)
			var cb := midpoint(b)
			if ca.is_equal_approx(cb): continue
			var p := Geometry2D.get_closest_point_to_segment(center, ca, cb)
			var error := p.distance_to(center)
			if error >= best: continue
			best = error
			course = river
			chain_distance = lerpf(a.distance, b.distance, ca.distance_to(p) / ca.distance_to(cb))
	check(best < 0.25, title + " centerline match")
	if course.is_empty(): return
	var minimum := INF
	for step in range(-roundi(distance * 2.0), roundi(distance * 2.0) + 1):
		var target := chain_distance + step * 0.5
		var sections: Array = course.sections
		for i in range(sections.size() - 1):
			var a: Dictionary = sections[i]
			var b: Dictionary = sections[i + 1]
			if target < a.distance or target > b.distance or is_equal_approx(a.distance, b.distance): continue
			var t := inverse_lerp(a.distance, b.distance, target)
			var centerline := midpoint(a).lerp(midpoint(b), t)
			for across in [-half_width, 0.0, half_width]:
				var left: Vector2 = a.left.lerp(b.left, t)
				var right: Vector2 = a.right.lerp(b.right, t)
				var point := centerline.lerp(right if across >= 0 else left, absf(across))
				var level := lerpf(a.height, b.height, t)
				var depth := level - Water.terrain_height(point)
				check(depth > 0.23 and not Water.liquid_at(point).is_empty(), "%s blocked water at %s depth %.2f" % [title, point, depth])
				minimum = minf(depth, minimum)
				flow_probes += 1
				if space != null:
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(point.x, level + 0.22, point.y), Vector3(point.x, level - 0.16, point.y)))
					check(hit.is_empty(), "%s bridge support blocks channel at %s" % [title, point])
			break
	print(title, " minimum channel depth ", snappedf(minimum, 0.01))
func midpoint(section: Dictionary) -> Vector2:
	return section.get("channel_center", (section.left + section.right) * 0.5)
func check(ok: bool, reason: String) -> void:
	if ok: return
	errors += 1
	if errors <= 36: print("FAIL ", reason)
