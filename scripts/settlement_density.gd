extends RefCounted

const B = preload("res://scripts/build.gd")
const O = preload("res://scripts/world_overhaul.gd")
const Trees = preload("res://scripts/regional_trees.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
static func populate(life):
 if life.site.id == "prismarion":
  preload("res://scripts/prismarion_masterplan.gd").dress(life)
  return
 if life.site.id == "saffroncross":
  preload("res://scripts/saffroncross_masterplan.gd").dress(life)
  return
 if life.site.id == "oasisrest":
  preload("res://scripts/oasisrest_masterplan.gd").dress(life)
  return
 if life.site.id == "sunspire":
  preload("res://scripts/sunspire_courts.gd").dress(life)
  return
 if life.site.id == "millbrook":
  millbrook(life)
  return
 if life.site.id == "reedford":
  reedford(life)
  return
 if life.site.id == "ironbell":
  ironbell(life)
  return
 if life.site.id == "grahamglen":
  grahamglen(life)
  return
 if life.site.id == "fizzbridge":
  fizzbridge(life)
  return
 if life.site.id == "frostharbor":
  frostharbor(life)
  return
 if life.site.id == "bellcrown":
  bellcrown(life); return
 var data = {"canopies": 0, "gardens": 0, "market": 0, "area": 0.0, "placements": []}
 if life.site.id == "brindlewick":
  for p in [Vector2(-29, 11), Vector2(-18, 11), Vector2(-29, 23), Vector2(-18, 23)]:
   var before: int = life.placements.size(); life.market(p, data.market)
   if life.placements.size() > before:
    record(life, data, p, Vector2(3.8, 3.2), "market"); worker(life, p + Vector2(0, -1.5), data.market); data.market += 1
  var square = Rect2(-36, 6, 26, 22)
  if not Occupancy.conflicts(life.world.state, Rect2(life.site.pos + square.position, square.size)):
   life.public_spaces.append(square); life.public_spaces.append(Rect2(-12, 15, 12, 4))
   var court = Node3D.new(); court.name = "MarketCourt"; life.add_child(court)
   var paint = load("res://scripts/alderhaven_masterplan.gd")
   paint._paint_street(life.world, court, life.site.pos, Vector2(-34, 17), Vector2(-12, 17), 18)
   paint._paint_street(life.world, court, life.site.pos, Vector2(-12, 17), Vector2(0, 17), 3)
 else:
  for p in [Vector2(-3.5, -7.5), Vector2(3.5, -7.5), Vector2(-3.5, 7.5), Vector2(3.5, 7.5)]:
   if not clear(life, p, Vector2(2.4, 3.0)): continue
   var cart = Node3D.new(); cart.position = life.ground(p); life.add_child(cart)
   O.fit(cart, "qprop_stall_cart_empty", Vector3.ZERO, Vector3(2, 2.25, 1.3))
   for x in [-0.5, 0, 0.5]: O.fit(cart, "treat_bread" if data.market % 2 == 0 else "qprop_farmcrate_apple", Vector3(x, 1.04, 0), Vector3(0.4, 0.23, 0.35))
   life.placements.append({"p": p, "size": Vector2(2.4, 3.0), "asset": "market_cart"})
   record(life, data, p, Vector2(2.4, 3), "market"); worker(life, p + Vector2(0, -1.3), data.market); data.market += 1
  bunting(life)

 var gardens = 7 if life.site.id == "brindlewick" else 18
 var points = grid(life, 9)
 points.sort_custom(func (a, b): return a.length_squared() < b.length_squared())
 for p in points:
  if data.gardens >= gardens: break
  if not clear(life, p, Vector2(6, 5)): continue
  var patch = garden(life, p, data.gardens)
  if patch == null: continue
  life.placements.append({"p": p, "size": Vector2(6, 5), "asset": "garden_court"})
  record(life, data, p, Vector2(6, 5), "garden"); data.gardens += 1

 var goal = 26 if life.site.id == "brindlewick" else 64
 var sites = grid(life, 8)
 sites.sort_custom(func (a, b): return a.length_squared() < b.length_squared())
 for p in sites:
  if data.canopies >= goal: break
  if not clear(life, p, Vector2(6, 6)): continue
  var height = 8.0 + float(data.canopies % 3) * 0.6
  var art = B.mesh(life, Trees.mesh(int(life.site.region)), null, life.ground(p), Vector3.ONE * height)
  art.rotation.y = data.canopies * 2.39996; art.name = "TownCanopy"; art.visibility_range_end = 155
  art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var trunk = CylinderShape3D.new(); trunk.radius = 0.26; trunk.height = height * 0.34
  var body = B.solid(life, life.ground(p) + Vector3.UP * trunk.height * 0.5, trunk)
  body.name = "TownTreeTrunk"; body.set_meta("climbable", true)
  life.placements.append({"p": p, "size": Vector2(6, 6), "asset": "town_canopy"})
  record(life, data, p, Vector2(6, 6), "canopy"); data.canopies += 1
 planted_borders(life, data)
 life.set_meta("canopy_count", data.canopies); life.set_meta("garden_count", data.gardens); life.set_meta("new_market_count", data.market)
 life.set_meta("purposeful_area", data.area); life.set_meta("density_placements", data.placements)
static func record(_life, data: Dictionary, p: Vector2, size: Vector2, kind: String):
 data.area += size.x * size.y; data.placements.append({"p": p, "size": size, "kind": kind})
static func grid(life, step: int) -> Array:
 var result = []
 var extent = Vector2(86, 84) if life.site.id == "brindlewick" else Vector2(121, 116)
 for z in range(-int(extent.y), int(extent.y) + 1, step):
  for x in range(-int(extent.x), int(extent.x) + 1, step): result.append(Vector2(x + 1, z + 2))
 return result
static func clear(life, p: Vector2, size: Vector2) -> bool:
 if not life.clear_spot(p, size): return false
 var point: Vector2 = life.site.pos + p
 if not life.world.dry_surface_at(point, size.length() * 0.5): return false
 if load("res://scripts/region_sites.gd").reserved(life.world.atlas, point, size.length() * 0.5): return false
 var tower: Vector2 = load("res://scripts/fixed_world.gd").wizard_anchor()
 if point.distance_to(tower) < 10 + size.length() * 0.5: return false

 var fixed = [Vector2(-68, 64), Vector2(-61, 64), Vector2(-54, 64), Vector2(-47, 64)] if life.site.id == "brindlewick" else [Vector2(-99, -95), Vector2(-99, -72), Vector2(-47, -95), Vector2(-47, -72), Vector2(95, 47), Vector2(95, 71), Vector2(42, 94), Vector2(-13.5, -81), Vector2(-78, 24), Vector2(-72, 24), Vector2(-50, 65)]
 if life.site.id == "millbrook": fixed = [preload("res://scripts/millbrook_masterplan.gd").SIGN]
 if life.site.id == "reedford": fixed = [Vector2(-60, -13), Vector2(59, 33)]
 if life.site.id == "ironbell": fixed = [Vector2(6, -27), Vector2(-73, -60), Vector2(73, -5), Vector2(-9, 79)]
 if life.site.id == "grahamglen": fixed = [Vector2(-12, -22), Vector2(12, -22), Vector2(40, -51)]
 if life.site.id == "fizzbridge": fixed = [Vector2(-12, 7), Vector2(12, 7), Vector2(-59, 37), Vector2(62, 24)]
 if life.site.id == "frostharbor": fixed = [Vector2(-12, -22), Vector2(12, -2), Vector2(-12, 2), Vector2(12, 22), Vector2(5, 68)]
 for at in fixed:
  if Rect2(at - Vector2(2.2, 2.8), Vector2(4.4, 5.6)).intersects(Rect2(p - size * 0.5, size)): return false
 return true
static func garden(life, p: Vector2, index: int) -> Node3D:
 var root = Node3D.new(); root.name = "GardenCourt_%d" % index; root.position = life.ground(p); life.add_child(root)
 var wood = B.world_surface("timber", "#82644b")

 var bed = Rect2(life.site.pos + p - Vector2(2.2, 1.8), Vector2(4.4, 3.6))
 var mesh = soil_mesh(life.world, bed, root.global_transform.affine_inverse())
 B.mesh(root, mesh, B.world_surface("ground", "#665542")).name = "SoilPatch"
 for row in range(3):
  for col in range(3):
   var local = Vector2(-1.45 + col * 1.45, -1.4 + row * 1.4)
   var q = p + local; var at = life.ground(q) - root.position
   O.fit(root, "qnat_flower_4_group" if (row + index) % 2 == 0 else "qnat_flower_3_group", at, Vector3(1.1, 0.7, 0.9))

 for x in [-2.8, 2.8]:
  for z in [-2, 0, 2]:
   var at = life.ground(p + Vector2(x, z)) - root.position
   B.box(root, at + Vector3.UP * 0.5, Vector3(0.12, 1, 0.12), wood)
  for y in [0.4, 0.8]: B.branch(root, life.ground(p + Vector2(x, -2.1)) - root.position + Vector3.UP * y, life.ground(p + Vector2(x, 2.1)) - root.position + Vector3.UP * y, 0.05, wood, 1)
 for y in [0.4, 0.8]: B.branch(root, life.ground(p + Vector2(-2.8, -2.1)) - root.position + Vector3.UP * y, life.ground(p + Vector2(2.8, -2.1)) - root.position + Vector3.UP * y, 0.05, wood, 1)
 return root
static func worker(life, p: Vector2, index: int):

 var actor = load("res://scripts/resident.gd").new(); life.add_child(actor)
 var a: Vector3 = life.ground(p); var b = a + Vector3(0.25, 0, 0)
 actor.configure({"id": "market_worker_%s_%d" % [life.site.id, index], "name": "Market baker" if index % 2 == 0 else "Produce seller", "race": "human" if index % 2 == 0 else "smallfolk", "role": "merchant", "shop": "grocer" if index % 2 == 0 else "trader", "coat": "#b77d65" if index % 2 == 0 else "#789b7c", "dialogue": ["Fresh goods for the town. Take a look at today's stock."], "work_target": a + Vector3(0, 0, 3)}, PackedVector3Array([a, b]))
 actor.set_meta("density_market_worker", life.site.id); life.people.append(actor); life.world.residents.append(actor)
static func bunting(life):
 var corners = [Vector2(-11, -10), Vector2(11, -10), Vector2(11, 10), Vector2(-11, 10)]
 var wood = B.world_surface("timber", "#84634d")
 var flags = []
 for color in ["#be8b9c", "#e2c589", "#8cb1a0"]:
  var material = B.world_surface("cloth", color).duplicate(); material.cull_mode = BaseMaterial3D.CULL_DISABLED; flags.append(material)
 for p in corners:
  if Occupancy.conflicts(life.world.state, Rect2(life.site.pos + p - Vector2.ONE, Vector2.ONE * 2)): continue
  B.box(life, life.ground(p) + Vector3.UP * 2, Vector3(0.12, 4, 0.12), wood)
 for edge in range(4):
  var a: Vector2 = corners[edge]; var b: Vector2 = corners[(edge + 1) % 4]
  if Occupancy.conflicts(life.world.state, Rect2(life.site.pos + a, Vector2.ZERO).expand(life.site.pos + b).grow(0.5)): continue
  B.branch(life, life.ground(a) + Vector3.UP * 4, life.ground(b) + Vector3.UP * 4, 0.025, wood, 1)
  for i in range(1, 8):
   var p = a.lerp(b, float(i) / 8); var at = life.ground(p) + Vector3.UP * 3.95
   var face = PackedVector3Array([at + Vector3(-0.25, 0, 0), at + Vector3(0.25, 0, 0), at + Vector3(0, -0.6, 0)])
   if absf(a.x - b.x) < 1:
    face = PackedVector3Array([at + Vector3(0, 0, -0.25), at + Vector3(0, 0, 0.25), at + Vector3(0, -0.6, 0)])
   B.mesh(life, B._flat_geometry([face]), flags[i % 3])

static func soil_mesh(world, bounds: Rect2, inverse: Transform3D) -> ArrayMesh:


 var tool = SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rectangle = PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)])
 for z in range(floori(bounds.position.y / 3), floori(bounds.end.y / 3) + 1):
  for x in range(floori(bounds.position.x / 3), floori(bounds.end.x / 3) + 1):
   var a = Vector2(x * 3, z * 3); var b = a + Vector2(3, 0); var c = a + Vector2(0, 3); var d = a + Vector2(3, 3)
   for triangle in [PackedVector2Array([a, b, c]), PackedVector2Array([b, d, c])]:
    for polygon in Geometry2D.intersect_polygons(triangle, rectangle):
     for i in range(1, polygon.size() - 1):
      var points = []
      for q in [polygon[0], polygon[i], polygon[i + 1]]: points.append(Vector3(q.x, world.surface_height_at(q.x, q.y) + 0.03, q.y))
      var cross: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
      if cross.length_squared() < 1.0e-07: continue

      if cross.y > 0:
       var swap = points[1]; points[1] = points[2]; points[2] = swap; cross = -cross
      var normal: Vector3 = inverse.basis * (-cross.normalized())
      for point in points:
       tool.set_normal(normal); tool.set_uv(Vector2(point.x, point.z) * 0.25); tool.add_vertex(inverse * point)
 return tool.commit()

static var hedge_mesh: SphereMesh
static func planted_borders(life, data: Dictionary):
 if hedge_mesh == null:
  hedge_mesh = SphereMesh.new(); hedge_mesh.radius = 0.5; hedge_mesh.height = 1.0; hedge_mesh.radial_segments = 8; hedge_mesh.rings = 4
 var count = 0; var maximum = 72 if life.site.id in ["brindlewick", "frostharbor", "fizzbridge", "grahamglen", "reedford", "millbrook"] else 144
 var material = B.mat("#628751" if life.site.region in [9, 11] else "#b37ca1")
 for road in life.streets:
  if road.get("kind", "ground") == "bridge": continue
  var length: float = road.a.distance_to(road.b)
  var direction: Vector2 = (road.b - road.a).normalized()
  for step in range(2, ceili(length) - 2, 3):
   for side in [-1, 1]:
    if count >= maximum: break
    var p: Vector2 = road.a + direction * float(step) + direction.orthogonal() * float(side) * (road.width * 0.5 + 1.9)
    if not clear(life, p, Vector2(1.8, 1.8)): continue
    var art = B.mesh(life, hedge_mesh, material, life.ground(p) + Vector3.UP * 0.55, Vector3(1.8, 1.1, 1.8))
    art.name = "PlantedStreetBorder"; art.visibility_range_end = 110; art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    life.placements.append({"p": p, "size": Vector2(1.8, 1.8), "asset": "planted_border"})
    record(life, data, p, Vector2(1.8, 1.8), "planted_border"); count += 1
 life.set_meta("border_count", count)

static func bellcrown(life):
 var master = load("res://scripts/bellcrown_masterplan.gd"); master._load()
 var data = {"canopies": 0, "gardens": 0, "market": 0, "area": 0.0, "placements": []}
 for p in [Vector2(-10, -10), Vector2(10, -10), Vector2(-10, 10), Vector2(10, 10)]:
  if not master.free_site(life.world, p, Vector2(4, 4)): continue
  kiosk(life, p, data.market); worker(life, p + Vector2(0, -1.7), data.market); data.market += 1
  life.placements.append({"p": p, "size": Vector2(3.8, 3.2), "asset": "stocked_market"})
  record(life, data, p, Vector2(3.8, 3.2), "market")
 for court in master._data.garden_courts:
  var center: Vector2 = master.v(court.position)
  var patches = [Vector2(-4, -3), Vector2(4, 3)] if court.title != "Watchcourt" else [Vector2(5, -4), Vector2(6, 4)]
  for delta in patches:
   var p: Vector2 = center + delta
   if not clear(life, p, Vector2(6, 5)): continue
   garden(life, p, data.gardens)
   life.placements.append({"p": p, "size": Vector2(6, 5), "asset": "garden_court"})
   record(life, data, p, Vector2(6, 5), "garden"); data.gardens += 1
  for delta in [Vector2(-6, 6), Vector2(6, -6)]: canopy(life, center + delta, data)
 for z in range(-97, 98, 16):
  for x in [-98, 98]: canopy(life, Vector2(x, z), data)
 for x in range(-81, 82, 16):
  for z in [-98, 98]: canopy(life, Vector2(x, z), data)
 planted_borders(life, data)
 life.set_meta("canopy_count", data.canopies); life.set_meta("garden_count", data.gardens); life.set_meta("new_market_count", data.market)
 life.set_meta("purposeful_area", data.area); life.set_meta("density_placements", data.placements)
static func canopy(life, p: Vector2, data: Dictionary):
 if not clear(life, p, Vector2(6, 6)): return
 var height = 8.5 + float(data.canopies % 3) * 0.7
 var tree = B.mesh(life, Trees.mesh(int(life.site.region)), null, life.ground(p), Vector3.ONE * height)
 tree.name = "TownCanopy"; tree.rotation.y = data.canopies * 2.39996; tree.visibility_range_end = 220
 tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var shape = CylinderShape3D.new(); shape.radius = 0.26; shape.height = height * 0.34
 var body = B.solid(life, life.ground(p) + Vector3.UP * shape.height * 0.5, shape); body.set_meta("climbable", true)
 life.placements.append({"p": p, "size": Vector2(6, 6), "asset": "town_canopy"})
 record(life, data, p, Vector2(6, 6), "canopy"); data.canopies += 1
static func kiosk(life, p: Vector2, index: int, goods: Array = ["treat_bread", "qprop_farmcrate_apple", "qprop_farmcrate_carrot"]):
 var root = Node3D.new(); root.name = "MarketKiosk_%d" % index; root.position = life.ground(p); life.add_child(root)
 var wood = B.world_surface("timber", "#72573e")
 for x in [-1.5, 1.5]:
  for z in [-1.1, 1.1]: B.box(root, Vector3(x, 1.25, z), Vector3(0.1, 2.5, 0.1), wood)
 for i in range(6): B.box(root, Vector3(-1.25 + i * 0.5, 2.55, 0), Vector3(0.5, 0.09, 2.6), B.world_surface("cloth", "#d8c995" if i % 2 == 0 else ["#9b6264", "#6d927e", "#728b9e", "#ac8a57"][index]))
 O.fit(root, "qprop_table_large", Vector3.ZERO, Vector3(2.8, 0.85, 1.25))
 for i in range(3): O.fit(root, goods[i], Vector3(-0.9 + i * 0.9, 0.86, 0), Vector3(0.65, 0.36, 0.65))

static func frostharbor(life) -> void:
 var data = {"canopies": 0, "gardens": 0, "market": 0, "area": 0.0, "placements": []}
 for x in [-5, 5]:
  for z in [-16, -8]:
   var point = Vector2(x, z)
   if not life.clear_spot(point, Vector2(3.8, 3.2)): continue
   kiosk(life, point, data.market)
   worker(life, point + Vector2(0, -1.7), data.market)
   life.placements.append({"p": point, "size": Vector2(3.8, 3.2), "asset": "stocked_market"})
   data.market += 1
 for x in [-6.5, 6.5]:
  for z in [8, 16]:
   var point = Vector2(x, z)
   if not life.clear_spot(point, Vector2(6, 5)): continue
   garden(life, point, data.gardens)
   life.placements.append({"p": point, "size": Vector2(6, 5), "asset": "garden_court"})
   data.gardens += 1
 canopy(life, Vector2(0, 11), data)
 for z in [-52, -37, -25, -11, 2, 13, 25, 38, 51]:
  for x in [-44, 44]: canopy(life, Vector2(x, z), data)
 for x in [-29, -17, 17, 29]:
  for z in [-68, 68]: canopy(life, Vector2(x, z), data)
 planted_borders(life, data)
 life.set_meta("canopy_count", data.canopies)
 life.set_meta("garden_count", data.gardens)
 life.set_meta("new_market_count", data.market)


static func fizzbridge(life) -> void:
 var master = load("res://scripts/fizzbridge_masterplan.gd")
 var courts = master.courts()
 var data = {"canopies": 0, "gardens": 0, "market": 0, "area": 0.0, "placements": []}
 for pair in courts[0].kiosks:
  var point = master.vector(pair)
  var footprint = Vector2(3.8, 3.2)
  if not clear(life, point, footprint): continue
  kiosk(life, point, data.market)
  worker(life, point + Vector2(0, -1.7), data.market)
  life.placements.append({"p": point, "size": footprint, "asset": "stocked_market"})
  data.market += 1
 for pair in courts[1].beds:
  var point = master.vector(pair)
  var footprint = Vector2(6, 5)
  if not clear(life, point, footprint): continue
  garden(life, point, data.gardens)
  life.placements.append({"p": point, "size": footprint, "asset": "garden_court"})
  data.gardens += 1
 canopy(life, master.vector(courts[1].tree), data)
 for x in [-48, 47]:
  for z in [-43, -30, -10, 6, 34, 51]: canopy(life, Vector2(x, z), data)
 for x in [-24, 24]:
  for z in [-51, 61]: canopy(life, Vector2(x, z), data)
 for x in [-5, 5]: life.picnic(Vector2(x, 4))
 life.prop("small_cart_1_a", Vector2(-45, 46), Vector3(2.4, 1.7, 3.0))
 life.prop("qprop_crate_wooden", Vector2(-46, 49), Vector3(1.1, 0.85, 1.1))
 planted_borders(life, data)
 life.set_meta("canopy_count", data.canopies)
 life.set_meta("garden_count", data.gardens)
 life.set_meta("new_market_count", data.market)


static func grahamglen(life) -> void:
 var master = load("res://scripts/grahamglen_masterplan.gd")
 var courts = master.courts()
 var data = {"canopies": 0, "gardens": 0, "market": 0, "area": 0.0, "placements": []}
 var goods = [
  ["treat_bread", "treat_baguette", "treat_bread_roll"],
  ["treat_cookie", "treat_muffin", "treat_croissant"],
  ["treat_cake_chocolate", "treat_donut", "treat_cake_chocolate_slice"],
  ["treat_bread_roll", "qprop_farmcrate_apple", "qprop_smallbottles_1"]
 ]
 for index in range(courts[0].kiosks.size()):
  var point = master.vector(courts[0].kiosks[index])
  var footprint = Vector2(3.8, 3.2)
  if not clear(life, point, footprint): continue
  kiosk(life, point, index, goods[index])
  worker(life, point + Vector2(0, -1.7), index)
  life.placements.append({"p": point, "size": footprint, "asset": "stocked_market"})
  data.market += 1
 for pair in courts[0].seating: life.picnic(master.vector(pair))
 for pair in courts[1].beds:
  var point = master.vector(pair)
  var footprint = Vector2(6, 5)
  if not clear(life, point, footprint): continue
  garden(life, point, data.gardens)
  life.placements.append({"p": point, "size": footprint, "asset": "garden_court"})
  data.gardens += 1
 for pair in courts[1].trees: canopy(life, master.vector(pair), data)
 for x in [-47, 47]:
  for z in [-40, -23, 0, 20, 43]: canopy(life, Vector2(x, z), data)
 for x in [-31, -11, 11, 32]: canopy(life, Vector2(x, 59), data)
 life.prop("small_cart_1_a", Vector2(-43, 48), Vector3(2.4, 1.7, 3.0))
 life.prop("modular_prop_hay_1", Vector2(-31, 56), Vector3(2, 1.2, 1.1))
 life.prop("qprop_crate_wooden", Vector2(44, -11), Vector3(1.2, 0.9, 1.1))
 planted_borders(life, data)
 life.set_meta("canopy_count", data.canopies)
 life.set_meta("garden_count", data.gardens)
 life.set_meta("new_market_count", data.market)

static func ironbell(life) -> void:
 var master = load("res://scripts/ironbell_masterplan.gd")
 var courts = master.courts()
 var data = {"canopies": 0, "gardens": 0, "market": 0, "area": 0.0, "placements": []}
 var market = Node3D.new()
 market.name = "MarketCrescent"
 life.add_child(market)
 var shared = load("res://scripts/alderhaven_masterplan.gd")
 shared._paint_street(life.world, market, life.site.pos, Vector2(-6, 17), Vector2(6, 17), 13.0)
 life.placements.append({"p": Vector2(6, -27), "size": Vector2(4, 3), "asset": "civic_bell"})
 for pair in courts[0].kiosks:
  var point = master.vector(pair)
  var footprint = Vector2(3.8, 3.2)
  if not clear(life, point, footprint): continue
  kiosk(life, point, data.market)
  worker(life, point + Vector2(0, -1.7), data.market)
  life.placements.append({"p": point, "size": footprint, "asset": "stocked_market"})
  data.market += 1
 for pair in courts[2].trees: canopy(life, master.vector(pair), data)
 for point in [Vector2(-31, 24), Vector2(5, 29), Vector2(11, -24)]:
  life.picnic(point)
 var shelter_point = Vector2(58.5, 25)
 var shelter_size = Vector2(3.4, 3.2)
 if clear(life, shelter_point, shelter_size):
  var shelter = Node3D.new()
  shelter.name = "ForgeYardAnvilShelter"
  shelter.position = life.ground(shelter_point)
  life.add_child(shelter)
  var timber = B.world_surface("timber", "#65534a")
  for x in [-1.35, 1.35]:
   for z in [-1.15, 1.15]:
    B.box(shelter, Vector3(x, 1.25, z), Vector3(0.15, 2.5, 0.15), timber)
  B.box(shelter, Vector3(0, 2.55, 0), Vector3(3.35, 0.18, 3.0), timber)
  O.fit(shelter, "kaykit_anvil", Vector3(0, 0, 0), Vector3(1.1, 0.85, 0.7))
  life.placements.append({"p": shelter_point, "size": shelter_size, "asset": "anvil_shelter"})
 life.prop("small_cart_1_a", Vector2(62, 28), Vector3(2.6, 1.7, 3.2))
 life.prop("qprop_crate_wooden", Vector2(64, 31), Vector3(1.2, 0.9, 1.1))
 life.prop("qprop_barrel", Vector2(58, 31), Vector3(0.9, 1.15, 0.9))
 for point in [Vector2(-73, -23), Vector2(-57, 26), Vector2(18, -70), Vector2(40, -33),
  Vector2(68, -19), Vector2(69, 62), Vector2(28, 56), Vector2(-31, 54),
  Vector2(-57, 1), Vector2(-20, 20), Vector2(15, 16), Vector2(-16, -54)]:
  canopy(life, point, data)
 planted_borders(life, data)
 life.set_meta("canopy_count", data.canopies)
 life.set_meta("garden_count", data.gardens)
 life.set_meta("new_market_count", data.market)

static func reedford(life) -> void:
 var master = load("res://scripts/reedford_masterplan.gd")
 var courts = master.courts()
 var data = {"canopies": 0, "gardens": 0, "market": 0, "area": 0.0, "placements": []}
 for pair in courts[0].beds:
  var point = master.vector(pair)
  var footprint = Vector2(6, 5)
  if not clear(life, point, footprint): continue
  garden(life, point, data.gardens)
  life.placements.append({"p": point, "size": footprint, "asset": "garden_court"})
  data.gardens += 1
 for pair in courts[0].trees: canopy(life, master.vector(pair), data)
 life.picnic(Vector2(-5, 25))
 life.picnic(Vector2(-18, 11))
 var yard = Node3D.new()
 yard.name = "WagonYard"
 life.add_child(yard)
 var shared = load("res://scripts/alderhaven_masterplan.gd")
 shared._paint_street(life.world, yard, life.site.pos, Vector2(25, -9), Vector2(37, -9), 10)
 life.prop("small_cart_1_a", Vector2(33, -9), Vector3(2.6, 1.7, 3.2), -0.28)
 life.prop("modular_prop_hay_1", Vector2(28, -13), Vector3(2.0, 1.1, 1.5))
 life.prop("qprop_crate_wooden", Vector2(36, -5), Vector3(1.3, 0.9, 1.1))
 var hitch = Vector2(35, -14)
 var hitch_size = Vector2(4.4, 1.4)
 if clear(life, hitch, hitch_size):
  var rail = Node3D.new()
  rail.name = "WagonHitchingRail"
  rail.position = life.ground(hitch)
  life.add_child(rail)
  var timber = B.world_surface("timber", "#65534a")
  for x in [-1.8, 1.8]: B.box(rail, Vector3(x, 0.58, 0), Vector3(0.2, 1.16, 0.22), timber, true)
  B.box(rail, Vector3(0, 0.95, 0), Vector3(4.2, 0.17, 0.2), timber, true)
  life.placements.append({"p": hitch, "size": hitch_size, "asset": "wagon_hitch"})
 for point in [Vector2(-57, -29), Vector2(-33, -34), Vector2(-50, 26), Vector2(-45, 40),
  Vector2(-22, 51), Vector2(9, 48), Vector2(27, 34), Vector2(45, 35),
  Vector2(50, -10), Vector2(35, -30), Vector2(18, -52), Vector2(3, -56), Vector2(-57, 17)]:
  canopy(life, point, data)
 planted_borders(life, data)
 life.set_meta("canopy_count", data.canopies)
 life.set_meta("garden_count", data.gardens)

static func millbrook(life) -> void:
 var data = {"canopies": 0, "gardens": 0, "market": 0, "area": 0.0, "placements": []}
 var paint = preload("res://scripts/alderhaven_masterplan.gd")
 paint._paint_street(life.world, life, life.site.pos, Vector2(7, 16), Vector2(15, 16), 10)
 paint._paint_street(life.world, life, life.site.pos, Vector2(21, -18), Vector2(27, -18), 9)
 for point in [Vector2(6, 15), Vector2(15, 15), Vector2(13, 21)]:
  var cart = life.prop("qprop_stall_cart_empty", point, Vector3(2.5, 2.2, 1.5))
  if cart == null: continue
  cart.name = "FlourMarketCart_%d" % data.market
  var display = Node3D.new()
  display.name = "StockTray"
  display.position = cart.position
  life.add_child(display)
  B.box(display, Vector3(0, 0.82, 0), Vector3(1.92, 0.16, 0.86), B.world_surface("timber", "#826246"))
  for x in [-0.61, 0, 0.61]:
   O.fit(display, "treat_bread" if data.market != 1 else "qprop_bag", Vector3(x, 0.9, 0), Vector3(0.42, 0.32, 0.37))
  worker(life, point + Vector2(0, -1.7), data.market)
  data.market += 1
 var load_cart = life.prop("small_cart_1_a", Vector2(22, -18), Vector3(2.6, 1.6, 3.1), -0.25)
 if load_cart != null: load_cart.name = "GrainLoadingCart"
 for point in [Vector2(26, -20), Vector2(27, -16), Vector2(23, -15)]:
  life.prop("qprop_bag", point, Vector3(0.69, 0.92, 0.67))
 for point in [Vector2(-13, 19), Vector2(-5, 25), Vector2(-9, 29), Vector2(43, 39),
   Vector2(-33, 33), Vector2(-41, 10), Vector2(46, -38), Vector2(16, -50), Vector2(-16, -46),
   Vector2(51, 31), Vector2(-1, 54), Vector2(22, 48), Vector2(-46, -12)]:
  canopy(life, point, data)
 life.picnic(Vector2(-5, 19))
 life.prop("qprop_bench", Vector2(-17, 24), Vector3(2.15, 0.85, 0.55), PI / 2.0)
 if clear(life, Vector2(-12, 12), Vector2(6, 5)):
  garden(life, Vector2(-12, 12), 0)
  life.placements.append({"p": Vector2(-12, 12), "size": Vector2(6, 5), "asset": "garden_court"})
  data.gardens += 1
 planted_borders(life, data)
 life.set_meta("canopy_count", data.canopies)
 life.set_meta("garden_count", data.gardens)
 life.set_meta("new_market_count", data.market)
