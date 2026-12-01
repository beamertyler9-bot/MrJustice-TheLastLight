extends Node3D

const B = preload("res://scripts/build.gd")
const P = preload("res://scripts/locations.gd")
const O = preload("res://scripts/world_overhaul.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
var world
var site: Dictionary
var plots: Array = []
var streets: Array = []
var placements: Array = []
var public_spaces: Array = []
var people: Array = []
var flutter: Array = []
var elapsed = 0.0
static func build(context, parent: Node3D, record: Dictionary):
 if parent.has_node("TownLife"): return
 var node = load("res://scripts/town_life.gd").new(); node.name = "TownLife"; parent.add_child(node)
 node.world = context; node.site = record
 var master = load("res://scripts/brindlewick_masterplan.gd") if record.id == "brindlewick" else load("res://scripts/alderhaven_masterplan.gd")
 if record.id == "bellcrown": master = load("res://scripts/bellcrown_masterplan.gd")
 if record.id == "frostharbor": master = load("res://scripts/frostharbor_masterplan.gd")
 if record.id == "fizzbridge": master = load("res://scripts/fizzbridge_masterplan.gd")
 if record.id == "grahamglen": master = load("res://scripts/grahamglen_masterplan.gd")
 if record.id == "ironbell": master = load("res://scripts/ironbell_masterplan.gd")
 if record.id == "reedford": master = load("res://scripts/reedford_masterplan.gd")
 if record.id == "millbrook": master = preload("res://scripts/millbrook_masterplan.gd")
 if record.id == "sunspire": master = preload("res://scripts/sunspire_masterplan.gd")
 if record.id == "oasisrest": master = preload("res://scripts/oasisrest_masterplan.gd")
 if record.id == "saffroncross": master = preload("res://scripts/saffroncross_masterplan.gd")
 if record.id == "prismarion": master = preload("res://scripts/prismarion_masterplan.gd")
 node.plots = master.plots(); node.streets = master.streets()
 node.populate(); node.set_meta("placements", node.placements); node.set_meta("prop_count", node.placements.size())
 node.partition_batches()
func ground(p: Vector2) -> Vector3: return Vector3(p.x, world.surface_height_at(site.pos.x + p.x, site.pos.y + p.y), p.y)
func clear_spot(p: Vector2, size: Vector2, other_props: bool = true) -> bool:
 var half = size * 0.5; var bounds = Rect2(site.pos + p - half, size).grow(0.25)
 if Occupancy.conflicts(world.state, bounds): return false
 for plot in plots:
  if Rect2(plot.p - plot.footprint * 0.5, plot.footprint).grow(0.6).intersects(Rect2(p - half, size)): return false
  var dir = Vector2(sin(plot.heading), cos(plot.heading)); var door = plot.p + dir * (plot.d * 0.5 + 1.5)
  if p.distance_to(Geometry2D.get_closest_point_to_segment(p, door, plot.approach)) < 1.3 + half.length(): return false
 for r in streets:
  if p.distance_to(Geometry2D.get_closest_point_to_segment(p, r.a, r.b)) < r.width * 0.5 + half.length() + 0.25: return false
 if site.id == "bellcrown":
  if Rect2(-29, -29, 58, 58).intersects(Rect2(p - half, size)): return false
  if p.distance_to(Vector2(36, -42)) < 10 + half.length(): return false
 elif site.id == "brindlewick":
  if Rect2(48, 7, 19, 23).intersects(Rect2(p - half, size)): return false
  for q in [Vector2(-7, -7), Vector2(7, 7), Vector2(7, -7), Vector2(-7, 6), Vector2(7, -1)]:
   if p.distance_to(q) < half.length() + 2.6: return false
 elif site.id not in ["frostharbor", "fizzbridge", "grahamglen", "ironbell", "reedford", "millbrook", "sunspire", "oasisrest", "saffroncross", "prismarion"]:
  if p.length() < 4.5 + half.length(): return false
  if Rect2(-107, 19, 37, 18).intersects(Rect2(p - half, size)): return false
  for q in [Vector2(-8, -8), Vector2(8, -8), Vector2(-8, 8), Vector2(8, 8)]:
   if p.distance_to(q) < half.length() + 2.4: return false
 if other_props:
  for space in public_spaces:
   if space.intersects(Rect2(p - half, size)): return false
  for prop in placements:
   if Rect2(prop.p - prop.size * 0.5, prop.size).grow(0.3).intersects(Rect2(p - half, size)): return false
 var y: float = world.surface_height_at(site.pos.x + p.x, site.pos.y + p.y)
 for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
  var q = p + corner * half
  if absf(world.surface_height_at(site.pos.x + q.x, site.pos.y + q.y) - y) > 0.28: return false
 return true
func prop(id: String, p: Vector2, size: Vector3, yaw: float = 0) -> Node3D:
 var footprint = Vector2(size.x, size.z)
 if not clear_spot(p, footprint): return null
 var node = O.fit(self, id, ground(p), size, yaw)
 if node != null: placements.append({"p": p, "size": footprint, "asset": id})
 return node
func populate():
 load("res://scripts/settlement_density.gd").populate(self)
 for plot in plots:
  if plot.get("expansion", false): continue
  var dir = Vector2(sin(plot.heading), cos(plot.heading)); var tangent = dir.orthogonal()
  for side in [-1, 1]:
   var p = plot.p + dir * (plot.d * 0.5 + 2.6) + tangent * float(side) * (plot.w * 0.5 - 0.6)
   var pot = prop("qprop_pot_1", p, Vector3(0.8, 0.6, 0.8))
   if pot != null: O.fit(self, "qnat_flower_3_group" if site.region == 9 else "qnat_flower_4_group", ground(p) + Vector3(0, 0.56, 0), Vector3(0.65, 0.65, 0.65))
  var rear = plot.p - dir * (plot.d * 0.5 + 2.2)
  prop("qprop_barrel", rear + tangent * 2, Vector3(0.9, 1.15, 0.9))
  prop("qprop_crate_wooden", rear - tangent * 2, Vector3(1.1, 0.85, 1.1))
  if plot.purpose == "home":
   laundry(rear + dir * -2, tangent)
  else:
   prop("qprop_farmcrate_apple", plot.p + dir * (plot.d * 0.5 + 3.7) + tangent * (plot.w * 0.5 + 1), Vector3(1.2, 0.7, 0.9))

 var candidates = [Vector2(-25, 17), Vector2(10, 10), Vector2(-26, -19), Vector2(-25, 25), Vector2(12, -17), Vector2(-14, 20)] if site.id == "brindlewick" else [Vector2(-31, -30), Vector2(30, 32), Vector2(-28, 31), Vector2(30, -29), Vector2(-65, 74), Vector2(65, 72), Vector2(79, -66), Vector2(-60, -69)]
 if site.id == "bellcrown": candidates = [Vector2(-53, -46), Vector2(-42, 46), Vector2(52, 46), Vector2(50, -47)]
 if site.id == "frostharbor": candidates = [Vector2(-9, -12), Vector2(0, 20), Vector2(42, 32)]
 if site.id in ["fizzbridge", "grahamglen", "ironbell", "reedford", "millbrook", "sunspire", "oasisrest", "saffroncross", "prismarion"]: candidates = []
 for i in range(candidates.size()):
  var p: Vector2 = candidates[i]
  if i % 3 == 0: market(p, i)
  elif i % 3 == 1: picnic(p)
  else: prop("small_cart_1_a", p, Vector3(2.4, 1.7, 3.0))

 for plot in plots:
  if plot.get("expansion", false): continue
  var p = plot.p + Vector2(plot.footprint.x * 0.5 + 3.5, -plot.footprint.y * 0.5 - 3)
  prop("qprop_barrel_apples" if plot.index % 2 == 0 else "qprop_farmcrate_carrot", p, Vector3(1.2, 1.0, 1.2))
 stock_existing_stalls(); spawn_walkers()
func laundry(p: Vector2, tangent: Vector2):
 var size = Vector2(1.1, 4.2) if absf(tangent.y) > 0.9 else Vector2(4.2, 1.1)
 if not clear_spot(p, size): return
 var node = Node3D.new(); node.position = ground(p); add_child(node)
 node.rotation.y = atan2(-tangent.y, tangent.x)
 var wood = B.world_surface("timber", "#776348")
 for side in [-1, 1]: B.box(node, Vector3(side * 1.9, 1, 0), Vector3(0.1, 2, 0.1), wood)
 B.box(node, Vector3(0, 1.9, 0), Vector3(3.8, 0.025, 0.025), B.mat("#c5b48e"))
 for i in range(3):
  var flag = Node3D.new(); flag.position = Vector3(-1.1 + i * 1.1, 1.85, 0); node.add_child(flag)
  if flutter.size() < 12: flag.add_to_group("batch_dynamic"); flutter.append(flag)
  B.box(flag, Vector3(0, -0.43, 0), Vector3(0.8, 0.85, 0.025), B.world_surface("cloth", ["#c6b88a", "#945f66", "#749889"][i]))
 placements.append({"p": p, "size": size, "asset": "laundry"})
func market(p: Vector2, index: int):
 if not clear_spot(p, Vector2(3.8, 3.2)): return
 var stall = Node3D.new(); stall.position = ground(p); add_child(stall)
 var wood = B.world_surface("timber", "#72573e")
 for x in [-1.5, 1.5]:
  for z in [-1.1, 1.1]: B.box(stall, Vector3(x, 1.25, z), Vector3(0.1, 2.5, 0.1), wood)
 for i in range(6): B.box(stall, Vector3(-1.25 + i * 0.5, 2.55, 0), Vector3(0.5, 0.09, 2.6), B.world_surface("cloth", "#d8c995" if i % 2 == 0 else ("#9b6264" if site.region == 9 else "#a77f97")))
 O.fit(stall, "qprop_table_large", Vector3(0, 0, 0), Vector3(2.8, 0.85, 1.25))
 for i in range(3): O.fit(stall, ["treat_bread", "qprop_farmcrate_apple", "qprop_farmcrate_carrot"][i], Vector3(-0.9 + i * 0.9, 0.86, 0), Vector3(0.65, 0.36, 0.65))
 placements.append({"p": p, "size": Vector2(3.8, 3.2), "asset": "stocked_market"})
func picnic(p: Vector2):
 if not clear_spot(p, Vector2(4.2, 3.2)): return
 var node = Node3D.new(); node.position = ground(p); add_child(node)
 O.fit(node, "qprop_table_large", Vector3.ZERO, Vector3(2.3, 0.8, 1.2))
 for z in [-1.15, 1.15]: O.fit(node, "qprop_bench", Vector3(0, 0, z), Vector3(2.2, 0.55, 0.45))
 O.fit(node, "treat_bread", Vector3(-0.4, 0.82, 0), Vector3(0.5, 0.18, 0.3))
 O.fit(node, "qprop_pot_1", Vector3(0.4, 0.82, 0), Vector3(0.3, 0.4, 0.3))
 placements.append({"p": p, "size": Vector2(4.2, 3.2), "asset": "outdoor_seating"})
func stock_existing_stalls():
 if site.id != "alderhaven": return
 for p in [Vector2(-8, -8), Vector2(8, -8), Vector2(-8, 8), Vector2(8, 8)]:
  if Occupancy.conflicts(world.state, Rect2(site.pos + p - Vector2.ONE * 2, Vector2.ONE * 4)): continue
  var shelf = Node3D.new(); shelf.position = ground(p); add_child(shelf)
  O.fit(shelf, "treat_bread", Vector3(0, 1.03, 0), Vector3(0.45, 0.18, 0.35))
func spawn_walkers():
 var choices = streets.filter(func (r): return r.get("kind", "ground") != "bridge" and r.width >= 2.8 and r.a.distance_to(r.b) > 12)
 if site.id == "alderhaven":
  choices.append({"a": Vector2(-12, -13), "b": Vector2(12, -13), "width": 4.0})
  choices.append({"a": Vector2(-12, 13), "b": Vector2(12, 13), "width": 4.0})
 choices.sort_custom(func (a, b): return ((a.a + a.b) * 0.5).length_squared() < ((b.a + b.b) * 0.5).length_squared())
 for i in range(mini(6, choices.size() * 2)):
  var r: Dictionary = choices[i / 2]; var dir: Vector2 = (r.b - r.a).normalized(); var mid: Vector2 = (r.a + r.b) * 0.5
  var extent = minf(11, r.a.distance_to(r.b) * 0.35)
  var offset = dir.orthogonal() * (0.7 if i % 2 == 0 else -0.7)
  var a = mid - dir * extent + offset; var b = mid + dir * extent + offset
  if i % 2 == 1: var swap = a; a = b; b = swap
  var travel = Rect2(site.pos + a, Vector2.ZERO).expand(site.pos + b).grow(1.0)
  if Occupancy.conflicts(world.state, travel): continue
  var actor = load("res://scripts/resident.gd").new(); add_child(actor)
  actor.configure({"id": "townlife_%s_%d" % [site.id, i], "name": ["Moss the courier", "Pella Crumb", "Dori Cartwright", "Ada Reed", "Galen Millward", "Cora Willow"][i], "race": ["human", "smallfolk", "dwarf", "elf", "human", "human"][i], "role": ["porter", "baker", "mason", "gardener", "forester", "neighbor"][i], "coat": ["#698975", "#ba826c", "#92805c", "#75989b", "#9d7265", "#ad9868"][i], "dialogue": ["A good morning for the market. There is always something to do around here."], "work_target": ground(b)}, PackedVector3Array([ground(a), ground(b)]))
  actor.set_meta("town_life_site", site.id); actor.wait_left = 0.2 + i * 0.12; people.append(actor); world.residents.append(actor)
func _process(dt: float):
 elapsed += dt
 for i in range(flutter.size()):
  if is_instance_valid(flutter[i]): flutter[i].rotation.x = sin(elapsed * 2.0 + i) * 0.09
func _exit_tree():
 if is_instance_valid(world):
  for actor in people: world.residents.erase(actor)
static func dress_house(house: Node3D, plot: Dictionary, region: int):
 var root = Node3D.new(); root.name = "LivedInFrontage"; house.add_child(root)
 var wood = B.world_surface("timber", "#785b43")
 for side in [-1, 1]:
  var at = Vector3(float(side) * plot.w * 0.31, 0.65, plot.d * 0.5 + 0.32)
  B.box(root, at, Vector3(1.35, 0.38, 0.55), wood)
  O.fit(root, "qnat_flower_3_group" if region == 9 else "qnat_flower_4_group", at + Vector3(0, 0.15, 0), Vector3(1.2, 0.5, 0.5))
 if plot.purpose != "home":
  for i in range(6): B.box(root, Vector3(-1.5 + i * 0.6, 2.65, plot.d * 0.5 + 0.65), Vector3(0.6, 0.09, 1.4), B.world_surface("cloth", "#ddcc9e" if i % 2 == 0 else ("#965e59" if region == 9 else "#a87991")))

func partition_batches():


 var cells = {}
 for child in get_children():
  if child is AnimatableBody3D: continue
  if not child is Node3D: continue
  var key = Vector2i(floori(child.position.x / 24), floori(child.position.z / 24))
  if not cells.has(key):
   var cell = Node3D.new(); cell.name = "Cell_%d_%d" % [key.x, key.y]; cell.position = Vector3(key.x * 24 + 12, 0, key.y * 24 + 12); add_child(cell); cells[key] = cell
  child.reparent(cells[key], true)
 for cell in cells.values(): B.batch_static(cell)
