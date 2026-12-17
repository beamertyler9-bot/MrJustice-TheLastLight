extends SceneTree
## Simplifies the rigid (unskinned) meshes of creature scenes that were not built with the
## sculpt kit, in place: each surface is reduced with the engine's mesh optimizer to about
## `keep` of its triangles, keeping vertex colours, UVs and normals, and unused vertices are
## dropped. Run with:
## godot --headless --path . --script res://tools/simplify_cast_meshes.gd -- <keep 0..1> <scene paths>
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var keep := float(args[0])
	for path in args.slice(1):
		var scene: Node = load(path).instantiate()
		var before := 0; var after := 0
		for m in scene.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.skin != null or not (mi.mesh is ArrayMesh): continue
			var src := mi.mesh as ArrayMesh
			var out := ArrayMesh.new()
			for s in src.get_surface_count():
				var arrays: Array = src.surface_get_arrays(s)
				var idx = arrays[Mesh.ARRAY_INDEX]
				var tris: int = (idx.size() if idx != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
				before += tris
				var best := PackedInt32Array()
				if idx != null and tris > 60:
					var im := ImporterMesh.new()
					im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
					im.generate_lods(25.0, 60.0, [])
					var want := int(tris * keep)
					for l in im.get_surface_lod_count(0):
						var li: PackedInt32Array = im.get_surface_lod_indices(0, l)
						if li.size() / 3 >= want * 0.8 and (best.is_empty() or li.size() < best.size()): best = li
				if not best.is_empty():
					arrays = _compact(arrays, best)
				after += (arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX] != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				out.surface_set_material(s, src.surface_get_material(s))
			mi.mesh = out
		var packed := PackedScene.new(); packed.pack(scene)
		print("SIMPLIFY %s %d -> %d %s" % [path.get_file(), before, after, error_string(ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS))])
		scene.free()
	quit()


## Keeps only the vertices the new index list uses.
func _compact(arrays: Array, indices: PackedInt32Array) -> Array:
	var remap := {}
	var order: Array = []
	var ni := PackedInt32Array(); ni.resize(indices.size())
	for k in indices.size():
		var v := indices[k]
		if not remap.has(v): remap[v] = order.size(); order.append(v)
		ni[k] = remap[v]
	var out := []; out.resize(Mesh.ARRAY_MAX)
	for slot in Mesh.ARRAY_MAX:
		var a = arrays[slot]
		if a == null or slot == Mesh.ARRAY_INDEX: continue
		var per := 1
		if slot == Mesh.ARRAY_TANGENT or slot == Mesh.ARRAY_BONES or slot == Mesh.ARRAY_WEIGHTS: per = a.size() / arrays[Mesh.ARRAY_VERTEX].size()
		var b = a.duplicate(); b.resize(order.size() * per)
		for k in order.size():
			for c in per: b[k * per + c] = a[int(order[k]) * per + c]
		out[slot] = b
	out[Mesh.ARRAY_INDEX] = ni
	return out
