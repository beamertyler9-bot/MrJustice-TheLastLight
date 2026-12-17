extends SceneTree
var game
var index = 0
var output = OS.get_environment("MRJUSTICE_CAPTURE_OUTPUT")
func _initialize(): call_deferred("run")
func frame():
 for i in range(2): game.story.close_reading(); await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(output + "/frame_%04d.png" % index); index += 1
func visit(p: Vector2, title: String):
 game.teleport_player(Vector3(p.x, game.world.surface_height_at(p.x, p.y) + 0.25, p.y), title, false)
 for i in range(3): await physics_frame
func run():
 root.size = Vector2i(960, 540); DirAccess.make_dir_recursive_absolute(output)
 game = load("res://scenes/main.tscn").instantiate(); game.defer_world_until_journey = true; root.add_child(game)
 await process_frame
 print("CAPTURE_START"); await game.start_journey(false); game.set_mode("play"); game.story.close_reading()
 var city: Dictionary = game.world.atlas.sites().filter(func (s): return s.id == "bellcrown")[0]
 var cam = Camera3D.new(); game.add_child(cam); cam.far = 2000; cam.fov = 63; cam.current = true
 var h: float = game.world.height_at(city.pos.x, city.pos.y)
 await visit(city.pos + Vector2(0, 22), "Bellcrown — Bellcourt and Timbermarket")
 for i in range(36):
  cam.global_position = Vector3(city.pos.x + 46 - float(i) * 0.15, h + 29, city.pos.y + 49)
  cam.look_at(Vector3(city.pos.x, h + 5, city.pos.y - 4)); await frame()
 print("CAPTURE_BELLCOURT")
 await visit(city.pos + Vector2(-31, 31), "Bellcrown — planted courts")
 for i in range(36):
  cam.global_position = Vector3(city.pos.x - 13 - float(i) * 0.12, h + 13, city.pos.y + 64)
  cam.look_at(Vector3(city.pos.x - 47, h + 1, city.pos.y + 46)); await frame()
 print("CAPTURE_COURTS")
 await visit(city.pos + Vector2(0, 22), "Bellcrown — market streets")
 for i in range(36):
  cam.global_position = Vector3(city.pos.x - 22 + float(i) * 0.12, h + 5, city.pos.y + 13)
  cam.look_at(Vector3(city.pos.x + 10, h + 2, city.pos.y - 6)); await frame()
 print("CAPTURE_COMPLETE ", index); quit()
