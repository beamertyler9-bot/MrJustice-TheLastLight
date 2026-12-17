extends SceneTree

var failures := 0

func _initialize() -> void:
	create_timer(240).timeout.connect(func (): push_error("Oasisrest test timed out"); quit(1))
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
	var master = load("res://scripts/oasisrest_masterplan.gd")
	var center: Vector2 = master.CENTER
	var y: float = world.surface_height_at(center.x, center.y)
	expect(game.teleport_player(Vector3(center.x, y + 0.25, center.y), "Oasisrest QA", false), "arrive at town center")
	for i in range(3): await physics_frame
	var society = world.society
	var ward = society.live.get("oasisrest:0")
	var civic = society.get_node_or_null("OasisrestBlueprintInfrastructure")
	expect(ward != null and civic != null, "regular streaming loads town and courts")
	if ward == null or civic == null:
		quit(1)
		return
	var life = civic.get_node("TownLife")
	var palms: int = life.placements.filter(func (item): return item.asset == "date_palm").size()
	var shelters: int = life.placements.filter(func (item): return item.asset == "spring_shelter").size()
	print("OASISREST_DRESSING ", palms, " palms, ", shelters, " shelters")
	expect(palms >= 7 and shelters >= 2, "shade, date garden and shoreline palms")
	expect(life.find_child("PackyardTrough", true, false) != null and life.placements.any(func (item): return item.asset == "caravan_camel"),
		"packyard trough and camel")
	expect(life.placements.any(func (item): return item.asset == "kitchen_garden"), "kitchen garden")
	expect(civic.has_node("SpringFootpath"), "shoreline walk exists")
	var pool: Dictionary = master.oasis()
	expect(pool.extent == Vector2(9, 7), "approved 18 by 14 metre basin")
	for offset in [Vector2.ZERO, Vector2(-7.5, 0), Vector2(7.5, 0), Vector2(0, -5.5), Vector2(0, 5.5)]:
		expect(world.atlas.liquid_at(pool.pos + offset).get("kind", "") == "water", "water reaches %s" % offset)
	var clear := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.22
	clear.shape = capsule
	clear.collision_mask = 1 | 4 | 8
	clear.exclude = [game.player.get_rid()]
	for point in master.spring_walk():
		var q: Vector2 = center + point
		expect(world.atlas.liquid_at(q).is_empty(), "dry shoreline at %s" % point)
		clear.transform.origin = Vector3(q.x, world.surface_height_at(q.x, q.y) + 0.91, q.y)
		expect(game.get_world_3d().direct_space_state.intersect_shape(clear, 1).is_empty(), "clear shoreline at %s" % point)
	var world_map = world.atlas
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/oasisrest_plan.json"))
	for road_name in plan.road_ties:
		var point: Vector2 = center + master.vector(plan.road_ties[road_name])
		expect(master.path_distance(point) < 0.01, "town reaches " + road_name)
		expect(world_map.roads().any(func (road):
			return road.name == road_name and minf(point.distance_to(road.a), point.distance_to(road.b)) < 0.02
		), "regional road reaches " + road_name)
	var sunspire_join = load("res://scripts/sunspire_masterplan.gd").CENTER + Vector2(5.143, 72)
	expect(world_map.roads().any(func (road):
		return road.name == "Oasis Road" and minf(sunspire_join.distance_to(road.a), sunspire_join.distance_to(road.b)) < 0.025
	), "Sunspire end of Oasis Road remains connected")
	var checked := 0
	for plot in master.plots():
		var house = ward.get_node_or_null("Building_%d" % plot.index)
		expect(house != null, "building %d exists" % plot.index)
		if house == null: continue
		expect(house.has_node("GroundedFoundation") and house.has_node("BuildingApproach"), "foundation and path %d" % plot.index)
		var proxy = society.proxy_live.get("oasisrest_home_%d" % plot.index)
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
	for id in ["oasisrest_merchant", "oasisrest_smith"]:
		expect(society.active_residents.has(id), "preserve " + id)
	expect(checked == 12, "all buildings checked")
	if failures == 0: print("OASISREST_RUNTIME_PASS")
	quit(0 if failures == 0 else 1)
