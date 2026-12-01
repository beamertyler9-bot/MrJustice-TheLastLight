extends RefCounted

const Art = preload("res://scripts/build.gd")
const Masonry = preload("res://scripts/sunspire_wall.gd")


const GATES := {
	"ChimeGate": {"p": Vector2(91, -64.83736), "across": Vector2(0.56, 0.828493), "road": "Chime Road"},
	"MirrorGate": {"p": Vector2(91, 40.94999), "across": Vector2(-0.49, 0.871722), "road": "Mirror Quays Road"},
	"AmethystGate": {"p": Vector2(86.89666, 84), "across": Vector2(-0.7, 0.714143), "road": "Amethyst Road"}
}

static var _runs: Array = []

static func pier(gate_name: String, side: float) -> Vector2:
	var gate: Dictionary = GATES[gate_name]
	return gate.p + gate.across * (Masonry.PIER_OFFSET * side)

static func runs() -> Array:
	if not _runs.is_empty(): return _runs
	_runs = [
		[Vector2(-116, -43), Vector2(-104, -72), Vector2(-73, -91), Vector2(61, -96), Vector2(100, -87), pier("ChimeGate", -1)],
		[pier("ChimeGate", 1), Vector2(103, -44), Vector2(107, 13), Vector2(101, 33), pier("MirrorGate", -1)],
		[pier("MirrorGate", 1), Vector2(101, 54), Vector2(105, 73), pier("AmethystGate", -1)],
		[pier("AmethystGate", 1), Vector2(67, 97), Vector2(-12, 94), Vector2(-66, 82), Vector2(-94, 71), Vector2(-113, 56)]
	]
	return _runs

static func reserved(local: Vector2, padding: float) -> bool:
	for gate_name in GATES:
		for side in [-1.0, 1.0]:
			var tower := Rect2(pier(gate_name, side) - Vector2.ONE * 1.9, Vector2.ONE * 3.8)
			if tower.grow(padding).has_point(local): return true
	for run in runs():
		for i in range(run.size() - 1):
			var nearest := Geometry2D.get_closest_point_to_segment(local, run[i], run[i + 1])
			if local.distance_to(nearest) < Masonry.WALL_WIDTH * 0.5 + padding: return true
	return false

static func build(world, parent: Node3D, center: Vector2) -> void:
	var stone := Art.world_surface("stone", "#8887a8")
	var trim := Art.world_surface("stone", "#b8b4d1")
	var wall := Node3D.new()
	wall.name = "PerimeterWall"
	parent.add_child(wall)
	for run in runs():
		for i in range(run.size() - 1):
			var a: Vector2 = run[i]
			var b: Vector2 = run[i + 1]
			var count := ceili(a.distance_to(b) / 7.0)
			for j in range(count):
				Masonry.section(world, wall, center, a.lerp(b, float(j) / count), a.lerp(b, float(j + 1) / count), stone, trim)
	Art.batch_static(wall)
	for gate_name in GATES:
		var gate: Dictionary = GATES[gate_name]
		Masonry.build_gate_at(world, parent, center, gate_name, gate.p, gate.across, stone, trim)
		if not parent.has_node(gate_name): continue
		var arch := parent.get_node(gate_name) as Node3D
		for side in [-1.0, 1.0]:
			Art.facet(arch, Vector3(0, 6.85, side * Masonry.PIER_OFFSET), Vector3(0.65, 1.2, 0.65), Art.mat("#a8d3dc", 0.32))
