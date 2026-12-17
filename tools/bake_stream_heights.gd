extends SceneTree
const Fixed = preload("res://scripts/fixed_world.gd")

func _initialize() -> void:
	var pages := {}
	var domain := Fixed.chunk_extent()
	for z in range(domain.position.y, domain.end.y):
		for x in range(domain.position.x, domain.end.x):
			var key := Vector2i(x, z)
			if not Fixed.needs_stream_height_page(key): continue
			var samples := PackedFloat32Array()
			samples.resize(256)
			for row in 16:
				for column in 16:
					samples[row * 16 + column] = Fixed.height_at(Vector2(key * 48 + Vector2i(column, row) * 3))
			pages[key] = samples
	var output := FileAccess.open_compressed(Fixed.STREAM_HEIGHTS, FileAccess.WRITE)
	if output == null:
		quit(FileAccess.get_open_error())
		return
	output.store_var(pages)
	print("Baked ", pages.size(), " graded terrain pages")
	quit()
