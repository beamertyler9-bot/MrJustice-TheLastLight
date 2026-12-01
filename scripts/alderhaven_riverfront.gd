extends RefCounted

const B = preload("res://scripts/build.gd")
const P = preload("res://scripts/locations.gd")
const Citadel = preload("res://scripts/alderhaven_citadel.gd")
const Expansion = preload("res://scripts/settlement_expansion.gd")
const QUAY_GATE := Vector2(-90.414, 12)
const DOCK := [QUAY_GATE, Vector2(-96, 12), Vector2(-100, 9)]

static func seat(world, center: Vector2, p: Vector2) -> Vector3:
	return Expansion.seat(world, center, p)

static func build(world, parent: Node3D, site: Dictionary) -> void:
	var center: Vector2 = site.pos
	var stone := B.world_surface("stone", "#867c78")
	var trim := B.world_surface("stone", "#b9ad97")
	var wood := B.world_surface("timber", "#77563f")
	Expansion.perimeter(world, parent, site, PackedVector2Array([Citadel.BRIDGE_GATE, QUAY_GATE]))
	Citadel.build(world, parent, center, stone, trim, wood)
	build_bridge_gate(parent, stone, trim)
	build_quay(world, parent, center, PackedVector2Array(DOCK), stone, wood)
	Expansion.courts(world, parent, site)

static func build_bridge_gate(parent: Node3D, stone: Material, trim: Material) -> void:
	var bridge := parent.get_node("TradeBridge")
	var gate := Node3D.new()
	gate.name = "RiverBridgeGate"
	gate.position = Vector3(Citadel.BRIDGE_GATE.x, bridge.get_meta("deck_height"), Citadel.BRIDGE_GATE.y)
	parent.add_child(gate)
	for side in [-1, 1]:
		B.box(gate, Vector3(0, 1.95, side * 3.75), Vector3(3.5, 6.1, 1.72), stone, true)
		B.box(gate, Vector3(0, 5.1, side * 3.75), Vector3(3.72, 0.44, 1.97), trim)
		B.box(gate, Vector3(0, 3.83, side * 2.72), Vector3(2.08, 0.7, 0.5), trim)
	B.box(gate, Vector3(0, 4.66, 0), Vector3(2.38, 1.06, 6.28), stone, true)
	B.box(gate, Vector3(0, 5.2, 0), Vector3(2.64, 0.26, 6.38), trim)
	for side in [-1.0, 1.0]:
		label_gate(gate, "RIVER GATE", Vector3(side * 1.22, 4.66, 0), side * PI * 0.5)
	B.merge_colored(gate)
	B.batch_static(gate)

static func label_gate(parent: Node3D, title: String, p: Vector3, yaw: float) -> void:
	var label := Label3D.new()
	label.text = title
	label.font_size = 42
	label.pixel_size = 0.01
	label.modulate = Color("#f0d6ad")
	label.position = p
	label.rotation.y = yaw
	parent.add_child(label)

static func plank(parent: Node3D, seat_at: Vector3, yaw: float, size: Vector3, wood: Material) -> void:
	var platform := Node3D.new()
	platform.position = seat_at - Vector3.UP * size.y * 0.5
	platform.rotation.y = yaw
	parent.add_child(platform)
	B.box(platform, Vector3.ZERO, size, wood, true)

static func build_quay(world, parent: Node3D, center: Vector2, dock: PackedVector2Array, stone: Material, wood: Material) -> void:
	var gate := Node3D.new()
	gate.name = "QuayGate"
	gate.position = seat(world, center, dock[0])
	var forward := (dock[1] - dock[0]).normalized()
	var yaw := atan2(forward.x, forward.y)
	gate.rotation.y = yaw
	parent.add_child(gate)
	for side in [-1, 1]: B.box(gate, Vector3(side * 1.83, 1.6, 0), Vector3(1.21, 4.4, 2.1), stone, true)
	B.box(gate, Vector3(0, 3.36, 0), Vector3(3.0, 1.0, 1.8), stone, true)
	label_gate(gate, "QUAY GATE", Vector3(0, 3.4, 0.92), 0)
	var quay := Node3D.new()
	quay.name = "RiverLanding"
	parent.add_child(quay)
	var deck := -INF
	var water := -INF
	for i in range(1, dock.size()):
		for point in [dock[i], dock[i - 1].lerp(dock[i], 0.5)]:
			deck = maxf(deck, seat(world, center, point).y + 0.24)
			var liquid: Dictionary = world.atlas.liquid_at(center + point)
			if not liquid.is_empty(): water = maxf(water, float(liquid.height))
	deck = maxf(deck, water + 0.78)
	var count := maxi(3, ceili(absf(deck - gate.position.y) / 0.16))
	var tread := dock[0].distance_to(dock[1]) / count
	for i in count:
		var p := dock[0].lerp(dock[1], (i + 0.5) / count)
		plank(quay, Vector3(p.x, lerpf(gate.position.y + 0.04, deck, float(i + 1) / count), p.y), yaw, Vector3(2.64, 0.28, tread + 0.08), wood)
	for i in range(1, dock.size() - 1):
		var a := dock[i]
		var b := dock[i + 1]
		var dir := (b - a).normalized()
		var middle := (a + b) * 0.5
		plank(quay, Vector3(middle.x, deck, middle.y), atan2(dir.x, dir.y), Vector3(3.22, 0.28, a.distance_to(b) + 0.62), wood)
		for side in [-1, 1]:
			var p: Vector2 = a + dir.orthogonal() * side * 1.35
			var bottom := minf(seat(world, center, p).y - 0.4, deck - 1.5)
			B.cyl(quay, Vector3(p.x, (bottom + deck) * 0.5 + 0.24, p.y), 0.17, deck - bottom + 0.48, wood, true)
	var tip := dock[dock.size() - 1]
	plank(quay, Vector3(tip.x, deck, tip.y), yaw, Vector3(4.4, 0.28, 3.3), wood)
	P.lantern(quay, Vector3(tip.x, deck, tip.y))
	quay.set_meta("deck_height", deck); quay.set_meta("water_height", water)
	B.merge_colored(quay); B.batch_static(quay)
