extends SceneTree

const Fixed = preload("res://scripts/fixed_world.gd")
const PATH := "res://assets/world/fixed/forest.bin"
const IDS := "res://assets/world/fixed/forest-ids.bin"

func _initialize() -> void:
	var result: Array[PackedStringArray] = []
	var chunks := {}
	var count := 0
	for group in FileAccess.open(PATH, FileAccess.READ).get_var():
		var ids := PackedStringArray()
		for frame in group.transforms:
			var origin: Vector3 = frame.origin
			var point := Vector2(origin.x, origin.z) + Vector2(group.cell * 1024)
			var key := Vector2i((point / 48.0).floor())
			if not chunks.has(key): chunks[key] = Fixed.chunk(key).get("trees", [])
			var closest := 0.125
			var id := ""
			for tree in chunks[key]:
				var other := Vector2(tree.point.x, tree.point.z) + Vector2(key * 48)
				var distance := point.distance_to(other)
				if distance >= closest: continue
				closest = distance
				id = str(tree.get("id", "atlas_tree_%s_%s_%s" % [key.x, key.y, tree.slot]))
			if id.is_empty():
				push_error("No detailed tree matches %s" % point)
				quit(1)
				return
			ids.append(id)
			count += 1
		result.append(ids)
	var output := FileAccess.open_compressed(IDS, FileAccess.WRITE)
	output.store_var(result)
	print("Matched ", count, " distant tree identities.")
	quit()
