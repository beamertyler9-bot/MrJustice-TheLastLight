extends RefCounted

const B = preload("res://scripts/build.gd")
const Water = preload("res://scripts/water_profile.gd")

static func lake(parent: Node3D, world, profile: Dictionary) -> void:
	if profile.kind == "lava" or profile.extent.length() < 25.0: return
	var candidates := []
	var outline: PackedVector2Array = profile.outline
	var length := 0.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		length += a.distance_to(b)
		if length < 23.0: continue
		length = 0
		var edge := a.lerp(b, 0.5)
		candidates.append([edge, (edge - profile.pos).normalized(), profile.height])
	_landscape(parent, world, candidates, str(profile.kind))

static func river(parent: Node3D, world, profile: Dictionary) -> void:
	if profile.kind == "lava" or profile.sections.size() < 10: return
	var candidates := []
	var distance := -INF
	for row in profile.sections:
		if row.distance < distance + 35.0: continue
		distance = row.distance
		if row.get("in_lake", false): continue
		var across: Vector2 = (row.right - row.left).normalized()
		if candidates.size() % 4 == 0: candidates.append([row.right, across, row.height])
		candidates.append([row.left, -across, row.height])
	_landscape(parent, world, candidates, str(profile.kind))

static func _landscape(parent: Node3D, world, points: Array, kind: String) -> void:
	var cells := {}
	var rng := RandomNumberGenerator.new()
	var reeds := B.mat("#b7966b" if kind == "cola" else "#829b5c")
	var tuft := B.mat("#b88a6a" if kind == "cola" else "#637f51")
	var pebble := B.world_surface("stone", "#9c8779" if kind == "cola" else "#8a8b79")
	for item in points:
		var direction: Vector2 = item[1]
		var bank: Vector2 = item[0] + direction * 1.7
		rng.seed = hash(bank.snapped(Vector2.ONE))
		if world.atlas.path_distance(bank) < 5.0 or not Water.liquid_at(bank).is_empty(): continue
		var ground: float = world.surface_height_at(bank.x, bank.y)
		var rise := ground - float(item[2])
		if rise < -0.12 or rise > 2.35: continue
		if absf(world.surface_height_at(bank.x + direction.x, bank.y + direction.y) - ground) > 0.8: continue
		var key := Vector2i((bank / 126.0).floor())
		if not cells.has(key):
			var group := Node3D.new()
			group.name = "WatersideLandscape"
			group.position = Vector3(key.x * 126.0, 0, key.y * 126.0)
			parent.add_child(group)
			cells[key] = group
		var cell: Node3D = cells[key]
		for index in range(3):
			var at := bank + direction.orthogonal() * (index - 1) * 0.67 + direction * rng.randf_range(0.06, 0.56)
			if not Water.liquid_at(at).is_empty(): continue
			var p := Vector3(at.x, world.surface_height_at(at.x, at.y), at.y) - cell.position
			if index == 1:
				B.facet(cell, p + Vector3.UP * 0.04, Vector3(rng.randf_range(0.45, 0.95), 0.35, 0.67), pebble)
			else:
				for blade in range(3):
					var top := Vector3((blade - 1) * 0.18, rng.randf_range(0.43, 0.8), rng.randf_range(-0.15, 0.15))
					B.branch(cell, p, p + top, 0.022, tuft, 0.48)
					B.facet(cell, p + top - Vector3.UP * 0.12, Vector3(0.105, 0.25, 0.062), reeds)
	for cell in cells.values():
		B.merge_colored(cell)
		for mesh in cell.find_children("*", "GeometryInstance3D", true, false):
			mesh.visibility_range_end = 135.0
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
