extends SceneTree

var failures := 0

func _initialize() -> void:
	create_timer(240).timeout.connect(func (): push_error("Saffroncross test timed out"); quit(1))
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
	var master = load("res://scripts/saffroncross_masterplan.gd")
	var center: Vector2 = master.CENTER
	var y: float = world.surface_height_at(center.x, center.y)
	expect(game.teleport_player(Vector3(center.x, y + 0.25, center.y), "Saffron Cross QA", false), "arrive at town center")
	for i in range(3): await physics_frame
	var society = world.society
	var ward = society.live.get("saffroncross:0")
	var civic = society.get_node_or_null("SaffroncrossBlueprintInfrastructure")
	expect(ward != null and civic != null, "regular streaming loads town and courts")
	if ward == null or civic == null:
		quit(1)
		return
	var life = civic.get_node("TownLife")
	var stall_count: int = life.get_meta("new_market_count", 0)
	var camels: int = life.placements.filter(func (item): return item.asset == "caravan_camel").size()
	expect(stall_count >= 3 and camels >= 1, "staffed market and packyard")
	print("SAFFRONCROSS_DRESSING ", stall_count, " stalls, ", camels, " camels")
	for wall in master.windbreaks():
		var masonry = civic.get_node_or_null(str(wall.name).replace(" ", ""))
		expect(is_instance_valid(masonry) and masonry.find_children("*", "StaticBody3D", true, false).size() == 2,
			"connected grounded windbreak " + wall.name)
	var world_map = world.atlas
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/saffroncross_plan.json"))
	for road_name in plan.road_ties:
		var point: Vector2 = center + master.vector(plan.road_ties[road_name])
		expect(master.path_distance(point) < 0.01, "town reaches " + road_name)
		expect(world_map.roads().any(func (road):
			return road.name == road_name and minf(point.distance_to(road.a), point.distance_to(road.b)) < 0.02
		), "regional road reaches " + road_name)
	var sunspire_join = load("res://scripts/sunspire_masterplan.gd").CENTER + Vector2(88, -29.54284)
	expect(world_map.roads().any(func (road):
		return road.name == "Caravan Road" and minf(sunspire_join.distance_to(road.a), sunspire_join.distance_to(road.b)) < 0.025
	), "Sunspire end of Caravan Road remains connected")
	var checked := 0
	for plot in master.plots():
		var house = ward.get_node_or_null("Building_%d" % plot.index)
		expect(house != null, "building %d exists" % plot.index)
		if house == null: continue
		expect(house.has_node("GroundedFoundation") and house.has_node("BuildingApproach"), "foundation and path %d" % plot.index)
		expect(house.get_meta("settlement_wall_color", "") == "#ddba87", "desert sandstone on plot %d" % plot.index)
		var proxy = society.proxy_live.get("saffroncross_home_%d" % plot.index)
		expect(is_instance_valid(proxy) and proxy.has_node("GroundedFoundation"), "distant foundation %d" % plot.index)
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
		game.interact_with(world.settlement_room.level.get_node("ReturnToStreet") if world.settlement_room != null and world.settlement_room.level != null else null)
		await physics_frame
		expect(game.player.global_position.distance_to(entry.global_position) < 0.6, "exit %d" % plot.index)
		checked += 1
	for id in ["saffroncross_merchant", "saffroncross_smith"]:
		expect(society.active_residents.has(id), "preserve " + id)
	expect(checked == 12, "all buildings checked")
	if failures == 0: print("SAFFRONCROSS_RUNTIME_PASS")
	quit(0 if failures == 0 else 1)
