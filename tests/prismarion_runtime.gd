extends SceneTree

const Master = preload("res://scripts/prismarion_masterplan.gd")
var failures := 0

func _initialize() -> void:
	create_timer(240).timeout.connect(func (): push_error("Prismarion test timed out"); quit(1))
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
	var arrival := center + Vector2(22, 4)
	expect(game.teleport_player(Vector3(arrival.x, 33.6, arrival.y), "Prismarion QA", false), "arrive at center")
	for i in range(3): await physics_frame
	var society = world.society
	var art = society.get_node_or_null("PrismarionBlueprintInfrastructure")
	expect(art != null, "city infrastructure streams in")
	if art == null:
		quit(1)
		return
	var life = art.get_node("TownLife")
	expect(life.get_meta("new_market_count", 0) >= 2, "canal market stalls")
	expect(art.has_node("AuroraRotunda/SuspendedAuroraPrism"), "suspended Aurora Prism")
	expect(art.has_node("ObservatoryTelescope"), "observatory court telescope")
	expect(art.has_node("CanalFootbridge") and art.has_node("LakeDock"), "bridge and dock stream")
	var water = world.atlas
	for local in [Vector2(-126, 27), Vector2(-112, 27), Vector2(-102.61, 25.9), Vector2(-87, 24.5)]:
		expect(water.liquid_at(center + local).get("kind", "") == "water", "lake-fed inlet at %s" % local)
	for local in [Vector2(-106, 16), Vector2(-102.61, 19.5), Vector2(-102.61, 32)]:
		expect(water.liquid_at(center + local).is_empty(), "dry bank at %s" % local)
	check_deck(game, center, Master.bridge_points(), Master.BRIDGE_TOP, "footbridge")
	check_deck(game, center, Master.dock_points(), Master.DOCK_TOP, "dock")
	var delta: float = world.surface_height_at(center.x, center.y) - world.surface_height_at(center.x + 76, center.y - 5)
	expect(delta > 2.0 and delta < 2.4, "inner terrace rises about 2.2 metres")
	for name in ["Northwest Ramp", "East Ramp", "South Ramp"]:
		var raw = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/prismarion_plan.json"))
		for route in raw.roads:
			if route.name != name: continue
			var a: Vector2 = center + Master.vector(route.points[0])
			var b: Vector2 = center + Master.vector(route.points[1])
			for i in range(20):
				var p: Vector2 = a.lerp(b, float(i) / 20)
				var q: Vector2 = a.lerp(b, float(i + 1) / 20)
				var rise: float = absf(world.surface_height_at(p.x, p.y) - world.surface_height_at(q.x, q.y))
				expect(rise / p.distance_to(q) < 0.18, name + " grade")
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/prismarion_plan.json"))
	for name in plan.road_ties:
		var join: Vector2 = center + Master.vector(plan.road_ties[name])
		expect(Master.path_distance(join) < 0.02 and world.atlas.roads().any(func (road):
			return road.name == name and minf(join.distance_to(road.a), join.distance_to(road.b)) < 0.025
		), name + " connects to the city")
	var checked := 0
	for plot in Master.plots():
		var district_key = "prismarion:%d" % plot.district
		if not society.live.has(district_key):
			var at: Vector2 = center + plot.approach
			game.teleport_player(Vector3(at.x, Master.GRADE + 0.25, at.y), "Prismarion district QA", false)
			await physics_frame
		var district = society.live.get(district_key)
		var house = district.get_node_or_null("Building_%d" % plot.index) if is_instance_valid(district) else null
		expect(house != null, "building %d streams in" % plot.index)
		if house == null: continue
		var proxy = society.proxy_live.get("prismarion_home_%d" % plot.index)
		expect(proxy != null and proxy.has_node("GroundedFoundation"), "distant foundation %d" % plot.index)
		expect(house.has_node("GroundedFoundation") and house.has_node("BuildingApproach"), "foundation and path %d" % plot.index)
		for x in [-0.5, 0.5]:
			for z in [-0.5, 0.5]:
				var corner: Vector2 = center + plot.p + Vector2(x * plot.w, z * plot.d).rotated(-plot.heading)
				var gap: float = house.global_position.y - world.surface_height_at(corner.x, corner.y)
				var foundation = house.get_node("GroundedFoundation")
				var ground_y: float = house.global_position.y - gap
				expect(gap >= -0.06 and gap < 1.25 and float(foundation.get_meta("bottom_world")) < ground_y - 0.1,
					"continuous plinth seated at corner %d (%f)" % [plot.index, gap])
		var entry = house.get_node("BuildingEntry")
		expect(game.teleport_player(entry.global_position, "Prismarion Entry QA", false, true), "stand at door %d" % plot.index)
		await physics_frame
		game.interact_with(entry)
		await physics_frame
		expect(world.interior_at(game.player.global_position) == "settlement_room", "enter %d" % plot.index)

		game.interact_with(world.settlement_room.level.get_node("ReturnToStreet") if world.settlement_room != null and world.settlement_room.level != null else null)
		await physics_frame
		expect(game.player.global_position.distance_to(entry.global_position) < 0.6, "leave %d" % plot.index)
		checked += 1
	expect(checked == 24, "tested 24 buildings")
	if failures == 0: print("PRISMARION_RUNTIME_PASS")
	quit(0 if failures == 0 else 1)



func check_deck(game, center: Vector2, points: PackedVector2Array, target: float, label: String) -> void:
	for i in range(1, 9):
		var at := center + points[0].lerp(points[1], float(i) / 9)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, target + 1, at.y), Vector3(at.x, target - 1, at.y), 1)
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
		expect(not hit.is_empty() and absf(hit.get("position", Vector3.ZERO).y - target) < 0.1, label + " deck collision")
