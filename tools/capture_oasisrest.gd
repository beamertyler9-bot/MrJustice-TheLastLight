extends SceneTree

var game
var camera: Camera3D
var index := 0
var output := OS.get_environment("MRJUSTICE_CAPTURE_OUTPUT")

func _initialize() -> void:
	call_deferred("run")

func visit(p: Vector2) -> void:
	game.teleport_player(Vector3(p.x, game.world.surface_height_at(p.x, p.y) + 0.25, p.y), "Oasis Rest", false)
	for i in range(3): await physics_frame

func shot(origin: Vector3, start: Vector3, movement: Vector3, focus: Vector3) -> void:
	for i in range(24):
		camera.global_position = origin + start + movement * (float(i) / 23.0)
		camera.look_at(origin + focus)
		game.story.close_reading()
		await process_frame
		game.story.close_reading()
		await RenderingServer.frame_post_draw
		var path := output.path_join("frame_%04d.png" % index)
		assert(root.get_texture().get_image().save_png(path) == OK, path)
		index += 1

func run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://scenes/main.tscn").instantiate()
	game.defer_world_until_journey = true
	root.add_child(game)
	await process_frame
	await game.start_journey(false)
	game.set_mode("play")
	game.story.close_reading()
	var master = preload("res://scripts/oasisrest_masterplan.gd")
	var center: Vector2 = master.CENTER
	var origin := Vector3(center.x, master.GRADE, center.y)
	camera = Camera3D.new()
	game.add_child(camera)
	camera.far = 1800
	camera.fov = 62
	camera.current = true
	await visit(center + Vector2(3, -18))
	await shot(origin, Vector3(16, 54, 76), Vector3(-9, -5, -4), Vector3(1, 0, -5))
	await shot(origin, Vector3(-17, 9, 22), Vector3(5, -1.3, -1.5), Vector3(1, 0.2, 4))
	await visit(center + Vector2(-14, -30))
	await shot(origin, Vector3(-7, 6.5, -43), Vector3(-4, -1.9, 0.6), Vector3(-24, 1.0, -33))
	var inn = game.world.society.live["oasisrest:0"].get_node("Building_0")
	var entry = inn.get_node("BuildingEntry")
	game.teleport_player(entry.global_position, "Caravan Inn", false, true)
	await physics_frame
	game.interact_with(entry)
	for i in range(3): await physics_frame
	await shot(inn.global_position, inn.global_basis * Vector3(1.8, 1.78, 3.6),
		inn.global_basis * Vector3(-0.45, 0.04, -0.62), inn.global_basis * Vector3(-0.5, 1.1, -2.8))
	print("OASISREST_CAPTURE_COMPLETE ", index)
	quit()
