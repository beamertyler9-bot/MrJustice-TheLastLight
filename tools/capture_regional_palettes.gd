extends SceneTree

var game
var camera: Camera3D
var index := 0
var output := OS.get_environment("MRJUSTICE_CAPTURE_OUTPUT")

func _initialize() -> void:
	call_deferred("run")

func shot(site_id: String, landing: Vector2, eye: Vector3, focus: Vector3) -> void:
	var site: Dictionary = game.world.atlas.sites().filter(func (item): return item.id == site_id)[0]
	var p: Vector2 = site.pos + landing
	var y: float = game.world.surface_height_at(p.x, p.y)
	game.teleport_player(Vector3(p.x, y + 0.25, p.y), site.name, false)
	for i in range(3): await physics_frame
	var origin := Vector3(site.pos.x, y, site.pos.y)
	for i in range(16):
		camera.global_position = origin + eye + Vector3(float(i) * 0.2, 0, -float(i) * 0.13)
		camera.look_at(origin + focus)
		game.story.close_reading()
		await process_frame
		game.story.close_reading()
		await RenderingServer.frame_post_draw
		var path := output.path_join("frame_%04d.png" % index)
		assert(root.get_texture().get_image().save_png(path) == OK, path)
		index += 1
	print("PALETTE_SHOT ", site_id, " ", index)

func run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://scenes/main.tscn").instantiate()
	game.defer_world_until_journey = true
	root.add_child(game)
	await process_frame
	await game.start_journey(false)
	game.set_mode("play")
	camera = Camera3D.new()
	game.add_child(camera)
	camera.current = true
	camera.far = 1500
	camera.fov = 62
	await shot("brindlewick", Vector2(0, 15), Vector3(-35, 14, 32), Vector3(-9, 1, 5))
	await shot("reedford", Vector2(1, -4), Vector3(39, 15, -21), Vector3(13, 0, -4))
	await shot("fizzbridge", Vector2(0, 3), Vector3(24, 13, 34), Vector3(4, 1, 5))
	await shot("saffroncross", Vector2(4, 6), Vector3(40, 43, 66), Vector3(-5, 0, -1))
	await shot("saffroncross", Vector2(9, 7), Vector3(18, 7, 35), Vector3(4, 0.4, 15))
	await shot("frostharbor", Vector2(3, 1), Vector3(25, 16, 35), Vector3(2, 0, 4))
	await shot("prismarion", Vector2(0, 2), Vector3(45, 32, 61), Vector3(1, 2, 0))
	print("REGIONAL_PALETTE_CAPTURE_COMPLETE ", index)
	quit()
