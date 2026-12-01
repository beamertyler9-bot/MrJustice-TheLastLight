extends SceneTree

var failures := 0

func _initialize() -> void:
	create_timer(240).timeout.connect(func (): push_error("Millbrook test timed out"); quit(1))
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
	var master = load("res://scripts/millbrook_masterplan.gd")
	var center: Vector2 = master.CENTER
	var y: float = world.surface_height_at(center.x, center.y)
	expect(game.teleport_player(Vector3(center.x, y + 0.25, center.y), "Millbrook QA", false), "arrive at town center")
	for i in range(3): await physics_frame
	var society = world.society
	var ward = society.live.get("millbrook:0")
	var civic = society.get_node_or_null("MillbrookBlueprintInfrastructure")
	expect(ward != null and civic != null, "regular streaming loads town and courts")
	if ward == null or civic == null:
		quit(1)
		return
	var life = civic.get_node("TownLife")
	print("MILLBROOK_DRESSING ", life.get_meta("canopy_count"), " trees, ", life.get_meta("new_market_count"), " market carts")
	expect(life.get_meta("canopy_count") >= 7 and life.get_meta("new_market_count") == 3, "orchard, trees and market carts")
	expect(life.find_child("GrainLoadingCart", true, false) != null, "grain yard has a loaded cart")
	var water = load("res://scripts/water_profile.gd")
	var wheel = civic.get_node_or_null("MillWaterwheel")
	expect(wheel != null, "millwheel loads")
	if wheel != null:
		var angle: float = wheel.rotation.x
		await create_timer(0.25).timeout
		expect(is_instance_valid(wheel) and absf(angle - wheel.rotation.x) > 0.01, "wheel rotates")
		var radius: float = Vector2(master.WHEEL_RIM_RADIUS + master.PADDLE_DEPTH / 2.0, 0.05).length()
		var wet_points := 0
		var clearance := INF
		for side in [-0.5, 0.0, 0.5]:
			for step in range(-18, 19):
				var sweep := float(step) * 0.055
				var p: Vector3 = wheel.global_position + Vector3(side * master.WHEEL_WIDTH, -cos(sweep) * radius, sin(sweep) * radius)
				var terrain_y: float = world.surface_height_at(p.x, p.z)
				clearance = minf(clearance, p.y - terrain_y)
				if p.y < master.WATER_LEVEL - 0.025:
					expect(water.liquid_at(Vector2(p.x, p.z)).get("kind", "") == "water", "submerged paddle stays within the channel")
					wet_points += 1
		expect(wet_points > 0 and clearance >= 0.08, "paddles dip into water and clear the bed by %.2f m" % clearance)
		print("MILLBROOK_WHEEL ", wet_points, " submerged sweep samples, minimum terrain clearance ", clearance)

	expect(civic.has_node("MillFootbridge"), "mill crossing loads")
	for local in [Vector2(74, -36), Vector2(66, 0), Vector2(74, 41)]:
		expect(water.liquid_at(center + local).get("kind", "") == "water", "actual liquid at %s" % local)
	for x in [61.5, 64.5, 66.0, 68.5, 70.0]:
		var at = center + Vector2(x, 0)
		var ray = PhysicsRayQueryParameters3D.create(Vector3(at.x, 43, at.y), Vector3(at.x, 37, at.y), 1)
		var hit = game.get_world_3d().direct_space_state.intersect_ray(ray)
		expect(not hit.is_empty() and absf(hit.get("position", Vector3.ZERO).y - 41.16) < 0.12, "continuous crossing support at %s" % x)
	var world_map = world.atlas
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/millbrook_plan.json"))
	for road_name in plan.road_ties:
		var point: Vector2 = center + master.vector(plan.road_ties[road_name])
		expect(master.path_distance(point) < 0.01, "town reaches " + road_name)
		expect(world_map.roads().any(func (road):
			return road.name == road_name and minf(point.distance_to(road.a), point.distance_to(road.b)) < 0.02
		), "regional road reaches " + road_name)
	var checked := 0
	for plot in master.plots():
		var house = ward.get_node_or_null("Building_%d" % plot.index)
		expect(house != null, "building %d exists" % plot.index)
		if house == null: continue
		expect(house.has_node("GroundedFoundation") and house.has_node("BuildingApproach"), "foundation and path %d" % plot.index)
		for x in [-0.5, 0.5]:
			for z in [-0.5, 0.5]:
				var corner: Vector2 = center + plot.p + Vector2(x * plot.w, z * plot.d).rotated(-plot.heading)
				var gap: float = house.global_position.y - world.surface_height_at(corner.x, corner.y)
				expect(gap >= -0.06 and gap < 0.22, "full pad supports %d (%f)" % [plot.index, gap])
		var entry = house.get_node("BuildingEntry")

		expect(game.teleport_player(entry.global_position, "Entry QA", false, true), "stand at entry %d" % plot.index)
		await physics_frame
		game.interact_with(entry)
		await physics_frame
		expect(world.interior_at(game.player.global_position) == "settlement_room", "enter %d" % plot.index)
		if plot.index == 3:
			expect(world.settlement_room.level.find_child("GrainMillstone", true, false) != null, "millstone in the accessible mill")
		game.interact_with(world.settlement_room.level.get_node("ReturnToStreet") if world.settlement_room != null and world.settlement_room.level != null else null)
		await physics_frame
		expect(game.player.global_position.distance_to(entry.global_position) < 0.6, "exit %d" % plot.index)
		checked += 1
	for id in ["millbrook_merchant", "millbrook_smith"]:
		expect(society.active_residents.has(id), "preserve " + id)
	expect(checked == 10, "all buildings checked")
	if failures == 0: print("MILLBROOK_RUNTIME_PASS")
	quit(0 if failures == 0 else 1)
