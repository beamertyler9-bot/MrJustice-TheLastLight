extends SceneTree

var game
var camera: Camera3D
var index := 0
var output := OS.get_environment("MRJUSTICE_CAPTURE_OUTPUT")

func _initialize() -> void:
	call_deferred("run")

func visit(p: Vector2) -> void:
	game.teleport_player(Vector3(p.x, game.world.surface_height_at(p.x, p.y) + 0.25, p.y), "Prismarion", false)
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
	var master = preload("res://scripts/prismarion_masterplan.gd")
	var center: Vector2 = master.CENTER
	var origin := Vector3(center.x, master.GRADE, center.y)
	camera = Camera3D.new()
	game.add_child(camera)
	camera.far = 1800
	camera.fov = 64
	camera.current = true
	await visit(center + Vector2(24, 3))
	await shot(origin, Vector3(1, 103, 108), Vector3(-11, -6, -5), Vector3(-8, 1, -2))
	await shot(origin, Vector3(24, 8.2, 23), Vector3(-7, -0.8, -2), Vector3(0, 8.0, -1))
	await visit(center + Vector2(-88, 15))
	await shot(origin, Vector3(-99, 12, 40), Vector3(2, -1.6, -3), Vector3(-104, -0.8, 20))
	await visit(center + Vector2(-95, 11))
	await shot(origin, Vector3(-116, 5.5, 11), Vector3(1, 0.5, -3), Vector3(-130, -1, 20))
	print("PRISMARION_CAPTURE_COMPLETE ", index)
	quit()
