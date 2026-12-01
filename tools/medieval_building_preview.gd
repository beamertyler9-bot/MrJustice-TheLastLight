extends SceneTree



const P = preload("res://scripts/locations.gd")
const B = preload("res://scripts/build.gd")
const Floor = preload("res://scripts/room_furniture_plan.gd")
const Sites = preload("res://scripts/region_sites.gd")
const Mosswake = preload("res://scripts/mosswake_layouts.gd")
const CONCEPTS := [
	["Baycross Hall House", "hall_house", "home", "#c8a17c", "#6a5e52", 9.1, 10.0, -14.0],
	["Shutter & Sheaf Shop", "shop_house", "stores", "#d4b691", "#79553d", 9.4, 9.0, 0.0],
	["Lanternwrights' Guild Archive", "guild_archive", "library", "#d4bf9e", "#485f68", 11.2, 11.6, 15.0],
]
var game
var camera: Camera3D
var capture_dir := OS.get_environment("MRJUSTICE_CAPTURE_OUTPUT")
var verify := "--verify" in OS.get_cmdline_user_args()
var houses: Array[Node3D] = []

func _initialize() -> void:
	if verify or not capture_dir.is_empty(): create_timer(200).timeout.connect(func (): quit(1))
	call_deferred("run")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.defer_world_until_journey = true
	root.add_child(game)
	await process_frame
	await game.start_journey(false)
	game.story.close_reading()
	game.set_mode("play")
	var world = game.world
	var near: Vector2 = world.atlas.nodes.brindlewick + Vector2(0, 28)
	var height: float = world.surface_height_at(near.x, near.y) + 18.0
	var lane := Node3D.new()
	lane.name = "MedievalConcepts"
	lane.position = Vector3(near.x, height, near.y)
	world.add_child(lane)
	B.box(lane, Vector3(0, -0.27, 4), Vector3(53, 0.5, 28), B.world_surface("stone", "#867867"), true)
	for row in range(4):
		B.box(lane, Vector3(0, -0.008, 8.2 + row * 0.73), Vector3(52, 0.035, 0.66), B.world_surface("timber", "#76654e"))
	for info in CONCEPTS:
		var house := P.building(lane, Vector3(info[7], 0, 0), info[5], info[6], info[3], info[4], 0.0, info[0], "concept_" + info[1], info[2], 9, info[1])
		houses.append(house)
		B.batch_static(house)
		if info[2] == "stores":
			P.npc(world, lane, "concept_shopkeeper", "Nessa Sheaf", "#80644e", "general",
				["The goods on the shelf came in this morning."], "human", "shopkeeper",
				PackedVector3Array([house.global_position]), "", Vector3.ZERO, house)
	assert(game.teleport_player(lane.to_global(Vector3(0, 0.22, 10)), "Medieval Building Concepts", false, true))
	if verify:
		await verify_all()
	elif not capture_dir.is_empty():
		await capture()
	else:
		game.toast("Walk up to a green ring to explore the three building concepts.", 8.0)

func verify_all() -> void:
	var world = game.world
	for house in houses:
		var entry: Node3D = house.get_node("BuildingEntry")
		assert(house.has_node("ConceptFront"))
		assert(house.has_node("ExteriorShellBlocker"))
		assert(game.teleport_player(entry.global_position, "Concept entry", false, true))
		await physics_frame
		game.interact_with(entry)
		assert(world.interior_at(game.player.global_position) == "settlement_room", str(house.name))
		var level: Node3D = world.settlement_room.level
		assert(level.has_node("ConceptRoom"))
		var desk := level.find_child("ReadersDesk", true, false) as Node3D
		if house.get_meta("purpose") == "stores": assert(is_instance_valid(world.settlement_room.vendor))
		if house.get_meta("purpose") == "library":
			assert(desk != null)
			await check_desk(desk, level)
		game.interact_with(level.get_node("ReturnToStreet"))
		assert(game.player.global_position.distance_to(entry.global_position) < 0.1)
	var tower: Node3D = game.wizard_tower
	var tower_entry: Node3D = tower.get_node("BuildingEntry")
	assert(tower.has_node("ObservatoryCrown"))
	assert(game.teleport_player(tower_entry.global_position, "Observatory", false, true))
	await physics_frame
	game.interact_with(tower_entry)
	assert(world.interior_at(game.player.global_position) == "settlement_room")
	var archive: Node3D = world.settlement_room.level
	assert(archive.is_ancestor_of(game.wizard_tower.get_altar()))
	assert(game.near_spell_altar())
	assert(game.open_spell_archive())
	game.set_mode("play")
	var study := archive.find_child("ReadersDesk", true, false) as Node3D
	assert(study != null)
	await check_desk(study, archive)
	game.interact_with(archive.get_node("ReturnToStreet"))
	assert(game.player.global_position.distance_to(tower_entry.global_position) < 0.1)
	var castle := "haunted-d01"
	assert(game.teleport_player(Sites.entry_point(castle), "Blackthorn", false))
	var keep: Node3D = world.regional.live
	var castle_desks := keep.find_children("ReadersDesk*", "Node3D", true, false)
	assert(castle_desks.size() >= 5)
	for desk in castle_desks:
		await check_desk(desk, desk.get_parent())
	var redoubt := "cedarwatch"
	assert(game.teleport_player(Mosswake.point(redoubt, Vector2(0, 3)), "Cedarwatch", false))
	assert(world.mosswake.live.has_node("GarrisonMapTable"))
	print("MEDIEVAL_CONCEPT_PASS ", houses.size(), " street concepts, tower archive, ", castle_desks.size(), " castle desks, Cedarwatch")
	quit()

func check_desk(desk: Node3D, room: Node3D) -> void:
	await physics_frame
	var chair := desk.get_node("DeskSeat/DeskChair") as Node3D
	assert((chair.global_basis.z.normalized()).dot((desk.global_position - chair.global_position).normalized()) > 0.8)
	var at: Vector3 = room.to_local(desk.to_global(desk.get_meta("desk_approach")))
	var clearance := Rect2(Vector2(at.x - 0.21, at.z - 0.21), Vector2(0.42, 0.42))
	for occupied in Floor.floor_obstacles(room, room):
		assert(not clearance.intersects(occupied), "Desk access blocked at " + str(desk.get_path()))

func capture() -> void:
	DirAccess.make_dir_recursive_absolute(capture_dir)
	game.hud.hide()
	game.player.set_physics_process(false)
	camera = Camera3D.new()
	game.add_child(camera)
	camera.fov = 59.0
	camera.near = 0.075
	var index := 0
	for house in houses:
		var entry := house.get_node("BuildingEntry") as Node3D
		var depth: float = house.get_meta("building_depth")
		assert(game.teleport_player(entry.global_position, "Concept", false, true))
		await shot(house.to_global(Vector3(5.3, 4.15, depth * 0.5 + 7.8)), house.to_global(Vector3(0, 2.58, 0)), index)
		index += 24
		game.interact_with(entry)
		var level: Node3D = game.world.settlement_room.level
		assert(level != null)
		var desk := level.find_child("ReadersDesk", true, false) as Node3D
		if desk != null:
			await shot(desk.to_global(Vector3(1.28, 2.28, 2.72)), desk.to_global(Vector3(0.0, 0.71, 0.43)), index)
		else:
			var target := Vector3(0.0, 0.91, -depth * 0.12)
			if house.get_meta("purpose") == "home":
				var home: Dictionary = house.get_meta("interior_profile")
				target.x = home.bed.x * 0.62
			await shot(level.to_global(Vector3(0.14, 2.43, depth * 0.5 - 0.67)), level.to_global(target), index)
		index += 24
		game.interact_with(level.get_node("ReturnToStreet"))
		print("CAPTURE ", house.name, " ", index)
	print("MEDIEVAL_CAPTURE_PASS ", index)
	quit()

func shot(at: Vector3, aim: Vector3, start: int) -> void:
	camera.current = true
	for offset in range(24):
		camera.global_position = at + ((aim - at).normalized() * 0.34 + Vector3(0.28, 0.02, 0.0)) * float(offset) / 23.0
		camera.look_at(aim)
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture_dir.path_join("shot-%03d.png" % (start + offset))) == OK)
