extends RefCounted
const B = preload("res://scripts/build.gd")
const Shared = preload("res://scripts/alderhaven_masterplan.gd")
static func attach(world, house: Node3D, civic: Node3D):
 if civic == null or not civic.has_node("BlacksmithYard"): return
 var yard = civic.get_node("BlacksmithYard")
 var p: Vector3 = house.global_position
 var a = p.x + house.get_meta("building_depth") * 0.5 - 0.2
 var b = yard.global_position.x - 6 + 0.2
 var rect = Rect2(a, p.z - 6, b - a, 12)
 if load("res://scripts/world_occupancy.gd").conflicts(world.state, rect): return
 var span = b - a
 var stone = B.world_surface("stone", "#a09a87"); var wood = B.world_surface("timber", "#70553b")
 if not yard.has_node("SmithConnection"):
  var node = Node3D.new(); node.name = "SmithConnection"; yard.add_child(node)
  var low = minf(p.y, yard.global_position.y)
  node.global_position = Vector3((a + b) * 0.5, low, p.z)
  Shared.support_house(world, node, {"w": b - a, "d": 12.0})
  var dy = yard.global_position.y - p.y
  var ramp = Node3D.new(); node.add_child(ramp); ramp.position.y = (p.y + yard.global_position.y) * 0.5 - low - 0.15; ramp.rotation.z = atan2(dy, span)
  B.box(ramp, Vector3.ZERO, Vector3(sqrt(span * span + dy * dy), 0.3, 12), stone, true)
  var roof_y = maxf(p.y + 3.1, yard.global_position.y + 3.25)
  B.box(node, Vector3(0, roof_y - low, 0), Vector3(span + 0.4, 0.2, 12.2), B.world_surface("stone", "#635b51"))
  for z in [-5.8, 5.8]: B.box(node, Vector3(0, roof_y - low - 0.2, z), Vector3(span + 0.4, 0.24, 0.22), wood)
  node.set_meta("west_edge", a); node.set_meta("east_edge", b)
  B.batch_static(node)
 if house.has_node("SmithYardEntry"): return
 var depth: float = house.get_meta("building_depth")
 var back = -depth * 0.5
 var door = Node3D.new(); door.name = "RearServiceDoor"; house.add_child(door)
 B.box(door, Vector3(0, 1.2, back - 0.15), Vector3(2, 2.4, 0.12), wood)
 for x in [-1.1, 1.1]: B.box(door, Vector3(x, 1.3, back - 0.22), Vector3(0.15, 2.6, 0.15), stone)
 B.box(door, Vector3(0, 2.6, back - 0.22), Vector3(2.35, 0.15, 0.15), stone)
 var outside = Vector3(0, 0.2, back - 1.5)
 var outside_world = house.to_global(outside)
 var t = clampf((outside_world.x - a) / span, 0, 1)
 outside.y = lerpf(p.y, yard.global_position.y, t) - p.y + 0.2
 var access = load("res://scripts/building_access.gd")
 access._marker(house, "SmithYardEntry", "brindlewick_smith_yard_enter", "Enter Bramm's shop", outside, Vector3(0, 0.2, back + 1.35), "Bramm's blacksmith")
 access._marker(house, "SmithYardExit", "brindlewick_smith_yard_exit", "Return to the forge yard", Vector3(0, 0.2, back + 1.35), outside, "Bramm's forge yard")
 if house.get_meta("separate_interior", false):
  house.get_node("SmithYardEntry").set_meta("settlement_room_entry", true)
  var old_exit = house.get_node("SmithYardExit")
  old_exit.remove_from_group("interactable")
  old_exit.hide()
