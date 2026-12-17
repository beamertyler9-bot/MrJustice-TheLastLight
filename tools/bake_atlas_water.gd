extends SceneTree

const Water = preload("res://scripts/water_profile.gd")

func _initialize() -> void:
	var rivers: Array = []
	var lakes: Array[ArrayMesh] = []
	for river in Water.watercourses():
		var meshes: Array[ArrayMesh] = []
		for piece in Water.river_pieces(river):
			meshes.append(Water.river_mesh(piece))
		rivers.append(meshes)
	for lake in Water.lakes():
		lakes.append(Water.lake_mesh(lake))
	var data := Resource.new()
	data.set_meta("rivers", rivers)
	data.set_meta("lakes", lakes)
	var error := ResourceSaver.save(data, "res://assets/world/backdrop/atlas-water.res", ResourceSaver.FLAG_COMPRESS)
	print("Water surfaces baked: ", rivers.size(), " rivers, ", lakes.size(), " lakes, save result: ", error)
	quit(error)
