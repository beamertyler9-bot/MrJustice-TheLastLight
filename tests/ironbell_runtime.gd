extends SceneTree

var failures := 0

func _initialize() -> void:
	create_timer(240).timeout.connect(func (): push_error("Ironbell test timed out"); quit(1))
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
	var master = load("res://scripts/ironbell_masterplan.gd")
	var center: Vector2 = master.CENTER
	var y: float = world.surface_height_at(center.x, center.y)
	expect(game.teleport_player(Vector3(center.x, y + 0.25, center.y), "Ironbell QA", false), "arrive at town center")
	for i in range(3): await physics_frame
	var society = world.society
	var ward = society.live.get("ironbell:0")
	var civic = society.get_node_or_null("IronbellBlueprintInfrastructure")
	expect(ward != null and civic != null, "regular streaming loads town and courts")
	if ward == null or civic == null:
		quit(1)
		return
	var life = civic.get_node("TownLife")
	print("IRONBELL_DRESSING ", life.get_meta("new_market_count"), " kiosks, ", life.get_meta("garden_count"), " beds, ", life.get_meta("canopy_count"), " trees")
	expect(life.get_meta("new_market_count") == 4 and life.get_meta("canopy_count") >= 9, "approved market and tree cover")
	var world_map = world.atlas
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/ironbell_plan.json"))
	for road_name in plan.road_ties:
		var point: Vector2 = center + master.vector(plan.road_ties[road_name])
		expect(master.path_distance(point) < 0.01, "city road reaches " + road_name)
		expect(world_map.roads().any(func (road):
			return road.name == road_name and minf(point.distance_to(road.a), point.distance_to(road.b)) < 0.02
		), "regional road reaches " + road_name)
	for suffix in ["merchant", "smith", "resident", "gardener", "mason", "baker", "weaver", "porter"]:
		var id = "ironbell_" + suffix
		expect(world.residents.filter(func (person): return is_instance_valid(person) and person.get_meta("id", "") == id).size() == 1, "one quest giver: " + id)
	expect(civic.has_node("IronbellCivicBell"), "civic bell at Bell Court")
	expect(life.find_child("ForgeYardAnvilShelter", true, false) != null, "forge yard has an anvil shelter")
	var checked := 0
	for plot in master.plots():
		var plot_ward = society.live.get("ironbell:%d" % plot.district)
		expect(plot_ward != null, "district loaded %d" % plot.district)
		if plot_ward == null: continue
		var house = plot_ward.get_node_or_null("Building_%d" % plot.index)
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
		if plot.index == 23:
			var station = world.settlement_room.level.find_child("ironbell_forge", true, false)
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
	for id in ["ironbell_merchant", "ironbell_smith"]:
		expect(society.active_residents.has(id), "preserve " + id)
	expect(checked == 26, "all buildings checked")
	if failures == 0: print("IRONBELL_RUNTIME_PASS")
	quit(0 if failures == 0 else 1)
