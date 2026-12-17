extends Node3D
const B = preload("res://scripts/build.gd")
const Places = preload("res://scripts/locations.gd")
const Harvestable = preload("res://scripts/harvestable.gd")
const FoodModels = preload("res://scripts/item_models.gd")
const Discoveries = preload("res://scripts/regional_discoveries.gd")
const Dressing = preload("res://scripts/asset_dressing.gd")
const Imported = preload("res://scripts/imported_assets.gd")
const Fixed = preload("res://scripts/fixed_world.gd")
const RoadSurface = preload("res://scripts/road_surface.gd")
const EDGES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
var world
var atlas
var distant_material: ShaderMaterial
var _terrain_domain: Rect2i
var _terrain_strides: PackedByteArray
var _terrain_tiles: Dictionary = {}
var _terrain_tiles_with_streaming: Dictionary = {}
var _skyline_camera_cell := Vector2i(1 << 24, 1 << 24)
var _skyline_distance := 5200.0
var _chunks: Dictionary = {}
var _coverage_dirty := false
var castle_proxy: Node3D
var water_materials: Array = []
var _river_meshes: Array = []
var _lake_meshes: Array = []
var _shore_queue: Array = []
var _forest_instances: Dictionary = {}
var _forest_hidden: Dictionary = {}
var _forest_page_ids: Array = []
var _forest_dirty := false
var _forest_batches: Array[MultiMeshInstance3D] = []
var _forest_materials: Array[ShaderMaterial] = []
var _forest_range := 4000.0
var live: Dictionary = {}
var clock := 0.0
var terrain_mask: ImageTexture
var terrain_mask_data: Image
var _coverage_signature: int = -1
const WATER_CACHE := "res://assets/world/backdrop/atlas-water.res"

func setup(context) -> void:
	name = "AtlasScenery"; world = context; atlas = world.atlas
	update_view_quality(int(world.state.settings.quality))
	load("res://scripts/world_wayfinding.gd").build(self, world)
	_distant_terrain()
	_distant_forests()
	_load_water_meshes()
	var rivers: Array = atlas.watercourses()
	var lakes: Array = atlas.lakes()
	for i in rivers.size(): _water(rivers[i], _river_meshes[i] if i < _river_meshes.size() else [])
	for i in lakes.size(): _lake(lakes[i], _lake_meshes[i] if i < _lake_meshes.size() else null)
	_volcanic_fire()
	preload("res://scripts/fizzpeak_falls.gd").build(self)
	for crossing in preload("res://scripts/road_crossings.gd").survey(atlas.roads()): _bridge(crossing)
	_castle_silhouette()

func setup_loading(context, progress: Callable) -> void:
	name = "AtlasScenery"; world = context; atlas = world.atlas
	update_view_quality(int(world.state.settings.quality))
	ResourceLoader.load_threaded_request("res://assets/world/backdrop/current-terrain.res")
	if ResourceLoader.exists(WATER_CACHE): ResourceLoader.load_threaded_request(WATER_CACHE)
	progress.call("Finding the old roads")
	await get_tree().process_frame
	load("res://scripts/world_wayfinding.gd").build(self, world)
	progress.call("Painting the far horizon")
	await get_tree().process_frame
	_distant_terrain()
	await get_tree().process_frame
	progress.call("Growing distant forests")
	await get_tree().process_frame
	var groups := _forest_groups()
	var cells: Dictionary = {}
	var deadline := Time.get_ticks_usec() + 4000
	for index in groups.size():
		_collect_forest(groups[index], cells, index)
		if Time.get_ticks_usec() >= deadline:
			await get_tree().process_frame
			deadline = Time.get_ticks_usec() + 4000
	var variants := {}
	for key in cells:
		_forest_cell(key, cells[key], variants)
		if Time.get_ticks_usec() >= deadline:
			await get_tree().process_frame
			deadline = Time.get_ticks_usec() + 4000
	progress.call("Following rivers and bridges")
	await get_tree().process_frame
	_load_water_meshes()
	var rivers: Array = atlas.watercourses()
	var lakes: Array = atlas.lakes()
	for i in rivers.size(): _water(rivers[i], _river_meshes[i] if i < _river_meshes.size() else [])
	for i in lakes.size(): _lake(lakes[i], _lake_meshes[i] if i < _lake_meshes.size() else null)
	for crossing in preload("res://scripts/road_crossings.gd").survey(atlas.roads()):
		_bridge(crossing); await get_tree().process_frame
	_volcanic_fire()
	preload("res://scripts/fizzpeak_falls.gd").build(self)
	progress.call("Raising distant landmarks")
	await get_tree().process_frame
	_castle_silhouette()

## Distant impostor forests are grouped into large cells: each cell is one draw call, and
## the near trees are still masked out per pixel by the forest shader, so bigger cells cost
## far fewer draws for the same picture. (Was 192 m, ~1,400 draws across the map.)
const FOREST_CELL := 768.0
const FOREST_RANGES := [3000.0, 4000.0, 5400.0]
const SKYLINE_RANGES := [4400.0, 5200.0, 6200.0]
const TERRAIN_TILE_CHUNKS := 8

func update_view_quality(quality: int) -> void:
	var preset := clampi(quality, 0, FOREST_RANGES.size() - 1)
	_forest_range = FOREST_RANGES[preset]
	_skyline_distance = SKYLINE_RANGES[preset]
	_update_skyline_lod(true)
	for material in _forest_materials:
		material.set_shader_parameter("forest_range", _forest_range)
	for batch in _forest_batches:
		batch.visibility_range_end = _forest_range + FOREST_CELL * 0.75

## Merge every mesh under a purely decorative far proxy into one draw per material.
static func flatten_static(root: Node3D) -> int:
	var JointBatches = load("res://scripts/joint_draw_batches.gd")
	var tools: Dictionary = {}
	var materials: Dictionary = {}
	var sources: Array = []
	var inverse := root.global_transform.affine_inverse()
	for geometry in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var frames: Array = []
		var base: Transform3D = inverse * geometry.global_transform
		if geometry is MeshInstance3D and geometry.mesh != null:
			mesh = geometry.mesh; frames = [base]
		elif geometry is MultiMeshInstance3D and geometry.multimesh != null and geometry.multimesh.mesh != null:
			mesh = geometry.multimesh.mesh
			for i in geometry.multimesh.instance_count: frames.append(base * geometry.multimesh.get_instance_transform(i))
		else: continue
		var ok := true
		for surface in mesh.get_surface_count():
			var paint = geometry.material_override if geometry.material_override != null else (geometry.get_surface_override_material(surface) if geometry is MeshInstance3D else null)
			if paint == null: paint = mesh.surface_get_material(surface)
			if paint == null or not JointBatches.merge_safe(paint) or (mesh is ArrayMesh and mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES): ok = false; break
		if not ok: continue
		for surface in mesh.get_surface_count():
			var paint = geometry.material_override if geometry.material_override != null else (geometry.get_surface_override_material(surface) if geometry is MeshInstance3D else null)
			if paint == null: paint = mesh.surface_get_material(surface)
			if not tools.has(paint):
				var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES); tools[paint] = tool
			for frame in frames: tools[paint].append_from(mesh, surface, frame)
		sources.append(geometry)
	if sources.size() < 2: return 0
	for paint in tools:
		var merged := MeshInstance3D.new(); merged.name = "FlattenedSilhouette"
		merged.mesh = tools[paint].commit(); merged.material_override = paint
		merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(merged)
	for geometry in sources: geometry.queue_free()
	return sources.size() - tools.size()

func _castle_silhouette() -> void:

	var proxy = Node3D.new(); proxy.name = "CastleSilhouette"; add_child(proxy)
	castle_proxy = proxy
	var p: Vector2 = atlas.nodes.blackthornkeep
	proxy.position = Vector3(p.x, atlas.height_at(p), p.y)
	load("res://scripts/landmark_art.gd").castle(proxy, false); B.batch_static(proxy)
	for mesh in proxy.find_children("*", "GeometryInstance3D", true, false):
		mesh.visibility_range_begin = 0; mesh.visibility_range_end = 0; mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flatten_static(proxy)

func _process(dt: float) -> void:
	if _coverage_dirty: _update_coverage()
	if _forest_dirty: _update_forest_visibility()
	_update_skyline_lod()
	clock += dt
	if not _shore_queue.is_empty() and not get_viewport().disable_3d and is_visible_in_tree():
		var job: Dictionary = _shore_queue.pop_front()
		var art := preload("res://scripts/waterside_dressing.gd")
		if job.kind == "river": art.river(self, world, job.profile)
		else: art.lake(self, world, job.profile)
	for material in water_materials: material.set_shader_parameter("world_time", clock)

func _distant_terrain() -> void:
	const path := "res://assets/world/backdrop/current-terrain.res"
	var backdrop := (ResourceLoader.load_threaded_get(path) if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(path)) as Resource
	_terrain_domain = backdrop.get_meta("domain")
	_terrain_strides = backdrop.get_meta("strides")
	distant_material = ShaderMaterial.new()
	distant_material.shader = preload("res://shaders/atlas_distant.gdshader")
	preload("res://scripts/regional_ground.gd").configure(distant_material)
	distant_material.set_shader_parameter("terrain_origin", Vector2(_terrain_domain.position))
	distant_material.set_shader_parameter("terrain_extent", Vector2(_terrain_domain.size))
	var tiles: Array = backdrop.get_meta("tiles")
	var origins: PackedVector2Array = backdrop.get_meta("origins")
	for i in tiles.size():
		var tile = B.mesh(self, tiles[i], distant_material)
		tile.name = "DistantTerrainTile_%d" % i
		tile.position = Vector3(origins[i].x, 0, origins[i].y)
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var key := (Vector2i(origins[i] / 48.0) - _terrain_domain.position) / TERRAIN_TILE_CHUNKS
		_terrain_tiles[key] = tile

func set_completed_chunks(chunks: Dictionary) -> void:
	_chunks = chunks
	_coverage_dirty = true
	_forest_dirty = true

func _update_coverage() -> void:
	_coverage_dirty = false
	var ownership: Array = []
	for key in _chunks:
		var chunk: Node3D = _chunks[key]
		ownership.append([key, chunk.get_instance_id()])
	var signature := hash(ownership)
	if signature == _coverage_signature: return
	_coverage_signature = signature
	var domain := _terrain_domain
	if terrain_mask_data == null:
		terrain_mask_data = Image.create(domain.size.x, domain.size.y, false, Image.FORMAT_R8)
	terrain_mask_data.fill(Color.BLACK)
	var count := 0
	var covered_tiles := {}
	for key in _chunks:
		var chunk: Node3D = _chunks[key]
		_update_stitches(key, chunk)
		if not domain.has_point(key): continue
		var cell: Vector2i = key - domain.position
		covered_tiles[cell / TERRAIN_TILE_CHUNKS] = true
		terrain_mask_data.set_pixel(cell.x, cell.y, Color.WHITE)
		count += 1


	for key in _terrain_tiles_with_streaming:
		if not covered_tiles.has(key): _terrain_tiles[key].lod_bias = 1.0
	for key in covered_tiles:
		if not _terrain_tiles_with_streaming.has(key): _terrain_tiles[key].lod_bias = 512.0
	_terrain_tiles_with_streaming = covered_tiles
	_update_skyline_lod(true)
	if terrain_mask == null:
		terrain_mask = ImageTexture.create_from_image(terrain_mask_data)
	else:
		terrain_mask.update(terrain_mask_data)
	_set_ownership(distant_material, terrain_mask, count)

func _update_skyline_lod(force: bool = false) -> void:
	var viewport := get_viewport()
	if viewport == null or _terrain_tiles.is_empty(): return
	var camera := viewport.get_camera_3d()
	if camera == null: return
	var point := Vector2(camera.global_position.x, camera.global_position.z)
	var cell := Vector2i((point / 128.0).floor())
	if not force and cell == _skyline_camera_cell: return
	_skyline_camera_cell = cell
	var tile_center := Vector2.ONE * 48.0 * TERRAIN_TILE_CHUNKS * 0.5
	for key in _terrain_tiles:
		if _terrain_tiles_with_streaming.has(key): continue
		var tile: MeshInstance3D = _terrain_tiles[key]
		var center := Vector2(tile.position.x, tile.position.z) + tile_center
		var threshold := _skyline_distance if tile.lod_bias == 0.0 else _skyline_distance + 180.0
		var bias := 0.0 if point.distance_squared_to(center) > threshold * threshold else 1.0
		if tile.lod_bias != bias: tile.lod_bias = bias

func track_detailed_tree(chunk: Node3D, tree: Node3D, id: String) -> void:
	var details: Dictionary = chunk.get_meta("detailed_forest", {})
	details[id] = weakref(tree)
	chunk.set_meta("detailed_forest", details)
	tree.tree_exiting.connect(_mark_forest_dirty, CONNECT_ONE_SHOT)
	_forest_dirty = true

func _mark_forest_dirty() -> void:
	_forest_dirty = true

func retire_tree(id: String) -> void:
	_set_tree_hidden(id, true)

func _update_forest_visibility() -> void:
	_forest_dirty = false
	var current := {}
	for chunk: Node3D in _chunks.values():
		if not is_instance_valid(chunk) or chunk.is_queued_for_deletion(): continue
		if chunk.get_meta("fixed_dressing_ready", false) and int(chunk.get_meta("chunk_detail_level", 0)) != 0: continue
		var details: Dictionary = chunk.get_meta("detailed_forest", {})
		for id: String in details:
			var tree := details[id].get_ref() as Node3D
			if is_instance_valid(tree) and not tree.is_queued_for_deletion():
				current[id] = true
				_set_tree_hidden(id, true)
	for id: String in _forest_hidden:
		if not current.has(id):
			_set_tree_hidden(id, world.state.taken.has(id))
	_forest_hidden = current

func _set_tree_hidden(id: String, hidden: bool) -> void:
	var entry: Dictionary = _forest_instances.get(id, {})
	if entry.is_empty() or entry.hidden == hidden: return
	entry.hidden = hidden
	var frame: Transform3D = entry.frame
	if hidden: frame.basis = Basis.from_scale(Vector3.ONE * 1.0e-06)
	entry.batch.multimesh.set_instance_transform(entry.slot, frame)

func _set_ownership(material: ShaderMaterial, mask: ImageTexture, count: int) -> void:
	material.set_shader_parameter("terrain_chunk_count", count)
	if material.get_shader_parameter("terrain_ownership") == mask: return
	material.set_shader_parameter("terrain_ownership", mask)

func terrain_stride(key: Vector2i) -> int:
	if not _terrain_domain.has_point(key): return 24
	var cell := key - _terrain_domain.position
	return _terrain_strides[cell.y * _terrain_domain.size.x + cell.x]

func _update_stitches(key: Vector2i, chunk: Node3D) -> void:
	var old_mask := int(chunk.get_meta("atlas_edge_mask", -1))
	var edge_mask := 0
	for edge in EDGES.size():
		var neighbor: Vector2i = key + EDGES[edge]
		if not _chunks.has(neighbor) and _terrain_domain.has_point(neighbor):
			edge_mask |= 1 << edge
	if edge_mask == old_mask: return
	chunk.set_meta("atlas_edge_mask", edge_mask)
	for edge in EDGES.size():
		var stitch := chunk.get_node_or_null("TerrainStitch%d" % edge) as MeshInstance3D
		var needed := (edge_mask & (1 << edge)) != 0
		if stitch == null and needed: _build_stitch(key, chunk, edge)
		elif stitch != null: stitch.visible = needed

func _build_stitch(key: Vector2i, chunk: Node3D, edge: int) -> void:


	var stride := mini(terrain_stride(key), terrain_stride(key + EDGES[edge]))
	var start := Vector2(48 if edge == 1 else 0, 48 if edge == 2 else 0)
	var axis := Vector2.RIGHT if edge % 2 == 0 else Vector2.DOWN
	var origin := Vector2(key) * 48
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var far_start := 0.0
	var far_end := 0.0
	var sample_step := 1 if chunk.get_meta("camp_terrain", false) else 3
	if stride == 3 and sample_step == 3: return
	for offset in range(0, 49, sample_step):
		var at := origin + start + axis * offset
		if offset % stride == 0:
			far_start = Fixed.height_at(at)
			far_end = Fixed.height_at(at + axis * stride) if offset < 48 else far_start
		var near_height: float = world.surface_height_at(at.x, at.y)
		var far_height := lerpf(far_start, far_end, float(offset % stride) / stride)
		var local := at - origin
		points.append(Vector3(local.x, near_height, local.y))
		points.append(Vector3(local.x, far_height, local.y))
		var color: Color = world.ground_color_at(at.x, at.y, near_height, Vector3.UP)
		colors.append(color)
		colors.append(color)
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		var i := points.size() - 4
		if i >= 0:
			indices.append_array([i, i + 1, i + 2, i + 2, i + 1, i + 3, i + 2, i + 1, i, i + 3, i + 1, i + 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var stitch_mesh := ArrayMesh.new()
	stitch_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var stitch = B.mesh(chunk, stitch_mesh, world.ground_mat)
	stitch.name = "TerrainStitch%d" % edge
	stitch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _load_water_meshes() -> void:
	if not ResourceLoader.exists(WATER_CACHE): return
	var resource := (ResourceLoader.load_threaded_get(WATER_CACHE) if ResourceLoader.load_threaded_get_status(WATER_CACHE) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(WATER_CACHE)) as Resource
	_river_meshes = resource.get_meta("rivers")
	_lake_meshes = resource.get_meta("lakes")

func _water(water: Dictionary, meshes: Array) -> void:
	_shore_queue.append({"kind": "river", "profile": water})
	var material := _water_material(str(water.kind))
	if meshes.is_empty():
		var profile := preload("res://scripts/water_profile.gd")
		for piece in profile.river_pieces(water): meshes.append(profile.river_mesh(piece))
	for mesh in meshes:
		var surface := B.mesh(self, mesh, material)
		surface.name = "Flowing_" + water.kind
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _water_material(kind: String) -> ShaderMaterial:
	var material = ShaderMaterial.new(); material.shader = preload("res://shaders/atlas_water.gdshader")
	material.set_shader_parameter("liquid_color", Color("#71432a" if kind == "cola" else "#d75b26" if kind == "lava" else "#3d929e"))
	material.set_shader_parameter("foam_color", Color("#f0d5a4" if kind == "cola" else "#f9ba52" if kind == "lava" else "#d9ede2"))
	material.set_shader_parameter("lava", kind == "lava"); material.set_shader_parameter("cola", kind == "cola")
	material.set_shader_parameter("sky_color", Color("#c9a77f") if kind == "cola" else Color("#a9cbe0"))
	water_materials.append(material)
	return material

func _distant_forests() -> void:
	var groups := _forest_groups()
	var cells: Dictionary = {}
	for index in groups.size(): _collect_forest(groups[index], cells, index)
	var variants := {}
	for key in cells: _forest_cell(key, cells[key], variants)

func _forest_groups() -> Array:
	var file := FileAccess.open_compressed("res://assets/world/fixed/forest-ids.bin", FileAccess.READ)
	_forest_page_ids = file.get_var() if file != null else []
	return FileAccess.open("res://assets/world/fixed/forest.bin", FileAccess.READ).get_var()

func _collect_forest(group: Dictionary, cells: Dictionary, index: int) -> void:
	var source_origin := Vector3(group.cell.x * 1024, 0, group.cell.y * 1024)
	var ids: PackedStringArray = _forest_page_ids[index] if index < _forest_page_ids.size() else PackedStringArray()
	var chunks := {}
	for slot in group.transforms.size():
		var frame: Transform3D = group.transforms[slot]
		frame.origin += source_origin
		var point := Vector2(frame.origin.x, frame.origin.z)
		var tree_key := Vector2i((point / 48.0).floor())
		if RoadSurface.on_road(point): continue
		if terrain_stride(tree_key) == 3 and Fixed.reserved(point, 2.0): continue
		var id := ids[slot] if slot < ids.size() else _find_tree_id(point, tree_key, chunks)
		if world.state.taken.has(id): continue
		var height := Fixed.height_at(point)
		if Fixed.rebuilt() and not Fixed.tree_ground(point, height, int(group.region)): continue
		frame.origin.y = _forest_ground_height(point)
		var cell := Vector2i((point / FOREST_CELL).floor())
		var key := Vector3i(cell.x, group.region, cell.y)
		var bucket: Dictionary = cells.get_or_add(key, {"frames": [] as Array[Transform3D], "ids": PackedStringArray()})
		frame.origin -= Vector3(cell.x * FOREST_CELL, 0, cell.y * FOREST_CELL)
		bucket.frames.append(frame)
		bucket.ids.append(id)

func _find_tree_id(point: Vector2, key: Vector2i, chunks: Dictionary) -> String:
	if not chunks.has(key): chunks[key] = Fixed.chunk(key).get("trees", [])
	for record in chunks[key]:
		var at := Vector2(record.point.x, record.point.z) + Vector2(key * 48)
		if point.distance_squared_to(at) < 0.015625:
			return str(record.get("id", "atlas_tree_%s_%s_%s" % [key.x, key.y, record.slot]))
	return ""

func _forest_ground_height(point: Vector2) -> float:
	var grid := point / 3.0
	var key := Vector2i(grid.floor())
	var uv := grid - Vector2(key)
	var b := Fixed.stream_height(key + Vector2i.RIGHT)
	var c := Fixed.stream_height(key + Vector2i.DOWN)
	if uv.x + uv.y <= 1.0:
		var a := Fixed.stream_height(key)
		return a + (b - a) * uv.x + (c - a) * uv.y
	var d := Fixed.stream_height(key + Vector2i.ONE)
	return d + (c - d) * (1.0 - uv.x) + (b - d) * (1.0 - uv.y)

func _forest_cell(key: Vector3i, bucket: Dictionary, variants: Dictionary) -> void:
	var trees = preload("res://scripts/regional_trees.gd")
	var region := key.y
	var transforms: Array[Transform3D] = bucket.frames
	if not variants.has(region):
		variants[region] = trees.distant_mesh(region)
		var material: ShaderMaterial = variants[region].material
		material.set_shader_parameter("forest_range", _forest_range)
		_forest_materials.append(material)
	var holder := Node3D.new()
	holder.name = "RegionalForest_%d_%d_%d" % [region, key.x, key.z]
	holder.position = Vector3(key.x * FOREST_CELL, 0, key.z * FOREST_CELL)
	add_child(holder)
	B.instances(holder, transforms, variants[region], null)
	var batch: MultiMeshInstance3D = holder.get_child(0)
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.set_meta("regional_tree_asset", trees.asset_id(region))
	var tree_bounds := AABB(Vector3(-0.95, -0.25, -0.95), Vector3(1.9, 1.5, 1.9))
	var bounds := transforms[0] * tree_bounds
	for index in transforms.size():
		var frame := transforms[index]
		bounds = bounds.merge(frame * tree_bounds)
		var id: String = bucket.ids[index]
		if not id.is_empty():
			_forest_instances[id] = {"batch": batch, "slot": index, "frame": frame, "hidden": false}
	batch.custom_aabb = bounds
	batch.visibility_range_end = _forest_range + FOREST_CELL * 0.75
	batch.visibility_range_end_margin = 90.0
	_forest_batches.append(batch)

func _lake(lake: Dictionary, mesh: ArrayMesh) -> void:
	if mesh == null: mesh = preload("res://scripts/water_profile.gd").lake_mesh(lake)
	var material = _water_material(str(lake.kind))
	material.set_shader_parameter("still_lake", true)
	material.set_shader_parameter("foam_start", 0.84)
	material.set_shader_parameter("wave_strength", 0.035)
	var surface = B.mesh(self, mesh, material)
	surface.name = "Lake_" + lake.kind; surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if str(lake.kind) != "lava":
		_embankments(lake)
		_shore_queue.append({"kind": "lake", "profile": lake})

## Where a lake's shore runs over ground lower than the water (and no river carries it on),
## a stone embankment holds the water in, so it never hangs in the air.
func _embankments(lake: Dictionary) -> void:
	if lake.get("natural_shore", false): return
	var W = preload("res://scripts/water_profile.gd")
	var outline: PackedVector2Array = PackedVector2Array(lake.outline)
	var height := float(lake.height)
	var stone := ShaderMaterial.new(); stone.shader = preload("res://shaders/interior_stone.gdshader")
	stone.set_shader_parameter("stone_color", Color("#8a8379")); stone.set_shader_parameter("masonry", true)
	stone.set_shader_parameter("detail_tex", preload("res://assets/surfaces/stone.png"))
	stone.set_shader_parameter("accent_color", Color("#5e7c3c")); stone.set_shader_parameter("accent_amount", 0.45)
	var cap := B.world_surface("stone", "#a39b8e")
	var built := 0
	for i in range(outline.size()):
		var a: Vector2 = outline[i]; var b: Vector2 = outline[(i + 1) % outline.size()]
		var low := minf(W.terrain_height(a), W.terrain_height(b))
		if low > height - 0.3: continue
		var mid := (a + b) * 0.5
		var river_near := false
		for q in [a, mid, b]:
			var found: Dictionary = W.sample(q + (q - lake.pos).normalized() * 3.0)
			if not found.is_empty() and float(found.height) < height - 0.05: river_near = true
		if river_near: continue
		var length := a.distance_to(b) + 1.2
		var out: Vector2 = (mid - lake.pos).normalized()
		var at: Vector2 = mid + out * 0.6
		var bottom := low - 0.6; var top := height + 0.35
		var wall := Node3D.new(); wall.name = "LakeEmbankment"; add_child(wall)
		wall.position = Vector3(at.x, (bottom + top) * 0.5, at.y)
		wall.rotation.y = atan2(b.x - a.x, b.y - a.y)
		var dry := signf(out.dot(Vector2(cos(wall.rotation.y), -sin(wall.rotation.y))))
		B.box(wall, Vector3.ZERO, Vector3(1.4, top - bottom, length), stone, true)
		B.box(wall, Vector3(0, (top - bottom) * 0.5 + 0.1, 0), Vector3(1.7, 0.22, length + 0.1), cap)
		# A buttress on the dry side of each stretch, stepping out at the foot.
		B.box(wall, Vector3(dry * 1.0, -(top - bottom) * 0.25, 0), Vector3(0.9, (top - bottom) * 0.5, 1.4), stone)
		B.box(wall, Vector3(dry * 0.85, 0.1, 0), Vector3(0.6, (top - bottom) * 0.5, 1.1), stone)


		flatten_static(wall)
		for geometry in wall.find_children("*", "GeometryInstance3D", true, false):
			geometry.visibility_range_end = 280.0
			geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		built += 1
	set_meta("lake_embankments", int(get_meta("lake_embankments", 0)) + built)

func _bridge(crossing: Dictionary) -> void:
	preload("res://scripts/road_crossings.gd").build(self, world, crossing)

func stream_at(position: Vector3) -> void:
	var wanted = {}
	for group in atlas.island_groups():
		if Vector2(position.x, position.z).distance_to(group.pos) < 280:
			var id = "sky_" + str(group.region); wanted[id] = true
			if not live.has(id): live[id] = _islands(group)
	var castle: Vector2 = atlas.nodes.blackthornkeep
	if Vector2(position.x, position.z).distance_to(castle) < 310:
		wanted.castle = true
		if not live.has("castle"): live.castle = _castle(castle)
	for id in live.keys():
		if not wanted.has(id): live[id].hide(); live[id].queue_free(); live.erase(id)


	if is_instance_valid(castle_proxy): castle_proxy.visible = not live.has("castle")

func _islands(group: Dictionary) -> Node3D:
	var root = Node3D.new(); root.name = "IslandRoute_" + str(group.region); add_child(root)
	var ground = world.surface_height_at(group.lower_pos.x, group.lower_pos.y); var floor_height = atlas.island_floor(group)
	root.position = Vector3(group.pos.x, floor_height, group.pos.y)
	var stone = B.mat("#776f83" if group.region in [14, 15] else "#797964")
	var top = B.mat(atlas.COLORS[group.region - 9])
	for i in range(group.names.size()):
		var at = Vector3(i * 24, 0, 0)


		load("res://scripts/landmark_art.gd").island_rocks(root, at)
		B.cyl(root, at - Vector3.UP * 0.7, 7, 1.4, top, true)
		Places.signboard(root, at + Vector3(0, 2, -4), str(group.names[i]), 0, 3)
		Discoveries.island(world, root, group, i, at)
		if i > 0:
			load("res://scripts/landmark_art.gd").bridge(root, at - Vector3(12, 0, 0), 25, 3.2, 0.0, false)
	var lower = Vector3(group.lower_pos.x, ground + 0.25, group.lower_pos.y)
	var upper = root.position + Vector3(0, 0.25, 0)
	Places.entrance(self, "atlas_lift_" + str(group.region), lower + Vector3.UP * 0.7, upper, str(group.names[0]), "Ride the free sky lift")

	var entry = get_child(get_child_count() - 1); remove_child(entry); root.add_child(entry); entry.position -= root.position
	B.cyl(root, lower - root.position - Vector3.UP * 0.25, 3, 0.1, stone, true)
	Places.entrance(root, "atlas_return_" + str(group.region), Vector3(-4, 0.7, 0), lower, "The open road", "Return to the ground")
	B.batch_static(root)
	return root

func _castle(p: Vector2) -> Node3D:
	var root = Node3D.new(); root.name = "BlackthornKeep"; add_child(root)
	root.position = Vector3(p.x, atlas.height_at(p), p.y)
	load("res://scripts/landmark_art.gd").castle(root, true, world)
	B.batch_static(root); return root

func scatter_tree(parent: Node3D, key: Vector2i, i: int, _legacy_rng: RandomNumberGenerator = null) -> void:
	for record in preload("res://scripts/fixed_world.gd").chunk(key).get("trees", []):
		if int(record.slot) == i: preload("res://scripts/fixed_dressing.gd").tree(world, parent, key, record)


func _volcanic_fire() -> void:
	var records: Array = preload("res://scripts/fixed_world.gd").metadata().get("volcanic_fire", [])
	if records.is_empty(): return
	var holder = Node3D.new(); holder.name = "VolcanicFire"; add_child(holder)
	var template = B.flame(holder, Vector3.ZERO, Vector3.ONE)
	var shape: Mesh = template.mesh; template.free()
	var material = ShaderMaterial.new(); material.shader = preload("res://shaders/volcanic_fire.gdshader")
	var cells = {}
	for record in records:
		var p: Vector3 = record.point; var size: float = record.size
		if Fixed.rebuilt(): p.y = Fixed.height_at(Vector2(p.x, p.z))
		var cell = Vector2i(floori(p.x / 192), floori(p.z / 192))
		if not cells.has(cell): cells[cell] = []
		var origin = Vector3(cell.x * 192, 0, cell.y * 192)
		var dimensions = Vector3(size * 0.65, size, size * 0.6)
		cells[cell].append(Transform3D(Basis(Vector3.UP, record.yaw).scaled(dimensions), p - origin + Vector3.UP * (size * 0.5 - 0.07)))
	for cell in cells:
		var group = Node3D.new(); group.position = Vector3(cell.x * 192, 0, cell.y * 192); holder.add_child(group)
		var frames: Array[Transform3D] = []; frames.assign(cells[cell])
		B.instances(group, frames, shape, material)
		var batch: MultiMeshInstance3D = group.get_child(0)
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visibility_range_end = 150.0
