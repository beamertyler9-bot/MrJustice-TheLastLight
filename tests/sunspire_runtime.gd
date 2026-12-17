extends SceneTree

const Master = preload("res://scripts/sunspire_masterplan.gd")
const Wall = preload("res://scripts/sunspire_wall.gd")
var failures := 0

func _initialize() -> void:
	create_timer(240).timeout.connect(func (): push_error("Sunspire test timed out"); quit(1))
	call_deferred("run")

func expect(value: bool, label: String) -> void:
	if not value:
		failures += 1
		print("FAIL: ", label)

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.defer_world_until_journey = true
	root.add_child(game)
	await process_frame
	await game.start_journey(false)
	game.set_mode("play")
	game.story.close_reading()
	var world = game.world
	var center: Vector2 = Master.CENTER
	expect(game.teleport_player(Vector3(center.x, Master.GRADE + 0.25, center.y), "Sunspire QA", false), "arrive at center")
	for i in range(3): await physics_frame
	var society = world.society
	var art = society.get_node_or_null("SunspireBlueprintInfrastructure")
	expect(art != null, "city infrastructure streams in")
	if art == null:
		quit(1)
		return
	var life = art.get_node("TownLife")
	var palms: int = life.placements.filter(func (placement): return placement.asset == "date_palm").size()
	var camels: int = life.placements.filter(func (placement): return placement.asset == "caravan_camel").size()
	print("SUNSPIRE_DRESSING ", life.get_meta("new_market_count"), " stalls, ", palms, " palms, ", camels, " pack camels")
	expect(life.get_meta("new_market_count") == 5 and palms >= 6 and camels >= 1, "populated bazaar, palm gardens and caravan court")
	expect(art.has_node("CaravanGate") and art.has_node("Windcatcher"), "gate and windcatcher exist")
	check_wall(game, art)
	expect(world.atlas.liquid_at(center + Master.OASIS).get("kind", "") == "water", "oasis has real water")
	for offset in [Vector2(-10, 0), Vector2(0, -10), Vector2(10, 0), Vector2(0, 10)]:
		expect(world.atlas.liquid_at(center + Master.OASIS + offset).is_empty(), "garden remains dry outside the basin")
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/sunspire_plan.json"))
	for name in plan.road_ties:
		var join: Vector2 = center + Master.vector(plan.road_ties[name])
		expect(Master.path_distance(join) < 0.02 and world.atlas.roads().any(func (road):
			return road.name == name and minf(join.distance_to(road.a), join.distance_to(road.b)) < 0.025
		), name + " connects to the city")
	var checked := 0
	for plot in Master.plots():
		var district_key = "sunspire:%d" % plot.district
		if not society.live.has(district_key):
			var at: Vector2 = center + plot.approach
			game.teleport_player(Vector3(at.x, Master.GRADE + 0.25, at.y), "Sunspire district QA", false)
			await physics_frame
		var district = society.live.get(district_key)
		var house = district.get_node_or_null("Building_%d" % plot.index) if is_instance_valid(district) else null
		expect(house != null, "building %d streams in" % plot.index)
		if house == null: continue
		var proxy = society.proxy_live.get("sunspire_home_%d" % plot.index)
		expect(proxy != null and proxy.has_node("GroundedFoundation"), "distant foundation %d" % plot.index)
		expect(house.has_node("GroundedFoundation") and house.has_node("BuildingApproach"), "foundation and path %d" % plot.index)
		for x in [-0.5, 0.5]:
			for z in [-0.5, 0.5]:
				var corner: Vector2 = center + plot.p + Vector2(x * plot.w, z * plot.d).rotated(-plot.heading)
				var gap: float = house.global_position.y - world.surface_height_at(corner.x, corner.y)
				expect(gap >= -0.06 and gap < 0.22, "foundation corner %d (%f)" % [plot.index, gap])
		var entry = house.get_node("BuildingEntry")
		expect(game.teleport_player(entry.global_position, "Sunspire Entry QA", false, true), "stand at door %d" % plot.index)
		await physics_frame
		game.interact_with(entry)
		await physics_frame
		expect(world.interior_at(game.player.global_position) == "settlement_room", "enter %d" % plot.index)

		if plot.index == 4:
			expect(world.settlement_room.level.find_child("FlatbreadOven", true, false) != null, "flatbread oven in the bakery")
		if plot.index == 16:
			var forge = world.settlement_room.level.find_child("sunspire_forge", true, false)
			expect(forge != null, "copperworker’s forge exists")
			if forge != null:
				expect(game.teleport_player(forge.global_position, "Forge QA", false, true), "stand at the forge")
				await physics_frame
				game.interact_with(forge)
				expect(game.mode == "craft", "forge opens crafting")
				game.set_mode("play")
				game.teleport_player(world.settlement_room.level.get_node("ReturnToStreet").global_position, "Exit QA", false, true)
				await physics_frame
		game.interact_with(world.settlement_room.level.get_node("ReturnToStreet") if world.settlement_room != null and world.settlement_room.level != null else null)
		await physics_frame
		expect(game.player.global_position.distance_to(entry.global_position) < 0.6, "leave %d" % plot.index)
		checked += 1
	expect(checked == 24, "tested 24 buildings")
	if failures == 0: print("SUNSPIRE_RUNTIME_PASS")
	quit(0 if failures == 0 else 1)


func check_wall(game, art: Node3D) -> void:
	var wall := art.get_node_or_null("PerimeterWall")
	expect(wall != null, "perimeter wall streams with the city")
	if wall == null: return
	var world = game.world
	var space = game.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.22
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = capsule
	clearance.collision_mask = 1 | 4 | 8
	clearance.exclude = [game.player.get_rid()]
	var road_samples := 0
	for gate_name in Wall.GATES:
		var spec: Dictionary = Wall.GATES[gate_name]
		expect(art.has_node(gate_name), "%s has an open gate" % spec.road)
		var crossing: Vector2 = Master.CENTER + spec.p
		var across: Vector2 = spec.across
		expect(world.atlas.roads().any(func (road):
			if road.name != spec.road: return false
			return crossing.distance_to(Geometry2D.get_closest_point_to_segment(crossing, road.a, road.b)) < 0.12
		) or Master.path_distance(crossing) < 0.12, "%s gate follows road centerline" % spec.road)
		for across_offset in [-3.75, -1.875, 0.0, 1.875, 3.75]:
			for forward_offset in [-2.0, -1.0, 0.0, 1.0, 2.0]:
				var point: Vector2 = crossing + across.orthogonal() * forward_offset
				var road_center := point
				var best := INF
				for road in world.atlas.roads():
					if road.name != spec.road: continue
					var candidate := Geometry2D.get_closest_point_to_segment(point, road.a, road.b)
					if point.distance_squared_to(candidate) < best:
						best = point.distance_squared_to(candidate)
						road_center = candidate

				if gate_name == "CaravanGate": road_center = point
				point = road_center + across * across_offset
				clearance.transform.origin = Vector3(point.x, world.surface_height_at(point.x, point.y) + 0.93, point.y)
				expect(space.intersect_shape(clearance, 1).is_empty(), "%s road opening clear at %s" % [spec.road, point])
				road_samples += 1
	var wall_samples := 0
	for run in Wall.runs():
		for i in range(run.size() - 1):
			var a: Vector2 = run[i]
			var b: Vector2 = run[i + 1]
			for j in range(5):
				var point: Vector2 = Master.CENTER + a.lerp(b, float(j) / 4.0)
				var floor_y: float = world.surface_height_at(point.x, point.y)
				var ray := PhysicsRayQueryParameters3D.create(Vector3(point.x, floor_y + 9, point.y), Vector3(point.x, floor_y + 0.2, point.y), 1)
				var hit: Dictionary = space.intersect_ray(ray)
				var collider = hit.get("collider")
				expect(is_instance_valid(collider) and (wall.is_ancestor_of(collider) or art.is_ancestor_of(collider) and (j == 0 or j == 4)), "solid perimeter at %s" % point)
				wall_samples += 1
	print("SUNSPIRE_WALL ", road_samples, " clear road samples, ", wall_samples, " perimeter samples")
