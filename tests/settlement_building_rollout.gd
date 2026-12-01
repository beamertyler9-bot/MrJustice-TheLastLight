extends SceneTree

const Atlas = preload("res://scripts/world_atlas.gd")
const Settlements = preload("res://scripts/regional_settlements.gd")
const Places = preload("res://scripts/locations.gd")
const Architecture = preload("res://scripts/village_architecture.gd")
const Room = preload("res://scripts/settlement_rooms.gd")
const Plan = preload("res://scripts/room_furniture_plan.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var atlas := Atlas.new()
	var stage := Node3D.new()
	root.add_child(stage)
	var rooms := Room.new()
	stage.add_child(rooms)
	var settlements := 0
	var total := 0
	var desks := 0
	var racks := 0
	for site in atlas.sites():
		if site.kind not in ["city", "town"]: continue
		settlements += 1
		for plot in Settlements.plan(atlas, site).plots:
			var identity: String = site.id + "_home_" + str(plot.index)
			var home := Places.building(stage, Vector3.ZERO, plot.w, plot.d, site.wall_color, site.roof_color, 0.0, str(plot.get("title", "Home")), identity, plot.purpose, site.region)
			var front := home.get_node("RegionalBuildingFront") as Node3D
			assert(not front.find_children("*", "StaticBody3D", true, false).is_empty(), identity + " facade collision")
			var vista := Node3D.new()
			vista.set_meta("purpose", plot.purpose)
			stage.add_child(vista)
			Architecture.build(vista, plot.w, plot.d, site.region, identity, site.wall_color, site.roof_color, false)
			var proxy := vista.get_node("RegionalBuildingFront") as Node3D
			assert(front.get_child(0).transform == proxy.get_child(0).transform, identity + " proxy silhouette")
			assert(proxy.find_children("*", "StaticBody3D", true, false).is_empty(), identity + " proxy collision")
			vista.free()
			var entry := home.get_node("BuildingEntry") as Node3D
			var spawn := rooms.open(home, entry.global_position)
			assert(rooms.contains(spawn), identity + " portal")
			var level := rooms.level
			var art := level.get_node("RegionalRoomDetails")
			var aisle := Rect2(-0.77, -float(plot.d) * 0.5, 1.54, plot.d)
			var fixed := Plan.floor_obstacles(level, rooms.contents)
			fixed.append_array(Plan.floor_obstacles(level, level.get_node("DailyLife")))
			for shape in Plan.floor_obstacles(level, art):
				assert(not shape.intersects(aisle), identity + " aisle obstructed")
				for obstacle in fixed:
					assert(not shape.intersects(obstacle), identity + " wall fixture intersects furniture")
				racks += 1
			var desk := level.find_child("ReadersDesk", true, false) as Node3D
			if desk != null:
				var seat := desk.get_node("DeskSeat/DeskChair") as Node3D
				assert(seat.global_basis.z.normalized().dot((desk.global_position - seat.global_position).normalized()) > 0.85, identity + " chair direction")
				var clearance := level.to_local(desk.to_global(desk.get_meta("desk_approach")))
				for obstacle in fixed:
					assert(not obstacle.intersects(Rect2(clearance.x - 0.18, clearance.z - 0.18, 0.36, 0.36)), identity + " desk approach")
				desks += 1
			rooms.close()
			assert(not rooms.contains(spawn) and home.has_node("HouseholdInterior"), identity + " room cleanup")
			home.free()
			total += 1
		print("CHECKED ", site.id)
		await process_frame
	print("SETTLEMENT_BUILDING_ROLLOUT_PASS ", total, " plots across ", settlements, " settlements, ", desks, " desks, ", racks, " fitted wall stations")
	quit()
