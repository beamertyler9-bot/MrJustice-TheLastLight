extends RefCounted

const B = preload("res://scripts/build.gd")
const Architecture = preload("res://scripts/interior_architecture.gd")
const Colors := ["#857e6b", "#a57b69", "#86918a", "#bfa178", "#66635e", "#746d80", "#9daec1"]
const Cloth := ["#926043", "#95495a", "#435f63", "#7b5035", "#814a3d", "#59446e", "#4e6190"]

static func approach(parent: Node3D, world, region: int) -> void:
	var index := clampi(region - 9, 0, 6)
	var stone := B.world_surface("stone", Colors[index])
	var bronze := B.mat("#8d7952", 0.52)
	var timber := B.world_surface("timber", "#554b40")
	var banner := B.world_surface("cloth", Cloth[index])
	var gate := Node3D.new()
	gate.name = "SealedDungeonThreshold"
	parent.add_child(gate)
	var back := -0.78
	B.box(gate, Vector3(0, 1.29, back), Vector3(2.86, 2.59, 0.28), timber, true)
	for side in [-1, 1]:
		B.box(gate, Vector3(side * 1.62, 1.42, back), Vector3(0.61, 2.86, 0.9), stone, true)
		B.box(gate, Vector3(side * 1.62, 0.22, back), Vector3(0.87, 0.43, 1.05), stone, true)
		B.box(gate, Vector3(side * 2.73, 1.49, 0.03), Vector3(0.8, 2.98, 0.68), stone, true)
		B.box(gate, Vector3(side * 2.73, 2.12, 0.41), Vector3(0.57, 1.14, 0.07), banner)
		B.box(gate, Vector3(side * 2.73, 2.73, 0.45), Vector3(0.75, 0.09, 0.13), bronze)
		var local := Vector3(side * 3.45, 0, 0.7)
		var on_map := parent.to_global(local)
		local.y = world.surface_height_at(on_map.x, on_map.z) - parent.global_position.y
		B.cyl(gate, local + Vector3.UP * 0.39, 0.3, 0.78, stone, true)
		B.cyl(gate, local + Vector3.UP * 0.79, 0.42, 0.19, bronze, true)
		B.flame(gate, local + Vector3.UP * 0.99, Vector3(0.35, 0.51, 0.35))
	var arch := Node3D.new()
	arch.position.z = back
	gate.add_child(arch)
	Architecture.arch(arch, 3.31, 2.67, 1.1, 0.44, stone)
	for y in [0.52, 1.82]:
		B.box(gate, Vector3(0, y, back + 0.16), Vector3(2.75, 0.13, 0.08), bronze)
	B.box(gate, Vector3(0, 3.21, back), Vector3(2.83, 1.45, 0.61), stone, true)
	B.facet(gate, Vector3(0, 3.3, back + 0.36), Vector3(0.38, 0.58, 0.23), bronze)
	B.merge_colored(gate)
