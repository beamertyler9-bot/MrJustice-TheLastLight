extends Node


const SIZE = 48.0
const NEAR = 45.0
const FAR = 92.0
const MARGIN = 8.0
static var _index_cache: Dictionary = {}
var level: int = -1
var _needs_update := false
var _records: Array = []
var _ground: WeakRef
var _terrain: Array = []
var _terrain_bounds := AABB()
var _has_terrain_bounds := false

static func attach(chunk: Node3D):
	var existing = chunk.get_node_or_null("ChunkLOD")
	if existing != null: return existing
	var controller = load("res://scripts/chunk_lod.gd").new()
	controller.name = "ChunkLOD"; chunk.add_child(controller); controller._capture(chunk)
	return controller

func refresh() -> void:
	_clear_records()
	_needs_update = true
	_capture(get_parent())

func _capture(chunk: Node3D) -> void:
	for node in chunk.find_children("*", "GeometryInstance3D", true, false):
		if node is MeshInstance3D and node.name == "TerrainSurface":
			if _ground == null:
				_ground = weakref(node)
				_terrain = [node.mesh, null, null]
				_terrain_bounds = node.transform * node.mesh.get_aabb()
				_has_terrain_bounds = true
			continue
		if node.name == "AtlasGrass": continue
		if not node.visible or str(node.name).begins_with("TerrainStitch"): continue
		var ancestor = node.get_parent(); var moving = false
		var forest: bool = node.get_meta("forest_canopy", false)
		while ancestor != chunk:


			if ancestor is RigidBody3D: moving = true; break
			if (ancestor.is_in_group("harvestable") and ancestor.get_meta("kind", "") == "tree") or ancestor.get_meta("regional_food", false): forest = true
			ancestor = ancestor.get_parent()
		if moving: continue
		var record = {"node": weakref(node), "layers": node.layers, "bias": node.lod_bias, "shadow": node.cast_shadow, "small": node.is_in_group("world_detail") or node.is_in_group("imported_detail"), "forest": forest, "active": true}
		node.tree_exiting.connect(_restore.bind(record), CONNECT_ONE_SHOT)
		_records.append(record)

func update_viewer(position: Vector3) -> bool:
	var chunk: Node3D = get_parent()
	var point = chunk.to_local(position)
	var distance = Vector2(maxf(0.0, maxf(-point.x, point.x - SIZE)), maxf(0.0, maxf(-point.z, point.z - SIZE))).length()


	if _has_terrain_bounds:
		var vertical := maxf(0.0, maxf(_terrain_bounds.position.y - point.y, point.y - _terrain_bounds.end.y - 24.0))
		distance = Vector2(distance, vertical).length()
	var next = 0 if distance <= NEAR else 1 if distance <= FAR else 2
	if level == 0: next = 2 if distance > FAR + MARGIN else 1 if distance > NEAR + MARGIN else 0
	elif level == 1: next = 0 if distance < NEAR - MARGIN else 2 if distance > FAR + MARGIN else 1
	elif level == 2: next = 0 if distance < NEAR - MARGIN else 1 if distance < FAR - MARGIN else 2
	if next == level and not _needs_update: return false
	_needs_update = false
	level = next; chunk.set_meta("chunk_detail_level", level)
	if _ground != null and is_instance_valid(_ground.get_ref()) and not chunk.get_meta("terrain_keep_detail", false):
		if _terrain[level] == null: _terrain[level] = terrain_mesh(_terrain[0], 2 if level == 1 else 4)
		_ground.get_ref().mesh = _terrain[level]
	for record in _records:
		if not record.active: continue
		var node = record.node.get_ref()
		if not is_instance_valid(node): continue
		if not chunk.is_ancestor_of(node): _restore(record); continue
		node.layers = 0 if level == 2 or (level == 1 and (record.small or record.forest)) else record.layers
		node.lod_bias = record.bias * ([1.0, 0.45, 0.15][level])
		node.cast_shadow = record.shadow if level == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true

func _restore(record: Dictionary) -> void:
	if not record.active: return
	record.active = false
	var node = record.node.get_ref()
	if not is_instance_valid(node): return
	node.layers = record.layers; node.lod_bias = record.bias; node.cast_shadow = record.shadow

func _clear_records() -> void:
	for record in _records:
		_restore(record)
		var node = record.node.get_ref()
		var callback = _restore.bind(record)
		if is_instance_valid(node) and node.tree_exiting.is_connected(callback): node.tree_exiting.disconnect(callback)
	_records.clear()

func _exit_tree() -> void:
	_clear_records()
	if _ground != null and is_instance_valid(_ground.get_ref()): _ground.get_ref().mesh = _terrain[0]

static func terrain_mesh(source: ArrayMesh, stride: int) -> ArrayMesh:
	if source.get_surface_count() != 1: return source
	var arrays := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if vertices.size() != 289: return source
	arrays[Mesh.ARRAY_INDEX] = grid_indices(stride)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, source.surface_get_material(0))
	return result

static func grid_indices(stride: int = 1) -> PackedInt32Array:
	if _index_cache.has(stride): return _index_cache[stride]
	var indices := PackedInt32Array()
	for z in range(0, 16, stride):
		for x in range(0, 16, stride):
			var first := z * 17 + x
			if stride == 1:
				indices.append_array([first, first + 1, first + 17, first + 1, first + 18, first + 17])
				continue
			var ring := PackedInt32Array()
			var step := 1 if z == 0 else stride
			for px in range(x, x + stride + 1, step): ring.append(z * 17 + px)
			step = 1 if x + stride == 16 else stride
			for pz in range(z + step, z + stride + 1, step): ring.append(pz * 17 + x + stride)
			step = 1 if z + stride == 16 else stride
			for px in range(x + stride - step, x - 1, -step): ring.append((z + stride) * 17 + px)
			step = 1 if x == 0 else stride
			for pz in range(z + stride - step, z, -step): ring.append(pz * 17 + x)
			var middle := (z + stride / 2) * 17 + x + stride / 2
			for i in ring.size(): indices.append_array([middle, ring[i], ring[(i + 1) % ring.size()]])
	_index_cache[stride] = indices
	return indices
