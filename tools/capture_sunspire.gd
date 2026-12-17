extends SceneTree

var game
var camera: Camera3D
var index := 0
var output := OS.get_environment("MRJUSTICE_CAPTURE_OUTPUT")

func _initialize() -> void:
	call_deferred("run")

func visit(p: Vector2) -> void:
	game.teleport_player(Vector3(p.x, game.world.surface_height_at(p.x, p.y) + 0.25, p.y), "Sunspire", false)
	for i in range(3): await physics_frame

func shot(origin: Vector3, start: Vector3, movement: Vector3, focus: Vector3) -> void:
	for i in range(30):
		camera.global_position = origin + start + movement * (float(i) / 29.0)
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
	var master = preload("res://scripts/sunspire_masterplan.gd")
	var center: Vector2 = master.CENTER
	var origin := Vector3(center.x, master.GRADE, center.y)
	camera = Camera3D.new()
	game.add_child(camera)
	camera.far = 1800
	camera.fov = 64
	camera.current = true
	await visit(center)
	await shot(origin, Vector3(-5, 86, 82), Vector3(8, -7, -6), Vector3(-1, 0, -4))
	await visit(center + Vector2(-47, 11))
	await shot(origin, Vector3(-48, 9, 28), Vector3(7, -2, -4), Vector3(-26, 1.5, 13))
	await visit(center + Vector2(40, 22))
	await shot(origin, Vector3(41, 7.8, 28), Vector3(6, -1.2, -3), Vector3(48, 0.6, 9))
	await visit(center + Vector2(-78, -23))
	await shot(origin, Vector3(-93, 7.7, -34), Vector3(4, -2.0, -5), Vector3(-76, 2, -21))
	print("SUNSPIRE_CAPTURE_COMPLETE ", index)
	quit()
