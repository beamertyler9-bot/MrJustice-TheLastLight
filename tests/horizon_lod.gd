extends SceneTree

const TERRAIN := "res://assets/world/backdrop/current-terrain.res"

func _initialize() -> void:
	var tiles: Array = load(TERRAIN).get_meta("tiles")
	var coarse := 0
	var skyline := 0
	var skyline_tiles := 0
	var failures := 0
	for tile: ArrayMesh in tiles:
		var arrays := tile.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var old_count := indices.size()
		var skyline_indices := PackedInt32Array()
		var bytes_per_index := 4 if vertices.size() > 65536 else 2
		var surface: Dictionary = tile.get("_surfaces")[0]
		var lods: Array = surface.get("lods", [])
		for i in range(0, lods.size(), 2):
			var packed: PackedByteArray = lods[i + 1]
			if float(lods[i]) < 82.0:
				old_count = packed.size() / bytes_per_index
			elif is_equal_approx(float(lods[i]), 82.0):
				skyline_indices.resize(packed.size() / bytes_per_index)
				for j in skyline_indices.size():
					skyline_indices[j] = packed.decode_u32(j * 4) if bytes_per_index == 4 else packed.decode_u16(j * 2)
		coarse += old_count / 3
		if skyline_indices.is_empty():
			skyline += old_count / 3
			continue
		skyline_tiles += 1
		skyline += skyline_indices.size() / 3
		var end := tile.get_aabb().end
		if _edge_points(vertices, indices, end) != _edge_points(vertices, skyline_indices, end):
			failures += 1
	if skyline_tiles < tiles.size() * 0.9 or skyline > coarse * 0.45:
		failures += 1
	print("HORIZON_LOD_QA tiles=", tiles.size(), " reduced_tiles=", skyline_tiles, " previous_triangles=", coarse, " skyline_triangles=", skyline, " failures=", failures)
	quit(1 if failures else 0)

func _edge_points(vertices: PackedVector3Array, indices: PackedInt32Array, end: Vector3) -> Dictionary:
	var edge := {}
	for index in indices:
		var p := vertices[index]
		if is_zero_approx(p.x) or is_zero_approx(p.z) or is_equal_approx(p.x, end.x) or is_equal_approx(p.z, end.z):
			edge[p] = true
	return edge
