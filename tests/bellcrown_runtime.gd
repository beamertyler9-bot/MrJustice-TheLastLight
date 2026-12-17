extends SceneTree
var game
var failures = []
func expect(ok: bool, label: String):
 if not ok: failures.append(label); print("FAIL: ", label)
func _initialize():
 create_timer(300).timeout.connect(func (): print("FAIL: timeout"); quit(1)); call_deferred("run")
func settle():
 for i in range(3): await physics_frame
func visit(p: Vector2):
 game.teleport_player(Vector3(p.x, game.world.surface_height_at(p.x, p.y) + 0.25, p.y), "Bellcrown QA", false); await settle()
func run():
 game = load("res://scenes/main.tscn").instantiate(); game.defer_world_until_journey = true; root.add_child(game)
 await process_frame
 await game.start_journey(false); game.set_mode("play"); game.story.close_reading()
 var world = game.world; var society = world.society
 var site: Dictionary = world.atlas.sites().filter(func (s): return s.id == "bellcrown")[0]
 var master = load("res://scripts/bellcrown_masterplan.gd"); var visited = {}; var named = {}
 for district in master.DISTRICTS:
  await visit(site.pos + district.p)
  var ward_index = master.DISTRICTS.find(district); var ward = society.live.get("bellcrown:%d" % ward_index)
  expect(ward != null, "ward loaded")
  if ward == null: continue
  for actor in world.residents:
   if is_instance_valid(actor) and str(actor.get_meta("id", "")).begins_with("timbermarket_"): named[actor.get_meta("id")] = true
  for plot in master.plots():
   if plot.district != ward_index: continue
   var house = ward.get_node_or_null("Building_%d" % plot.index)
   expect(house != null, "building %d" % plot.index)
   if house == null: continue
   visited[plot.index] = true
   expect(house.has_node("GroundedFoundation"), "foundation %d" % plot.index)
   expect(house.has_node("BuildingApproach"), "approach %d" % plot.index)
   var entry = house.get_node("BuildingEntry")
   game.teleport_player(entry.global_position, "Entry QA", false, true); game.interact_with(entry); await settle()
   expect(world.interior_at(game.player.global_position) == "settlement_room", "enter %d" % plot.index)
   game.interact_with(world.settlement_room.level.get_node("ReturnToStreet") if world.settlement_room != null and world.settlement_room.level != null else null); await settle()
   expect(game.player.global_position.distance_to(entry.global_position) < 0.6, "exit %d" % plot.index)
 expect(visited.size() == 36, "36 buildings tested"); expect(named.size() == 8, "eight original named residents")
 await visit(site.pos + Vector2(0, 22))
 var art = society.get_node_or_null("BellcrownBlueprintInfrastructure")
 expect(art != null, "civic infrastructure"); expect(world.locations.get_node_or_null("Bellcrown") == null, "no duplicate legacy city")
 if art != null:
  var life = art.get_node("TownLife")
  print("BELL_DENSITY canopy=", life.get_meta("canopy_count"), " garden=", life.get_meta("garden_count"), " market=", life.get_meta("new_market_count"))
  expect(life.get_meta("canopy_count") >= 16, "native canopy"); expect(life.get_meta("garden_count") >= 6, "planted courts"); expect(life.get_meta("new_market_count") == 4, "staffed kiosks")
 var L = load("res://scripts/mosswake_layouts.gd")
 print("QA_BEGIN_CAVES")
 for id in ["rootglow", "cedarwatch"]:
  print("QA_CAVE ", id)
  var at: Vector3 = L.gate_point(world.atlas, id)
  var expected = world.atlas.nodes.bellcrown - Vector2(30, 0) + L.GATES[id] + Vector2(0, 4)
  expect(Vector2(at.x, at.z).distance_to(expected) < 0.01, "gate relative to relocated Bellcrown " + id)
  game.teleport_player(at, "Gate QA", false); await settle()
  var entries = world.find_children("mosswake_gate_" + id, "Node3D", true, false)
  expect(entries.size() == 1, "one gate " + id)
  if entries.is_empty(): continue
  game.teleport_player(entries[0].global_position, "Ring QA", false, true); await settle()
  print("QA_INTERACT ", id, " usable=", game.usable_node(entries[0]), " position=", game.player.position)
  game.interact_with(entries[0]); await settle(); expect(L.interior_at(game.player.position) == id, "enter cave " + id)
  var exits = world.find_children("mosswake_exit_" + id, "Node3D", true, false)
  expect(exits.size() == 1, "cave exit " + id)
  if not exits.is_empty():
   game.teleport_player(exits[0].global_position, "Exit ring QA", false, true); await settle()
   game.interact_with(exits[0]); await settle(); expect(game.player.position.distance_to(at) < 0.8, "return cave " + id)
 print("QA_END_CAVES")
 await visit(Vector2(450, 450)); expect(society.get_node_or_null("BellcrownBlueprintInfrastructure") == null, "unload civic")
 var placed = game.state.workbench_placed; var position_saved: Vector3 = game.state.workbench_position
 var shop: Vector2 = site.pos + master.plots()[28].p
 game.state.workbench_placed = true; game.state.workbench_position = Vector3(shop.x, world.height_at(shop.x, shop.y), shop.y)
 await visit(site.pos + Vector2(0, 22))
 var fenna = world.residents.filter(func (n): return is_instance_valid(n) and n.get_meta("id", "") == "timbermarket_herbalist")
 expect(fenna.size() == 1, "displaced Fenna preserved")
 if not fenna.is_empty(): expect(fenna[0].get_meta("shop") == "alchemist", "displaced Fenna trade")
 await visit(Vector2(450, 450)); game.state.workbench_placed = placed; game.state.workbench_position = position_saved
 print("QA_SAVED_COMPLETE")
 await visit(site.pos + Vector2(0, -78))
 var watcher = world.residents.filter(func (n): return is_instance_valid(n) and n.get_meta("id", "") == "timbermarket_watcher")
 expect(watcher.size() == 1, "watcher present")
 if not watcher.is_empty(): expect(watcher[0].route.size() > 1, "bounded walking route")
 var ids = {}
 for actor in world.residents:
  if not is_instance_valid(actor): continue
  var id: String = actor.get_meta("id", ""); expect(not ids.has(id), "unique actor " + id); ids[id] = true
 print("QA_FINISHED failures=", failures.size())
 if failures.is_empty(): print("BELLCROWN_RUNTIME_PASS"); quit()
 else: quit(1)
