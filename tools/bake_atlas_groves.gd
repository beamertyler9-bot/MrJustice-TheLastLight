extends SceneTree

const FIXED = preload("res://scripts/fixed_world.gd")
const ATLAS = preload("res://scripts/world_atlas.gd")
const WATER = preload("res://scripts/water_profile.gd")
const PATH := "res://assets/world/fixed/"
const GROVES := [
	[Vector2(-735, -1050), 165.0, 125], [Vector2(-410, -1100), 130.0, 95],
	[Vector2(-625, -1250), 145.0, 110], [Vector2(-250, -1140), 200.0, 145],
	[Vector2(120, -1050), 225.0, 110], [Vector2(-570, -760), 195.0, 120],
	[Vector2(-970, -1182), 160.0, 120], [Vector2(-1390, -1530), 160.0, 110],
	[Vector2(35, -640), 170.0, 100], [Vector2(376, -780), 180.0, 110],
	[Vector2(345, 1265), 215.0, 130], [Vector2(122, 1480), 185.0, 115],
	[Vector2(150, 2015), 220.0, 120], [Vector2(689, 1880), 140.0, 85],
	[Vector2(3200, 1795), 123.0, 65], [Vector2(1230, 185), 165.0, 95],
	[Vector2(4410, 620), 125.0, 85], [Vector2(4880, 883), 150.0, 90],
	[Vector2(3270, -1450), 145.0, 105], [Vector2(3450, -1250), 155.0, 100],
]

func _initialize() -> void:
	var atlas := ATLAS.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 150826
	var groups := {}
	var sectors := {}
	var occupied := {}
	for group in FileAccess.open(PATH + "forest.bin", FileAccess.READ).get_var():
		var key := Vector3i(group.cell.x, group.region, group.cell.y)
		groups[key] = group
		for frame in group.transforms:
			var p := Vector2(group.cell * 1024) + Vector2(frame.origin.x, frame.origin.z)
			occupied[Vector2i((p / 8.0).floor())] = true
	var count := 0
	for grove in GROVES:
		var center: Vector2 = grove[0]
		var accepted := 0
		for index in int(grove[2]) * 4:
			if accepted >= int(grove[2]): break
			var angle := rng.randf() * TAU
			var radius: float = sqrt(rng.randf()) * grove[1]
			var p := center + Vector2.from_angle(angle) * radius
			var region := atlas.region_at(p)
			if region in [12, 13] or FIXED.reserved(p, 4.0) or atlas.path_distance(p) < 8.0: continue
			var slot := Vector2i((p / 8.0).floor())
			if occupied.has(slot): continue
			var y := FIXED.height_at(p)
			if not FIXED.tree_ground(p, y, region) or not WATER.liquid_at(p).is_empty(): continue
			var size := rng.randf_range(0.72, 1.3)
			var yaw := rng.randf_range(0.0, TAU)
			var cell := Vector2i((p / 48.0).floor())
			var regional := Vector2i((Vector2(cell) / 32.0).floor())
			if not sectors.has(regional):
				var file := PATH + "sector_%d_%d.bin" % [regional.x, regional.y]
				sectors[regional] = FileAccess.open(file, FileAccess.READ).get_var() if FileAccess.file_exists(file) else {}
			var sector: Dictionary = sectors[regional]
			if not sector.has(cell): sector[cell] = {"cover": posmod(cell.x * 7 + cell.y * 11, 16)}
			var chunk: Dictionary = sector[cell]
			if not chunk.has("trees"): chunk.trees = []
			var local := p - Vector2(cell * 48)
			chunk.trees.append({"id": "atlas_grove_%d_%d" % [slot.x, slot.y], "point": Vector3(local.x, y, local.y),
				"region": region, "slot": chunk.trees.size(), "yaw": yaw, "size": size})
			var scenery := Vector2i((p / 1024.0).floor())
			var key := Vector3i(scenery.x, region, scenery.y)
			if not groups.has(key): groups[key] = {"region": region, "cell": scenery, "transforms": []}
			var relative := p - Vector2(scenery * 1024)
			groups[key].transforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size),
				Vector3(relative.x, y, relative.y)))
			occupied[slot] = true
			accepted += 1
			count += 1
	for position in sectors:
		FileAccess.open(PATH + "sector_%d_%d.bin" % [position.x, position.y], FileAccess.WRITE).store_var(sectors[position])
	FileAccess.open(PATH + "forest.bin", FileAccess.WRITE).store_var(groups.values())
	print("GROVES ", count)
	quit()
