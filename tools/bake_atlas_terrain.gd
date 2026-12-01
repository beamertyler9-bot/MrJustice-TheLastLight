extends SceneTree


const Fixed = preload("res://scripts/fixed_world.gd")
const Expansion = preload("res://scripts/settlement_expansion.gd")
const World = preload("res://scripts/world.gd")
const State = preload("res://scripts/state.gd")
const CHUNK := 48
const TILE_CELLS := 8
const LAND_STEP := 24

var world: Node3D
var domain: Rect2i
var strides := PackedByteArray()
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var samples: Dictionary = {}
var detailed_channels: Dictionary = {}
var tile_origin := Vector2i.ZERO
var tile_end := Vector2i.ZERO

func _initialize() -> void:
	var state = State.new()
	state.expanded_world = true
	world = World.new()
	world.setup(state)
	domain = Fixed.chunk_extent()
	strides.resize(domain.get_area())
	strides.fill(LAND_STEP)
	for bounds in Fixed.settlement_terrain_bounds().values():
		_mark_detail(bounds, 3)
	for site in world.atlas.sites():
		if not Expansion.LEGACY_DISTRICTS.has(site.id): continue
		for lane in Expansion.layout(site.id).roads:
			var start: Vector2 = site.pos + lane.a
			var end: Vector2 = site.pos + lane.b
			_mark_detail(Rect2(start, Vector2.ZERO).expand(end).grow(lane.width * 0.5 + 3), 6)
	for road in world.atlas.roads():
		var step := 3 if road.name == "Fizzpeak summit trail" else 6
		_mark_detail(Rect2(road.a, Vector2.ZERO).expand(road.b).grow(10), step)
	for river in world.atlas.watercourses():
		var detail := 3 if float(river.get("width", 24.0)) < 16.0 else 6
		for i in range(river.sections.size() - 1):
			var a: Dictionary = river.sections[i]
			var b: Dictionary = river.sections[i + 1]
			_mark_detail(Rect2(a.left, Vector2.ZERO).expand(a.right).expand(b.left).expand(b.right).grow(6), detail)
	for lake in world.atlas.lakes():
		var outline: PackedVector2Array = lake.outline
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			_mark_detail(Rect2(a, Vector2.ZERO).expand(b).grow(9), 3 if lake.extent.length() < 70 else 6)
	var cuts: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/bridge_channel_fits.json"))
	for row in cuts:
		var at := Vector2(row[0], row[1]) * 3
		for offset in [Vector2(-3, -3), Vector2(-3, 3), Vector2(3, -3), Vector2(3, 3)]:
			var key := Vector2i(((at + offset) / CHUNK).floor())
			if domain.has_point(key):
				detailed_channels[key] = true
				strides[_index(key)] = 3
	var tiles: Array[ArrayMesh] = []
	var origins := PackedVector2Array()
	var triangles := 0
	var middle_triangles := 0
	var horizon_triangles := 0
	var skyline_triangles := 0
	for z in range(domain.position.y, domain.end.y, TILE_CELLS):
		for x in range(domain.position.x, domain.end.x, TILE_CELLS):
			tile_origin = Vector2i(x, z) * CHUNK
			tile_end = Vector2i(mini(x + TILE_CELLS, domain.end.x), mini(z + TILE_CELLS, domain.end.y)) * CHUNK
			vertices.clear()
			normals.clear()
			colors.clear()
			indices.clear()
			samples.clear()
			for cz in range(z, mini(z + TILE_CELLS, domain.end.y)):
				for cx in range(x, mini(x + TILE_CELLS, domain.end.x)):
					_cell(Vector2i(cx, cz))
			var fine_indices := indices
			var lods := {}
			var previous := fine_indices.size()
			for tier in [[10.0, 12], [42.0, 24]]:
				indices = PackedInt32Array()
				for cz in range(z, mini(z + TILE_CELLS, domain.end.y)):
					for cx in range(x, mini(x + TILE_CELLS, domain.end.x)):
						_cell(Vector2i(cx, cz), tier[1])
				if tier[1] == 12: middle_triangles += indices.size() / 3
				else: horizon_triangles += indices.size() / 3
				if indices.size() < previous:
					lods[tier[0]] = indices
					previous = indices.size()
			indices = PackedInt32Array()
			for edge_z in range(tile_origin.y, tile_end.y, CHUNK):
				for edge_x in range(tile_origin.x, tile_end.x, CHUNK):
					_skyline_cell(Vector2i(edge_x, edge_z))
			skyline_triangles += indices.size() / 3
			if indices.size() < previous:
				lods[82.0] = indices
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_INDEX] = fine_indices
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
			tiles.append(mesh)
			origins.append(Vector2(tile_origin))
			triangles += fine_indices.size() / 3
	var resource := Resource.new()
	resource.set_meta("tiles", tiles)
	resource.set_meta("origins", origins)
	resource.set_meta("domain", domain)
	resource.set_meta("strides", strides)
	var error := ResourceSaver.save(resource, "res://assets/world/backdrop/current-terrain.res", ResourceSaver.FLAG_COMPRESS)
	print("Atlas terrain tiles: ", tiles.size(), ", triangles: ", triangles, ", middle: ", middle_triangles, ", horizon: ", horizon_triangles, ", skyline: ", skyline_triangles, ", save result: ", error)
	world.free()
	quit(error)

func _stride(key: Vector2i) -> int:
	return strides[_index(key)] if domain.has_point(key) else LAND_STEP

func _index(key: Vector2i) -> int:
	return (key.y - domain.position.y) * domain.size.x + key.x - domain.position.x

func _mark_detail(bounds: Rect2, step: int) -> void:
	var first := Vector2i((bounds.position / CHUNK).floor()).max(domain.position)
	var last := Vector2i((bounds.end / CHUNK).floor()).min(domain.end - Vector2i.ONE)
	for z in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var index := _index(Vector2i(x, z))
			strides[index] = mini(strides[index], step)

func _vertex(at: Vector2i) -> int:
	if samples.has(at): return samples[at]
	var source := Vector2(at)
	var h := Fixed.height_at(source)
	var normal := Vector3(
		Fixed.height_at(source - Vector2(3, 0)) - Fixed.height_at(source + Vector2(3, 0)),
		6.0,
		Fixed.height_at(source - Vector2(0, 3)) - Fixed.height_at(source + Vector2(0, 3))
	).normalized()
	var index := vertices.size()
	var local := at - tile_origin
	vertices.append(Vector3(local.x, h, local.y))
	normals.append(normal)
	colors.append(world.ground_color_at(at.x, at.y, h, normal))
	samples[at] = index
	return index

func _skyline_cell(origin: Vector2i) -> void:
	var key := origin / CHUNK
	var native := _stride(key)
	var b := origin + Vector2i(CHUNK, 0)
	var c := origin + Vector2i(0, CHUNK)
	var d := origin + Vector2i.ONE * CHUNK


	var top := mini(native, _stride(key + Vector2i.UP)) if origin.y == tile_origin.y else CHUNK
	var right := mini(native, _stride(key + Vector2i.RIGHT)) if b.x == tile_end.x else CHUNK
	var bottom := mini(native, _stride(key + Vector2i.DOWN)) if c.y == tile_end.y else CHUNK
	var left := mini(native, _stride(key + Vector2i.LEFT)) if origin.x == tile_origin.x else CHUNK
	if top == CHUNK and right == CHUNK and bottom == CHUNK and left == CHUNK:
		var ia := _vertex(origin)
		var ib := _vertex(b)
		var ic := _vertex(c)
		var id := _vertex(d)
		indices.append_array([ia, ib, ic, ib, id, ic])
		return
	var ring := PackedInt32Array()
	for offset in range(0, CHUNK, top): ring.append(_vertex(origin + Vector2i(offset, 0)))
	for offset in range(0, CHUNK, right): ring.append(_vertex(b + Vector2i(0, offset)))
	for offset in range(0, CHUNK, bottom): ring.append(_vertex(d - Vector2i(offset, 0)))
	for offset in range(0, CHUNK, left): ring.append(_vertex(c - Vector2i(0, offset)))
	var middle := _vertex(origin + Vector2i.ONE * (CHUNK / 2))
	for i in ring.size(): indices.append_array([middle, ring[i], ring[(i + 1) % ring.size()]])

func _cell(key: Vector2i, minimum_step: int = 3) -> void:
	var native_step := _stride(key)
	var step := native_step if detailed_channels.has(key) else maxi(native_step, minimum_step)
	var top := mini(native_step, _stride(key + Vector2i.UP))
	var right := mini(native_step, _stride(key + Vector2i.RIGHT))
	var bottom := mini(native_step, _stride(key + Vector2i.DOWN))
	var left := mini(native_step, _stride(key + Vector2i.LEFT))
	var origin := key * CHUNK
	for z in range(0, CHUNK, step):
		for x in range(0, CHUNK, step):
			var a := origin + Vector2i(x, z)
			var b := a + Vector2i(step, 0)
			var c := a + Vector2i(0, step)
			var d := a + Vector2i(step, step)
			var t := top if z == 0 else step
			var r := right if x + step == CHUNK else step
			var btm := bottom if z + step == CHUNK else step
			var l := left if x == 0 else step
			if t == step and r == step and btm == step and l == step:
				var ia := _vertex(a)
				var ib := _vertex(b)
				var ic := _vertex(c)
				var id := _vertex(d)
				indices.append_array([ia, ib, ic, ib, id, ic])
				continue

			var ring := PackedInt32Array()
			for offset in range(0, step, t): ring.append(_vertex(a + Vector2i(offset, 0)))
			for offset in range(0, step, r): ring.append(_vertex(b + Vector2i(0, offset)))
			for offset in range(0, step, btm): ring.append(_vertex(d - Vector2i(offset, 0)))
			for offset in range(0, step, l): ring.append(_vertex(c - Vector2i(0, offset)))
			var middle := _vertex(a + Vector2i.ONE * (step / 2))
			for i in ring.size(): indices.append_array([middle, ring[i], ring[(i + 1) % ring.size()]])
