extends SceneTree
var game
var failures: Array[String] = []
func expect(ok: bool, label: String):
 if not ok: failures.append(label); print("FAIL: ", label)
func settle(n: int = 3):
 for i in range(n): await physics_frame
func _initialize():
 create_timer(300).timeout.connect(func (): print("FAIL: town life timeout"); quit(1)); call_deferred("run")
func run():
 game = load("res://scenes/main.tscn").instantiate(); game.defer_world_until_journey = true; root.add_child(game)
 await process_frame
 await game.start_journey(false); game.set_mode("play"); game.story.close_reading()
 var world = game.world; var society = world.society
 var art = society.get_node_or_null("BrindlewickBlueprintInfrastructure")
 expect(art != null and art.has_node("TownLife"), "Brindlewick has lived-in dressing")
 var yard = art.get_node("BlacksmithYard") if art != null else null
 expect(yard != null and yard.has_node("SmithConnection"), "forge physically connects to building")
 if failures.size() > 0: quit(1); return
 for id in ["brindlewick", "alderhaven"]:
  var site: Dictionary = world.atlas.sites().filter(func (s): return s.id == id)[0]
  var at = site.pos + Vector2(0, 22)
  game.teleport_player(Vector3(at.x, world.surface_height_at(at.x, at.y) + 0.25, at.y), "Town life QA", false); await settle()
  var civic = society.get_node("BrindlewickBlueprintInfrastructure" if id == "brindlewick" else "AlderhavenBlueprintInfrastructure")
  var life = civic.get_node("TownLife")
  expect(life.find_children("Cell_*", "Node3D", false, false).size() > 3, "decorations batch in local cells " + id)
  var count = life.get_meta("prop_count", 0)
  print("TOWN_DRESSING ", id, " clusters=", count)
  expect(count >= (25 if id == "brindlewick" else 65), "meaningful dressing count " + id)
  for prop in life.get_meta("placements", []): expect(life.clear_spot(prop.p, prop.size, false), "props clear travel routes " + id)
  var actors = world.residents.filter(func (n): return is_instance_valid(n) and n.get_meta("town_life_site", "") == id)
  expect(actors.size() == 6, "six bounded active residents " + id)
  var before = []
  for actor in actors: before.append(actor.position)
  for i in range(240): await physics_frame
  var moved = 0
  for i in range(actors.size()):
   if actors[i].position.distance_to(before[i]) > 0.3: moved += 1
  expect(moved >= 2, "residents actually travel " + id)
  if id == "brindlewick":
   var smith = society.live["brindlewick:0"].get_node("Building_5")
   expect(smith.has_node("SmithYardEntry") and smith.has_node("SmithYardExit"), "rear shop portals")
   var entry = smith.get_node("SmithYardEntry")
   expect(game.teleport_player(entry.global_position, "Yard entrance QA", false, true), "stand on connected passage")
   game.interact_with(entry); await settle(1)
   expect(world.interior_at(game.player.global_position) == "settlement_room", "rear door enters shop")
   game.interact_with(world.settlement_room.level.get_node("ReturnToStreet") if world.settlement_room != null and world.settlement_room.level != null else null); await settle(1)
   expect(game.player.global_position.distance_to(entry.global_position) < 0.6, "rear door exits onto passage")
   game.player.yaw = -PI / 2; game.player.control_move = Vector2(0, -1)
   for i in range(70): await physics_frame
   game.player.control_move = Vector2.ZERO
   expect(game.player.global_position.x > 53.5, "walk continuously from rear passage onto yard")
   var hover = Vector3(0, world.height_at(0, 0) + 150, 0)
   game.teleport_player(hover, "Detail-only unload QA", false, true); world.stream_at(hover, true); await settle(3)
   expect(not society.live.has("brindlewick:0"), "detailed shop unloads while civic yard remains")
   expect(civic.has_node("BlacksmithYard/SmithConnection"), "connection retained with civic yard")
   game.teleport_player(Vector3(0, world.height_at(0, 22) + 0.25, 22), "Detail return QA", false); await settle(3)
   var returned = society.live["brindlewick:0"].get_node("Building_5")
   expect(returned.has_node("SmithYardEntry") and returned.has_node("SmithYardExit"), "rear door restored after detail reload")

 game.teleport_player(Vector3(450, world.height_at(450, 450) + 0.3, 450), "Unload dressing QA", false); await settle(3)
 expect(world.residents.filter(func (n): return is_instance_valid(n) and n.has_meta("town_life_site")).is_empty(), "ambient registry cleaned on unload")
 game.teleport_player(Vector3(0, world.height_at(0, 22) + 0.3, 22), "Return dressing QA", false); await settle(3)
 expect(world.residents.filter(func (n): return is_instance_valid(n) and n.get_meta("town_life_site", "") == "brindlewick").size() == 6, "no duplicate residents on return")
 if failures.is_empty(): print("TOWN_LIFE_RUNTIME_PASS towns=2 rear_portals=2 moving_residents=12"); quit(0)
 else: quit(1)
