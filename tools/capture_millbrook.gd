extends SceneTree

var game
var camera: Camera3D
var index := 0
var output := OS.get_environment("MRJUSTICE_CAPTURE_OUTPUT")

func _initialize() -> void:
	call_deferred("run")

func frame() -> void:
	game.story.close_reading()
	await process_frame
	game.story.close_reading()
	await RenderingServer.frame_post_draw
	var path := output.path_join("frame_%04d.png" % index)
	var result := root.get_texture().get_image().save_png(path)
	assert(result == OK, path)
	index += 1

func visit(p: Vector2, title: String) -> void:
	game.teleport_player(Vector3(p.x, game.world.surface_height_at(p.x, p.y) + 0.25, p.y), title, false)
	for i in range(3): await physics_frame

func shot(origin: Vector3, start: Vector3, movement: Vector3, focus: Vector3) -> void:
	for i in range(32):
		camera.global_position = origin + start + movement * (float(i) / 31.0)
		camera.look_at(origin + focus)
		await frame()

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
	var center: Vector2 = preload("res://scripts/millbrook_masterplan.gd").CENTER
	var origin := Vector3(center.x, 41.08, center.y)
	camera = Camera3D.new()
	game.add_child(camera)
	camera.far = 1800
	camera.fov = 60
	camera.current = true
	await visit(center + Vector2(11, 2), "Millbrook")
	await shot(origin, Vector3(1, 44, 84), Vector3(13, -5, -6), Vector3(20, 0, 0))
	await shot(origin, Vector3(17, 7.0, 31), Vector3(-5, -1.3, -3), Vector3(10, 1.1, 12))
	await visit(center + Vector2(56, 0.2), "Mill Footbridge")
	await shot(origin, Vector3(53, 6, 17), Vector3(3, -1.2, -4), Vector3(68, 1.35, 2.1))
	var mill = game.world.society.live["millbrook:0"].get_node("Building_3")
	var entry = mill.get_node("BuildingEntry")
	game.teleport_player(entry.global_position, "Millbrook Watermill", false, true)
	await physics_frame
	game.interact_with(entry)
	for i in range(3): await physics_frame
	await shot(mill.global_position, mill.global_basis * Vector3(1.2, 1.8, 3.4),
		mill.global_basis * Vector3(-0.8, 0.05, -0.4), mill.global_basis * Vector3(-2.5, 1.05, -2.65))
	print("CAPTURE_COMPLETE ", index)
	quit()
