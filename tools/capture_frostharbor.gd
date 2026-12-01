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
 var city: Dictionary = game.world.atlas.sites().filter(func (s): return s.id == "frostharbor")[0]
 var cam = Camera3D.new(); game.add_child(cam); cam.far = 2000; cam.fov = 63; cam.current = true
 var h: float = game.world.height_at(city.pos.x, city.pos.y)
 await visit(city.pos + Vector2(1, -4), "Frostharbor")
 for i in range(36):
  cam.global_position = Vector3(city.pos.x + 52 - i * 0.14, h + 34, city.pos.y + 62)
  cam.look_at(Vector3(city.pos.x, h + 2, city.pos.y - 6))
  await frame()
 print("CAPTURE_OVERVIEW")
 for i in range(36):
  cam.global_position = Vector3(city.pos.x - 12 + i * 0.12, h + 6, city.pos.y - 23)
  cam.look_at(Vector3(city.pos.x + 6, h + 1, city.pos.y - 7))
  await frame()
 print("CAPTURE_MARKET")
 for i in range(36):
  cam.global_position = Vector3(city.pos.x - 13 + i * 0.12, h + 7, city.pos.y + 22)
  cam.look_at(Vector3(city.pos.x + 25, h + 1, city.pos.y + 12))
  await frame()
 var ward = game.world.society.live["frostharbor:0"]
 var forge = ward.get_node("Building_7")
 var entry = forge.get_node("BuildingEntry")
 game.teleport_player(entry.global_position, "Stone & Pine forge", false, true)
 await physics_frame
 game.interact_with(entry)
 for i in range(3): await physics_frame
 for i in range(36):
  cam.global_position = forge.to_global(Vector3(1.8 - i * 0.022, 1.65, 2.8))
  cam.look_at(forge.to_global(Vector3(0, 1.0, -4.9)))
  await frame()
 print("CAPTURE_COMPLETE ", index)
 quit()
