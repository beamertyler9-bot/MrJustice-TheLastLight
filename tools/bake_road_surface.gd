extends SceneTree

func _initialize() -> void:
	var atlas = preload("res://scripts/world_atlas.gd").new()
	var roads = preload("res://scripts/road_surface.gd")
	var resource: Resource = roads.bake(atlas)
	var error := ResourceSaver.save(resource, roads.ATLAS_PATH, ResourceSaver.FLAG_COMPRESS)
	print("Road mask cells: ", resource.get_meta("painted_cells"), ", save result: ", error)
	quit(error)
