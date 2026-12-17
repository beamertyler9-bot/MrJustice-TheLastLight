extends SceneTree
var failures: Array[String] = []
func expect(ok: bool, label: String):
 if not ok: failures.append(label); print("FAIL: ", label)
func _initialize():
 var atlas = load("res://scripts/world_atlas.gd").new()
 var site: Dictionary = atlas.sites().filter(func (s): return s.id == "bellcrown")[0]
 var plots = load("res://scripts/locations.gd").city_plots(site, 64127)
 var approved = JSON.parse_string(FileAccess.get_file_as_string("res://docs/settlement-revamps/bellcrown-proposal-v1.json"))
 expect(plots.size() == 36, "36 approved buildings")
 if plots.size() != 36: quit(1); return
 for row in approved.plots:
  var plot: Dictionary = plots[int(row.number) - 1]
  expect(plot.p.distance_to(Vector2(row.position[0], row.position[1])) < 0.01, "approved position %d" % row.number)
  expect(plot.get("title", "") == row.title, "approved title %d" % row.number)
 var master = load("res://scripts/bellcrown_masterplan.gd")
 var fixed = load("res://scripts/fixed_world.gd")
 for plot in plots:
  var direction = Vector2(sin(plot.heading), cos(plot.heading))
  var front = plot.p + direction * (plot.d * 0.5 + 1.5)
  var near = INF
  for road in master.streets(): near = minf(near, plot.approach.distance_to(Geometry2D.get_closest_point_to_segment(plot.approach, road.a, road.b)))
  expect(near < 0.01, "approach connected %d" % plot.index)
  for other in plots:

   var rect = Rect2(other.p - other.footprint * 0.5, other.footprint).grow(0.4)
   for i in range(21): expect(not rect.has_point(front.lerp(plot.approach, float(i) / 20)), "clear approach %d" % plot.index)
  var center_height: float = fixed.height_at(site.pos + plot.p)
  for dx in [-0.5, 0.5]:
   for dz in [-0.5, 0.5]: expect(absf(fixed.height_at(site.pos + plot.p + Vector2(dx * plot.footprint.x, dz * plot.footprint.y)) - center_height) < 0.025, "level full pad %d" % plot.index)
 for road in master.streets():
  var side: Vector2 = (road.b - road.a).normalized().orthogonal() * road.width * 0.5
  var steps = maxi(1, ceili(road.a.distance_to(road.b)) * 2)
  for step in range(steps + 1):
   var p: Vector2 = road.a.lerp(road.b, float(step) / steps)
   for q in [p - side, p, p + side]:
    for plot in plots: expect(not Rect2(plot.p - plot.footprint * 0.5, plot.footprint).has_point(q), "street avoids plot %d" % plot.index)
 for gate in [Vector2(748, -272), Vector2(954, -360)]: expect(absf(fixed.height_at(gate) - fixed._original_height(gate)) < 0.001, "protected original gate grade")
 expect(site.pos.distance_to(Vector2(918, -318)) < 0.01, "approved origin")
 if not failures.is_empty(): quit(1); return
 print("BELLCROWN_PLAN_PASS"); quit()
