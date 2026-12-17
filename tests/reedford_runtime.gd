extends SceneTree

var failures := 0

func _initialize() -> void:
	create_timer(240).timeout.connect(func (): push_error("Reedford test timed out"); quit(1))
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
	var master = load("res://scripts/reedford_masterplan.gd")
	var center: Vector2 = master.CENTER
	var y: float = world.surface_height_at(center.x, center.y)
	expect(game.teleport_player(Vector3(center.x, y + 0.25, center.y), "Reedford QA", false), "arrive at town center")
	for i in range(3): await physics_frame
	var society = world.society
	var ward = society.live.get("reedford:0")
	var civic = society.get_node_or_null("ReedfordBlueprintInfrastructure")
	expect(ward != null and civic != null, "regular streaming loads town and courts")
	if ward == null or civic == null:
		quit(1)
		return
	var life = civic.get_node("TownLife")
	print("REEDFORD_DRESSING ", life.get_meta("garden_count"), " beds, ", life.get_meta("canopy_count"), " trees")
	expect(life.get_meta("garden_count") == 2 and life.get_meta("canopy_count") >= 8, "approved green and planted beds")
	expect(life.find_child("WagonHitchingRail", true, false) != null, "wagon yard has a hitching rail")
	var world_map = world.atlas
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/reedford_plan.json"))
	for road_name in plan.road_ties:
		var point: Vector2 = center + master.vector(plan.road_ties[road_name])
		expect(master.path_distance(point) < 0.01, "town reaches " + road_name)
		expect(world_map.roads().any(func (road):
			return road.name == road_name and minf(point.distance_to(road.a), point.distance_to(road.b)) < 0.02
		), "regional road reaches " + road_name)
	var ironbell_join = load("res://scripts/ironbell_masterplan.gd").CENTER + Vector2(-84, -77.00005)
	expect(world_map.roads().any(func (road):
		return road.name == "Ironbell Road" and minf(ironbell_join.distance_to(road.a), ironbell_join.distance_to(road.b)) < 0.02
	), "Ironbell end of shared road remains connected")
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
		if plot.index == 4:
			var station = world.settlement_room.level.find_child("reedford_forge", true, false)
			expect(station != null, "forge crafting interaction present")
			if station != null:
				game.teleport_player(station.global_position, "Forge QA", false, true)
				await physics_frame
				game.interact_with(station)
				expect(game.mode == "craft", "forge opens crafting")
				game.set_mode("play")
				game.teleport_player(world.settlement_room.level.get_node("ReturnToStreet").global_position, "Exit QA", false, true)
				await physics_frame
		game.interact_with(world.settlement_room.level.get_node("ReturnToStreet") if world.settlement_room != null and world.settlement_room.level != null else null)
		await physics_frame
		expect(game.player.global_position.distance_to(entry.global_position) < 0.6, "exit %d" % plot.index)
		checked += 1
	for id in ["reedford_merchant", "reedford_smith"]:
		expect(society.active_residents.has(id), "preserve " + id)
	expect(checked == 12, "all buildings checked")
	if failures == 0: print("REEDFORD_RUNTIME_PASS")
	quit(0 if failures == 0 else 1)
