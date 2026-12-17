extends SceneTree

const FloorPlan = preload("res://scripts/room_furniture_plan.gd")

func _initialize() -> void:
	create_timer(100).timeout.connect(func (): quit(1))
	call_deferred("run")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.defer_world_until_journey = true
	root.add_child(game)
	await process_frame
	await game.start_journey(false)
	game.story.close_reading()
	game.set_mode("play")
	var world = game.world
	var site: Vector2 = world.atlas.nodes.brindlewick
	var point := site + Vector2(10, 25)
	assert(game.teleport_player(Vector3(point.x, world.height_at(point.x, point.y) + 0.25, point.y), "Brindlewick", false))
	await physics_frame
	var ward: Node3D = world.society.live["brindlewick:0"]
	var tested := 0
	var vendors := 0
	var staged_uses := {}
	var active_counters := 0
	var placed_zones := 0
	for house in ward.get_children():
		if not house.get_meta("separate_interior", false): continue
		var entry: Node3D = house.get_node("BuildingEntry")
		assert(house.has_node("ExteriorShellBlocker"))
		assert(house.has_node("IndividualStreetFront/ProjectingStreetFront"))
		assert(not house.get_node("HouseholdInterior").visible)
		var style: String = house.get_meta("building_form")
		if style != "cottage":
			var roof: Node3D = house.get_node("ReplacementArchitecture/PurposeRoofFrame")
			assert(roof.find_children("*", "StaticBody3D", true, false).size() > 1)
			var plot_id: String = house.get_meta("plot_id")
			var proxy: Node3D = world.society.proxy_live.get(plot_id)
			if is_instance_valid(proxy):
				assert(proxy.has_node("ReplacementArchitecture/PurposeRoofFrame"))
				assert(proxy.get_node("ReplacementArchitecture").get_meta("purpose_roof") == style)
		assert(game.teleport_player(entry.global_position, "Doorstep", false, true))
		await physics_frame
		var solid = PhysicsRayQueryParameters3D.create(house.to_global(Vector3(0, 6, 0)), house.to_global(Vector3.ZERO), 1)
		solid.hit_from_inside = true
		assert(not world.get_world_3d().direct_space_state.intersect_ray(solid).is_empty(), "Closed building collision")
		game.interact_with(entry)
		assert(world.interior_at(game.player.global_position) == "settlement_room", str(house.name))
		assert(game.state.player_position.distance_to(entry.global_position) < 0.1)
		var manager: Node3D = world.settlement_room
		assert(manager.level.is_ancestor_of(manager.contents) and not house.is_ancestor_of(manager.contents))
		assert(game.player.global_position.distance_to(entry.global_position) > 1000.0)
		if is_instance_valid(manager.vendor):
			assert(manager.level.is_ancestor_of(manager.vendor) and manager.vendor.is_visible_in_tree())
			assert(manager.level.has_node("OccupiedRoom/CounterInUse"))
			var shopkeeper = manager.vendor
			var station: Vector3 = manager.level.to_global(shopkeeper.counter_task)
			var reach: Vector3 = station - shopkeeper.global_position
			assert(Vector2(reach.x, reach.z).length() < 0.85)
			shopkeeper.rotation.y = atan2(reach.x, reach.z)
			shopkeeper.animate(0.2, false, false)
			assert(shopkeeper.imported_actor.task_weight > 0.2)
			active_counters += 1
			vendors += 1
		await physics_frame
		var daily_life: Node3D = manager.level.get_node("DailyLife")
		assert(manager.level.has_node("OccupiedRoom/CoatAndSatchel"))
		assert(manager.level.has_node("OccupiedRoom/LamplightOverTheAisle"))
		assert(daily_life.has_node("UsedWallRack"))
		var fixed_furniture := FloorPlan.floor_obstacles(manager.level, manager.contents)
		var new_furniture := FloorPlan.floor_obstacles(manager.level, daily_life)
		for item in new_furniture:
			for original in fixed_furniture:
				assert(not item.grow(-0.02).intersects(original), "Furniture overlaps an existing fixture in " + str(house.name))
			if is_instance_valid(manager.vendor):
				var keeper: Vector3 = manager.vendor.position
				var service_space := Rect2(Vector2(keeper.x - 0.33, keeper.z - 0.56), Vector2(0.66, 1.12))
				assert(not item.grow(-0.02).intersects(service_space), "Furniture blocks the shopkeeper's work space")
		for fixture in ["HearthSeating", "TavernTable", "ReadersDesk", "BakersPrepTable", "SortingAndPacking", "ReadingCommons", "SharedSupper", "SmithsRepairBench", "WallStorage", "LinenChest", "GuestBunk"]:
			if daily_life.has_node(fixture):
				staged_uses[style] = true
				placed_zones += 1
		if style == "cottage":
			var profile: Dictionary = house.get_meta("interior_profile")
			var half_depth: float = (float(house.get_meta("building_depth")) - 0.4) * 0.5
			assert(absf(profile.bed.z - 1.3 + half_depth) < 0.15, "Bed headboard belongs at the rear wall")
		var clearance := CapsuleShape3D.new()
		clearance.radius = 0.3
		clearance.height = 1.26
		var aisle := PhysicsShapeQueryParameters3D.new()
		aisle.shape = clearance
		aisle.collision_mask = 1
		aisle.exclude = [game.player.get_rid()]
		var inside_start: Vector3 = manager.level.to_local(game.player.global_position)
		for step in range(5):
			var in_room := Vector3(0, 0.76, lerpf(inside_start.z, 0.3, step * 0.25))
			aisle.transform = Transform3D(Basis.IDENTITY, manager.level.to_global(in_room))
			assert(world.get_world_3d().direct_space_state.intersect_shape(aisle, 1).is_empty(), "Aisle blocked in " + str(house.name))
		var floor_ray = PhysicsRayQueryParameters3D.create(game.player.global_position + Vector3.UP, game.player.global_position - Vector3.UP, 1)
		assert(not world.get_world_3d().direct_space_state.intersect_ray(floor_ray).is_empty())
		game.interact_with(manager.level.get_node("ReturnToStreet"))
		assert(game.player.global_position.distance_to(entry.global_position) < 0.6)
		assert(manager.level == null and house.has_node("HouseholdInterior"))
		tested += 1
	assert(tested > 5 and vendors > 0 and staged_uses.size() >= 4 and active_counters == vendors)
	var sites = preload("res://scripts/region_sites.gd")
	var gate: Vector3 = sites.gate_point(world.atlas, "valley-d01")
	assert(game.teleport_player(gate, "Crypt", false))
	await physics_frame
	var mouth: Node3D = world.regional.mouths["valley-d01"]
	assert(mouth.has_node("SealedDungeonThreshold"))
	var facade_ray := PhysicsRayQueryParameters3D.create(mouth.to_global(Vector3(0, 1.2, 1.2)), mouth.to_global(Vector3(0, 1.2, -1.1)), 1)
	assert(not world.get_world_3d().direct_space_state.intersect_ray(facade_ray).is_empty(), "Crypt entrance is physically solid")
	for node in mouth.get_children():
		if node.get_meta("id", "") != "site_enter_valley-d01": continue
		assert(game.teleport_player(node.global_position, "Crypt door", false, true))
		game.interact_with(node)
		assert(world.interior_at(game.player.global_position) == "dungeon")
		break
	print("SETTLEMENT_ROOMS_PASS ", tested, " separate rooms, ", vendors, " active counters, ", staged_uses.size(), " room uses, ", placed_zones, " fitted zones, and sealed crypt portal")
	quit()
