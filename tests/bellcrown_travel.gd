extends SceneTree
class Surface:
 extends RefCounted
 var atlas = true
 func surface_height_at(_x: float, _z: float) -> float: return 44.4375
func _initialize():
 var world = Surface.new(); var site = {"id": "bellcrown", "pos": Vector2(918, -318)}
 var point = load("res://scripts/travel_entrances.gd").settlement_point(world, site)
 var local = Vector2(point.x, point.z) - site.pos
 if local.length() >= 18 or Rect2(-4.5, -8.5, 9, 11).grow(0.5).has_point(local) or local.distance_to(Vector2(0, 14)) < 3.5:
  print("FAIL: arrival blocks landmarks or immediate departure"); quit(1); return
 print("BELLCROWN_TRAVEL_PASS"); quit()
