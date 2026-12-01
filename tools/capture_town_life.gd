extends SceneTree
var game
var index = 0
var output = OS.get_environment("MRJUSTICE_CAPTURE_OUTPUT")
func _initialize(): call_deferred("run")
func frame():
 for i in range(2): game.story.close_reading(); await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(output + "/frame_%04d.png" % index); index += 1
func move_to(p: Vector2, label: String):
 game.teleport_player(Vector3(p.x, game.world.surface_height_at(p.x, p.y) + 0.24, p.y), label, false)
 for i in range(3): await physics_frame
func run():
 root.size = Vector2i(960, 540); DirAccess.make_dir_recursive_absolute(output)
 game = load("res://scenes/main.tscn").instantiate(); game.defer_world_until_journey = true; root.add_child(game)
 await process_frame
 print("CAPTURE_START"); await game.start_journey(false); game.set_mode("play"); game.story.close_reading()
 var h: float = game.world.height_at(0, 0)
 var cam = Camera3D.new(); game.add_child(cam); cam.far = 2000; cam.fov = 63; cam.current = true
 await move_to(Vector2(0, 22), "Brindlewick — market morning")
 for i in range(36):
  cam.global_position = Vector3(34 - float(i) * 0.12, h + 17, 37); cam.look_at(Vector3(-10, h + 1, 5)); await frame()
 print("CAPTURE_BRINDLEWICK")
 await move_to(Vector2(50.5, 15), "Bramm's connected forge")
 cam.fov = 62
 for i in range(36):
  cam.global_position = Vector3(64 - float(i) * 0.12, h + 4.8, 35); cam.look_at(Vector3(49, h + 1.5, 15)); await frame()
 print("CAPTURE_CONNECTION")
 await move_to(Vector2(0, 24), "Village green")
 cam.current = false; game.player.camera.current = true; game.player.yaw = 0; game.player.pitch = 0.1; game.player.cam_pivot_ready = false; game.player.control_move = Vector2(0, -0.65)
 for i in range(36): await frame()
 game.player.control_move = Vector2.ZERO; print("CAPTURE_STREET")
 var city: Dictionary = game.world.atlas.sites().filter(func (s): return s.id == "alderhaven")[0]
 await move_to(city.pos + Vector2(0, 22), "Alderhaven — Graham Market")
 cam.current = true; cam.fov = 58
 for i in range(36):
  cam.global_position = Vector3(city.pos.x + 24 - float(i) * 0.12, game.world.height_at(city.pos.x, city.pos.y) + 12, city.pos.y + 29)
  cam.look_at(Vector3(city.pos.x, game.world.height_at(city.pos.x, city.pos.y) + 1, city.pos.y - 2)); await frame()
 print("CAPTURE_ALDERHAVEN_MARKET")
 await move_to(city.pos + Vector2(43, 45), "Alderhaven — lived-in homes")
 for i in range(36):
  cam.global_position = Vector3(city.pos.x + 27 + float(i) * 0.12, game.world.height_at(city.pos.x + 65, city.pos.y + 65) + 10, city.pos.y + 100)
  cam.look_at(Vector3(city.pos.x + 68, game.world.height_at(city.pos.x + 65, city.pos.y + 65) + 1, city.pos.y + 70)); await frame()
 print("CAPTURE_COMPLETE ", index); quit()
