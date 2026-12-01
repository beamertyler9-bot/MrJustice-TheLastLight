extends SceneTree
var game
var failures: Array[String] = []
func expect(ok: bool, label: String):
 if not ok: failures.append(label); print("FAIL: ", label)
func _initialize():
 create_timer(300).timeout.connect(func (): print("FAIL: density timeout"); quit(1)); call_deferred("run")
func run():
 game = load("res://scenes/main.tscn").instantiate(); game.defer_world_until_journey = true; root.add_child(game)
 await process_frame
 await game.start_journey(false); game.set_mode("play"); game.story.close_reading()
 for id in ["brindlewick", "alderhaven"]:
  var site: Dictionary = game.world.atlas.sites().filter(func (s): return s.id == id)[0]
  var p = site.pos + Vector2(0, 22)
  game.teleport_player(Vector3(p.x, game.world.surface_height_at(p.x, p.y) + 0.25, p.y), "Density QA", false)
  for i in range(3): await physics_frame
  var art = game.world.society.get_node("BrindlewickBlueprintInfrastructure" if id == "brindlewick" else "AlderhavenBlueprintInfrastructure")
  var life = art.get_node("TownLife")
  expect(life.get_meta("canopy_count", 0) >= (18 if id == "brindlewick" else 40), "substantial tree canopy " + id)
  expect(life.get_meta("garden_count", 0) >= (5 if id == "brindlewick" else 12), "planted garden courts " + id)
  expect(life.find_children("GardenCourt_*", "Node3D", true, false).size() == life.get_meta("garden_count", 0), "gardens are constructed " + id)
  expect(game.world.residents.filter(func (n): return is_instance_valid(n) and n.get_meta("density_market_worker", "") == id).size() == life.get_meta("new_market_count", 0), "workers staff the market " + id)
  for bed in life.find_children("GardenCourt_*", "Node3D", true, false):
   var soils = bed.get_children().filter(func (n): return n is MeshInstance3D and n.mesh is ArrayMesh)
   expect(not soils.is_empty(), "rendered soil exists " + id)
   if soils.is_empty(): continue
   var soil = soils[0]; var verts: PackedVector3Array = soil.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
   for i in range(0, verts.size() - 2, 3):
    var a: Vector3 = soil.to_global(verts[i]); var b: Vector3 = soil.to_global(verts[i + 1]); var c: Vector3 = soil.to_global(verts[i + 2])
    expect((b - a).cross(c - a).y < 0, "soil uses Godot upward-facing clockwise winding " + id)
    var center = (a + b + c) / 3.0
    expect(absf(center.y - game.world.surface_height_at(center.x, center.z) - 0.03) < 0.002, "soil matches terrain triangles " + id)
  expect(life.get_meta("purposeful_area", 0) >= (450 if id == "brindlewick" else 1000), "large spaces gain a purpose " + id)
  expect(life.get_meta("new_market_count", 0) >= 3, "coherent market cluster " + id)
  print("DENSITY ", id, " canopy=", life.get_meta("canopy_count", 0), " gardens=", life.get_meta("garden_count", 0), " filled_area=", life.get_meta("purposeful_area", 0), " market=", life.get_meta("new_market_count", 0))
  for row in life.get_meta("density_placements", []): expect(life.clear_spot(row.p, row.size, false), "density clusters preserve routes " + id)
 if failures.is_empty(): print("TOWN_DENSITY_RUNTIME_PASS"); quit(0)
 else: quit(1)
