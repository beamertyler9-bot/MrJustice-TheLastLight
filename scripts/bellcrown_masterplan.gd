extends RefCounted

const Expansion = preload("res://scripts/settlement_expansion.gd")
const B = preload("res://scripts/build.gd")
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
const ORIGIN_OFFSET = Vector2(30, 0)
const DISTRICTS = [{"name": "Westgate", "p": Vector2(-63, -30)}, {"name": "Bellward", "p": Vector2(0, -78)}, {"name": "Timbermarket", "p": Vector2.ZERO}, {"name": "Old Stone", "p": Vector2(63, -24)}, {"name": "Cedarhomes", "p": Vector2(-35, 64)}, {"name": "Fern Gardens", "p": Vector2(60, 60)}]
static var _data: Dictionary = {}
static var _plots: Array = []
static var _streets: Array = []
static var _center = Vector2.INF
static var _floor = 44.4
static var _cliffs: Array = []
static func v(a) -> Vector2: return Vector2(a[0], a[1])
static func _load():
 if not _data.is_empty(): return
 _data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/bellcrown_plan.json"))
 for row in _data.plots:
  var rotated: bool = row.door in ["E", "W"]
  var purpose: String = {"home": "home", "craft": "workshop", "civic": "library", "shop": "stores"}[row.type]
  var shop: String = str(row.get("shop", {"home": "", "craft": "blacksmith", "civic": "", "shop": "general"}[row.type]))
  if row.number == 12: shop = "grocer"; purpose = "inn"
  _plots.append({"p": v(row.position), "w": float(row.footprint[1] if rotated else row.footprint[0]), "d": float(row.footprint[0] if rotated else row.footprint[1]), "heading": {"N": PI, "S": 0.0, "E": PI / 2, "W": -PI / 2}[row.door], "district": int(row.district), "index": int(row.number) - 1, "purpose": purpose, "shop": shop, "title": str(row.title), "approach": v(row.approach), "footprint": v(row.footprint)})
 for route in _data.roads:
  for i in range(route.points.size() - 1): _streets.append({"a": v(route.points[i]), "b": v(route.points[i + 1]), "width": float(route.width)})
 for x in [-15, 15]: _streets.append({"a": Vector2(x, -17), "b": Vector2(x, 17), "width": 2.8})
 for z in [-17, 17]: _streets.append({"a": Vector2(-15, z), "b": Vector2(15, z), "width": 2.8})
 Expansion.append_to("bellcrown", _plots, _streets)

static func plots() -> Array:
 _load(); return _plots.duplicate(true)
static func streets() -> Array:
 _load(); return _streets
static func configure(center: Vector2, floor_height: float, cliffs: Array):
 _load(); _center = center; _floor = floor_height; _cliffs = cliffs.filter(func (c): return c.pos.distance_to(center) < 300)
 var rootway = [Vector2(-105, 31), Vector2(-110, 63), Vector2(-170, 63), Vector2(-170, 50)]
 for i in range(rootway.size() - 1): _streets.append({"a": rootway[i], "b": rootway[i + 1], "width": 3.0})
 var raw = FileAccess.open("res://assets/world/fixed/water.bin", FileAccess.READ).get_var()
 var start = center + Vector2(-105, -75); var nearest = Vector2.INF; var distance = INF
 for lake in raw.lakes:
  var outline: PackedVector2Array = lake.outline
  for i in range(outline.size()):
   var q = Geometry2D.get_closest_point_to_segment(start, outline[i], outline[(i + 1) % outline.size()])
   if q.distance_squared_to(start) < distance: distance = q.distance_squared_to(start); nearest = q
 if nearest != Vector2.INF and distance < 90000: _streets.append({"a": Vector2(-105, -75), "b": nearest + (start - nearest).normalized() * 9 - center, "width": 3.0})
static func grade(p: Vector2) -> float: return _floor - 0.8 * smoothstep(20, 95, p.y)
static func affects(point: Vector2) -> bool:
 var p = point - _center; return absf(p.x) < 150 and absf(p.y) < 150
static func terrain_height(point: Vector2, original: float) -> float:
 if not affects(point): return original
 var p = point - _center; var protected_blend = 1.0
 for c in _cliffs:
  var q = (point - c.pos).rotated(c.yaw)
  var distance = maxf(absf(q.x) - float(c.width), maxf(-float(c.depth) - q.y, q.y - 12))
  protected_blend = minf(protected_blend, smoothstep(0, 8, distance))
 var watch = (p - Vector2(36, -42)).abs() - Vector2(6, 7)
 protected_blend = minf(protected_blend, smoothstep(0, 6, maxf(watch.x, watch.y)))
 if protected_blend <= 0: return original
 var outside = maxf(absf(p.x) - 105, absf(p.y) - 105)
 var result = lerpf(original, grade(p), 1 - smoothstep(0, 40, outside))
 var strongest = 0.0; var target = result
 for plot in _plots:
  if plot.get("expansion", false): continue
  var q = (p - plot.p).abs() - plot.footprint * 0.5 - Vector2.ONE * 0.4
  var weight = 1 - smoothstep(0, 3.5, maxf(q.x, q.y))
  if weight > strongest: strongest = weight; target = grade(plot.p)
 return lerpf(original, lerpf(result, target, strongest), protected_blend)
static func reroute(roads: Array) -> Array:
 var kept = []; var arrivals = []
 var bounds = Rect2(_center - Vector2(108, 108), Vector2(216, 216))
 var corners = [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)]
 for road in roads:
  var cuts = [0.0, 1.0]; var delta: Vector2 = road.b - road.a
  for i in range(4):
   var hit = Geometry2D.segment_intersects_segment(road.a, road.b, corners[i], corners[(i + 1) % 4])
   if hit != null:
    var t: float = (hit - road.a).dot(delta) / maxf(delta.length_squared(), 0.001)
    if t > 0.0001 and t < 0.9999: cuts.append(t); arrivals.append(hit - _center)
  cuts.sort()
  for i in range(cuts.size() - 1):
   var a: Vector2 = road.a.lerp(road.b, cuts[i]); var b: Vector2 = road.a.lerp(road.b, cuts[i + 1])
   if bounds.has_point((a + b) * 0.5) or a.distance_to(b) < 0.01: continue
   var record: Dictionary = road.duplicate(); record.a = a; record.b = b; record.bounds = Rect2(a, Vector2.ZERO).expand(b).grow(12); kept.append(record)
 for arrival in arrivals:
  var entry = Vector2.ZERO; var corner = arrival
  if absf(arrival.x) > 107: entry = Vector2(signf(arrival.x) * 105, 63 if arrival.x < 0 else 0); corner = Vector2(arrival.x, entry.y)
  else: entry = Vector2(0, signf(arrival.y) * 105); corner = Vector2(0, arrival.y)
  for pair in [[arrival, corner], [corner, entry]]:
   if pair[0].distance_to(pair[1]) < 0.01: continue
   _streets.append({"a": pair[0], "b": pair[1], "width": 5.0})
   var a: Vector2 = _center + pair[0]; var b: Vector2 = _center + pair[1]
   kept.append({"a": a, "b": b, "ah": _floor, "bh": _floor, "bounds": Rect2(a, Vector2.ZERO).expand(b).grow(12), "name": "Bellcrown approach", "kind": "road"})
 return kept
static func reserved(p: Vector2, padding: float = 0) -> bool:
 if Expansion.reserved("bellcrown", p, padding): return true
 _load()
 if Rect2(-30, -30, 60, 60).grow(padding).has_point(p): return true
 for court in _data.garden_courts:
  var size = v(court.footprint)
  if Rect2(v(court.position) - size * 0.5, size).grow(padding).has_point(p): return true
 for gate in _data.preserved_gates:
  if p.distance_to(v(gate.position)) < padding + 9: return true
 for plot in _plots:
  if plot.get("expansion", false): continue
  if Rect2(plot.p - plot.footprint * 0.5, plot.footprint).grow(padding + 2).has_point(p): return true
 for road in _streets:
  if road.get("expansion", false): continue
  if p.distance_to(Geometry2D.get_closest_point_to_segment(p, road.a, road.b)) < road.width * 0.5 + padding + 1: return true
 return false
static func path_distance(point: Vector2) -> float:
 if not affects(point): return INF
 var p = point - _center; var best = INF
 for r in _streets: best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, r.a, r.b)))
 return best
static func seat(world, p: Vector2) -> Vector3: return Vector3(p.x, world.surface_height_at(_center.x + p.x, _center.y + p.y), p.y)
static func free_site(world, p: Vector2, size: Vector2) -> bool: return not load("res://scripts/world_occupancy.gd").conflicts(world.state, Rect2(_center + p - size * 0.5, size))
static func infrastructure(world, parent: Node3D, site: Dictionary):
 _load(); var P = load("res://scripts/locations.gd")
 var tower = Node3D.new(); tower.name = "BellcourtTower"; tower.position = seat(world, Vector2(0, -3)); parent.add_child(tower)
 if free_site(world, Vector2(0, -3), Vector2(9, 11)):
  var stone = B.world_surface("stone", "#ada38c"); var wood = B.world_surface("timber", "#654a37")
  B.box(tower, Vector3(0, 0.3, 0), Vector3(9, 0.6, 11), stone, true)
  B.box(tower, Vector3(0, 5, 0), Vector3(5, 10, 6), stone, true)
  for x in [-2.5, 2.5]:
   for z in [-3, 3]: B.box(tower, Vector3(x, 12, z), Vector3(0.5, 5, 0.5), wood, true)
  B.box(tower, Vector3(0, 14.8, 0), Vector3(7, 0.6, 8), B.world_surface("stone", "#354f72"))
  B.cyl(tower, Vector3(0, 15.7, 0), 5.2, 1.7, B.world_surface("stone", "#354f72"), false, 0.0)
  for y in [1.0, 5.2, 9.6]: B.box(tower, Vector3(0, y, 0), Vector3(5.35, 0.24, 6.35), B.world_surface("stone", "#c2b9a1"))
  for x in [-2.35, 2.35]:
   for z in [-2.85, 2.85]: B.box(tower, Vector3(x, 4.8, z), Vector3(0.5, 9, 0.5), B.world_surface("stone", "#978e78"))
  B.box(tower, Vector3(0, 1.8, 3.05), Vector3(1.9, 3, 0.13), wood)
  for x in [-1.1, 1.1]: B.box(tower, Vector3(x, 1.9, 3.15), Vector3(0.24, 3.3, 0.3), stone)
  B.box(tower, Vector3(0, 3.5, 3.15), Vector3(2.5, 0.28, 0.3), stone)
  for side in [-1, 1]:
   B.box(tower, Vector3(0, 7.5, side * 3.06), Vector3(1.4, 2, 0.08), B.mat("#263d3b"))
   B.box(tower, Vector3(side * 2.56, 7.5, 0), Vector3(0.08, 2, 1.4), B.mat("#263d3b"))
  B.cyl(tower, Vector3(0, 12, 0), 1.1, 1.7, B.mat("#b49b59", 0.65))
 var fountain = Node3D.new(); fountain.name = "BellcourtFountain"; fountain.position = seat(world, Vector2(0, 14)); parent.add_child(fountain)
 if free_site(world, Vector2(0, 14), Vector2(6, 6)):
  var stone = B.world_surface("stone", "#a7aa94")
  B.cyl(fountain, Vector3(0, 0.25, 0), 3, 0.5, stone, true)
  B.cyl(fountain, Vector3(0, 0.55, 0), 2.6, 0.15, B.mat("#77afb0", 0.2, 0.25))
  B.cyl(fountain, Vector3(0, 1, 0), 0.5, 2, stone, true)
  B.cyl(fountain, Vector3(0, 2, 0), 1.4, 0.22, stone)
 for p in [Vector2(-7, 21), Vector2(7, 21), Vector2(-7, -20), Vector2(7, -20)]:
  if free_site(world, p, Vector2(3, 1)): P.bench(parent, seat(world, p), 0)
 for p in [Vector2(-28, -28), Vector2(28, -28), Vector2(-28, 28), Vector2(28, 28), Vector2(-62, -62), Vector2(62, 62), Vector2(-62, 62), Vector2(62, -62)]:
  if free_site(world, p, Vector2.ONE): P.lantern(parent, seat(world, p))
 var approaches = Node3D.new(); approaches.name = "OriginalCaveApproaches"; approaches.position = Vector3(-30, 0, 0); parent.add_child(approaches)
 load("res://scripts/mosswake_district.gd").build_approaches(world, approaches)
 B.batch_static(parent)
static func residents() -> Array:
 var people = load("res://scripts/mosswake_district.gd").people(); var homes = [28, 29, 30, 31, 11, 25, 26, 1]
 for i in range(people.size()): people[i].append(homes[i])
 return people
static func resident_fallback(world, plot: Dictionary) -> Vector2:
 for p in [plot.approach, Vector2(-15, -17), Vector2(15, -17), Vector2(-15, 17), Vector2(15, 17), Vector2(-31, 31), Vector2(31, 31)]:
  if free_site(world, p + Vector2(0.4, 0), Vector2(3, 2)): return p
 for road in _streets:
  for t in [0.25, 0.5, 0.75]:
   var p: Vector2 = road.a.lerp(road.b, t)
   if free_site(world, p + Vector2(0.4, 0), Vector2(3, 2)): return p
 return Vector2(0, 105)
