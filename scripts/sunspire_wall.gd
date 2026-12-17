extends RefCounted

const Art = preload("res://scripts/build.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const PIER_OFFSET := 6.2
const PIER_WIDTH := 2.6
const WALL_WIDTH := 1.75
const WALL_HEIGHT := 3.5
const GATES := {
	"CaravanGate": {"p": Vector2(-84, -11.1), "across": Vector2.DOWN, "road": "Sunspire Trade Road"},
	"EastGate": {"p": Vector2(93, -31.22), "across": Vector2.DOWN, "road": "Caravan Road"},
	"OasisGate": {"p": Vector2(5.286, 74), "across": Vector2.RIGHT, "road": "Oasis Road"}
}

static var _runs: Array = []

static func runs() -> Array:
	if not _runs.is_empty(): return _runs
	_runs = [
		[pier("CaravanGate", -1), Vector2(-84, -42), Vector2(-76, -67), Vector2(-60, -78),
			Vector2(72, -78), Vector2(93, -62), pier("EastGate", -1)],
		[pier("EastGate", 1), Vector2(93, 44), Vector2(74, 68), Vector2(40, 74), pier("OasisGate", 1)],
		[pier("OasisGate", -1), Vector2(-48, 74), Vector2(-72, 60), Vector2(-86, 38), pier("CaravanGate", 1)]
	]
	return _runs

static func pier(gate_name: String, side: float) -> Vector2:
	var gate: Dictionary = GATES[gate_name]
	return gate.p + gate.across * (PIER_OFFSET * side)

static func reserved(local: Vector2, padding: float) -> bool:
	for gate_name in GATES:
		for side in [-1.0, 1.0]:
			var tower := Rect2(pier(gate_name, side) - Vector2.ONE * 1.55, Vector2.ONE * 3.1)
			if tower.grow(padding).has_point(local): return true
	for run in runs():
		for i in range(run.size() - 1):
			var closest := Geometry2D.get_closest_point_to_segment(local, run[i], run[i + 1])
			if local.distance_to(closest) < WALL_WIDTH * 0.5 + padding: return true
	return false

static func build(world, parent: Node3D, center: Vector2) -> void:
	var stone := Art.world_surface("stone", "#c48f5d")
	var trim := Art.world_surface("stone", "#e1b57d")
	var wall := Node3D.new()
	wall.name = "PerimeterWall"
	parent.add_child(wall)
	for run in runs():
		for i in range(run.size() - 1):
			var a: Vector2 = run[i]
			var b: Vector2 = run[i + 1]
			var count := ceili(a.distance_to(b) / 7.0)
			for j in range(count):
				section(world, wall, center, a.lerp(b, float(j) / count), a.lerp(b, float(j + 1) / count), stone, trim)
	Art.batch_static(wall)
	for gate_name in GATES:
		build_gate(world, parent, center, gate_name, stone, trim)

static func height(world, center: Vector2, local: Vector2) -> float:
	var p := center + local
	return world.surface_height_at(p.x, p.y)

static func section(world, wall: Node3D, center: Vector2, a: Vector2, b: Vector2, stone: Material, trim: Material) -> void:
	var length := a.distance_to(b)
	var direction := (b - a) / length
	var normal := direction.orthogonal()
	var bounds := Rect2(center + a, Vector2.ZERO).expand(center + b).grow(WALL_WIDTH * 0.5 + 0.15)
	if Occupancy.conflicts(world.state, bounds): return
	var bottom := INF
	var top := -INF
	for i in range(5):
		var line := a.lerp(b, float(i) / 4.0)
		for side in [-1.0, 0.0, 1.0]:
			var y := height(world, center, line + normal * (side * WALL_WIDTH * 0.5))
			bottom = minf(bottom, y - 0.38)
			top = maxf(top, y + WALL_HEIGHT)
	var segment := Node3D.new()
	var midpoint := (a + b) * 0.5
	segment.position = Vector3(midpoint.x, top, midpoint.y)
	segment.rotation.y = atan2(-direction.y, direction.x)
	wall.add_child(segment)
	var depth := top - bottom
	Art.box(segment, Vector3(0, -depth * 0.5, 0), Vector3(length + 0.38, depth, WALL_WIDTH), stone, true)
	Art.box(segment, Vector3(0, 0.08, 0), Vector3(length + 0.32, 0.23, WALL_WIDTH + 0.18), trim)
	for i in range(ceili(length / 1.9)):
		var x := -length * 0.5 + (float(i) + 0.5) * length / ceili(length / 1.9)
		Art.box(segment, Vector3(x, 0.35, 0), Vector3(0.64, 0.4, WALL_WIDTH), stone)

static func build_gate(world, parent: Node3D, center: Vector2, gate_name: String, stone: Material, trim: Material) -> void:
	var spec: Dictionary = GATES[gate_name]
	build_gate_at(world, parent, center, gate_name, spec.p, spec.across, stone, trim)

static func build_gate_at(world, parent: Node3D, center: Vector2, gate_name: String, at: Vector2, across: Vector2, stone: Material, trim: Material) -> void:
	var along := across.orthogonal()
	var offset := across * PIER_OFFSET
	var bounds := Rect2(center + at - offset, Vector2.ZERO).expand(center + at + offset).grow(1.6)
	if Occupancy.conflicts(world.state, bounds): return
	var gate := Node3D.new()
	gate.name = gate_name
	var road_y := height(world, center, at)
	gate.position = Vector3(at.x, road_y, at.y)
	gate.rotation.y = atan2(-along.y, along.x)
	parent.add_child(gate)
	for side in [-1.0, 1.0]:
		var z: float = PIER_OFFSET * side
		var footing := height(world, center, at + across * z) - road_y - 0.55
		Art.box(gate, Vector3(0, (5.63 + footing) * 0.5, z), Vector3(2.9, 5.63 - footing, PIER_WIDTH), stone, true)
		Art.box(gate, Vector3(0, 5.85, z), Vector3(3.15, 0.55, 2.85), trim, true)
		for crenel in [-0.85, 0.85]:
			Art.box(gate, Vector3(0, 6.42, z + crenel), Vector3(2.75, 0.6, 0.56), stone, true)
	var opening := PIER_OFFSET * 2.0 - PIER_WIDTH
	Art.box(gate, Vector3(0, 5.25, 0), Vector3(1.9, 1.18, opening + 0.2), stone, true)
	Art.box(gate, Vector3(0, 5.88, 0), Vector3(2.2, 0.18, opening + 0.4), trim)
	Art.batch_static(gate)
