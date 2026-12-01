extends RefCounted

const WATER = preload("res://scripts/water_profile.gd")
const FIXED = preload("res://scripts/fixed_world.gd")
const ROAD = preload("res://scripts/road_surface.gd")
const REGION = preload("res://scripts/regional_ground.gd")
const SITES = preload("res://scripts/region_sites.gd")
const REACH := [70.0, 105.0, 135.0]
const DRAW_NEAR := [0.5, 0.79, 1.0]
const DRAW_MID := [0.16, 0.25, 0.33]
const GRASSY := [9, 10, 11, 14, 15]
static var _near_mesh: ArrayMesh
static var _mid_mesh: ArrayMesh
static var _materials: Array[ShaderMaterial] = []

static func wanted(world, chunk: Node3D, position: Vector3) -> bool:
	var center := chunk.position + Vector3(24.0, 0.0, 24.0)
	var terrain := chunk.get_node("TerrainSurface") as MeshInstance3D
	var bounds := terrain.mesh.get_aabb()
	center.y = clampf(position.y, bounds.position.y, bounds.end.y)
	var reach: float = REACH[clampi(int(world.state.settings.quality), 0, 2)] + 28.0
	return position.distance_squared_to(center) <= reach * reach

static func start(world, key: Vector2i, chunk: Node3D) -> Dictionary:
	var mask := PackedByteArray()
	mask.resize(256)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	return {"root": chunk, "key": key, "mask": mask, "buffer": PackedFloat32Array(), "cursor": 0,
		"rng": rng, "grid": world.surface_grids[key], "biomes": {}}

static func step(world, job: Dictionary) -> bool:
	const MASK_COUNT := 256
	const TOTAL_COUNT := MASK_COUNT * 5
	var mask: PackedByteArray = job.mask
	var buffer: PackedFloat32Array = job.buffer
	var origin := Vector2(job.key) * 48.0
	var grid: PackedFloat64Array = job.grid
	var rng: RandomNumberGenerator = job.rng
	var stop := mini(TOTAL_COUNT, int(job.cursor) + 32)
	for i in range(job.cursor, stop):
		var cell := i % MASK_COUNT
		var x := cell % 16
		var z := cell / 16
		var corner := z * 17 + x
		var a := grid[corner]
		var b := grid[corner + 1]
		var c := grid[corner + 17]
		var d := grid[corner + 18]
		if i < MASK_COUNT:
			var middle := origin + Vector2(x + 0.5, z + 0.5) * 3.0
			var biome: int = world.biome_at(middle.x, middle.y)
			if biome not in GRASSY or maxf(maxf(a, b), maxf(c, d)) - minf(minf(a, b), minf(c, d)) > 2.4: continue
			if not FIXED.contains(middle) or FIXED.reserved(middle, 1.55) or SITES.reserved(world.atlas, middle, 1.55): continue
			if is_instance_valid(world.scrappers) and world.scrappers.reserved(middle, 1.55): continue
			mask[cell] = biome
			continue
		var biome := int(mask[cell])
		if biome == 0: continue
		var layer := i / MASK_COUNT - 1
		var sub := Vector2(layer % 2, layer / 2)
		var uv := (sub + Vector2(rng.randf_range(0.14, 0.86), rng.randf_range(0.14, 0.86))) * 0.5

		var shift := Vector2((x + z) % 2, (x + z / 2) % 2) * 0.5
		uv = (uv + shift).posmod(1.0)
		var local := (Vector2(x, z) + uv) * 3.0
		var p := origin + local
		if ROAD.on_road(p) or world.camp_ground.grass_blocked(p, 0.22): continue
		var height := a + (b - a) * uv.x + (c - a) * uv.y if uv.x + uv.y <= 1 else d + (c - d) * (1.0 - uv.x) + (b - d) * (1.0 - uv.y)
		if job.root.get_meta("camp_terrain", false): height = world.surface_height_at(p.x, p.y)
		var liquid := WATER.sample(p)
		if not liquid.is_empty() and height < float(liquid.height) + 0.13: continue
		var variation := clampf(0.49 + 0.31 * sin(p.x * 0.17 + p.y * 0.21) + rng.randf_range(-0.19, 0.19), 0.0, 1.0)
		if not job.biomes.has(biome):
			var base := Color(REGION.GRASS[biome - 9])
			var tip := Color(REGION.MEADOW[biome - 9])
			if biome == 9 or biome == 11:
				base = base.lerp(Color("#6f8c34"), 0.65)
				tip = tip.lerp(Color("#a8bc54"), 0.7)
			job.biomes[biome] = [base, tip]
		var palette: Array = job.biomes[biome]
		var tint: Color = palette[0].lerp(palette[1], variation)
		var stretch := rng.randf_range(0.69, 1.3)
		var angle := rng.randf() * TAU
		var cosine := cos(angle) * stretch
		var sine := sin(angle) * stretch
		buffer.append_array(PackedFloat32Array([
			cosine, 0.0, sine, local.x, 0.0, lerpf(0.72, 1.24, variation), 0.0, height - 0.032,
			-sine, 0.0, cosine, local.y, tint.r, tint.g, tint.b, rng.randf()]))
	job.cursor = stop
	job.mask = mask
	job.buffer = buffer
	if stop < TOTAL_COUNT: return false
	_publish(job.root, buffer, world._detail_position, int(world.state.settings.quality))
	return true

static func _publish(chunk: Node3D, buffer: PackedFloat32Array, position: Vector3, quality: int) -> void:
	chunk.set_meta("atlas_grass_ready", true)
	if buffer.is_empty(): return
	_ensure_assets()
	var batch := MultiMeshInstance3D.new()
	batch.name = "AtlasGrass"
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = true
	instances.mesh = _mid_mesh
	instances.instance_count = buffer.size() / 16
	instances.buffer = buffer
	var terrain := chunk.get_node("TerrainSurface") as MeshInstance3D
	instances.custom_aabb = terrain.mesh.get_aabb().grow(1.1)
	batch.multimesh = instances
	chunk.add_child(batch)
	update(chunk, position, quality)

static func update(chunk: Node3D, position: Vector3, quality: int) -> void:
	var batch := chunk.get_node_or_null("AtlasGrass") as MultiMeshInstance3D
	if batch == null: return
	quality = clampi(quality, 0, 2)
	var p := position - chunk.position
	var bounds := batch.multimesh.custom_aabb
	var nearest := p.clamp(bounds.position, bounds.end)
	var distance := p.distance_to(nearest)
	batch.visible = distance < REACH[quality] + 3.0
	if not batch.visible: return
	var near: bool = distance < ([24.0, 38.0, 48.0][quality] + (5.0 if batch.multimesh.mesh == _near_mesh else 0.0))
	var mesh := _near_mesh if near else _mid_mesh
	var count := maxi(1, roundi(batch.multimesh.instance_count * (DRAW_NEAR[quality] if near else DRAW_MID[quality])))
	if batch.multimesh.mesh != mesh: batch.multimesh.mesh = mesh
	if batch.multimesh.visible_instance_count != count: batch.multimesh.visible_instance_count = count
	if batch.material_override != _materials[quality]: batch.material_override = _materials[quality]

static func _ensure_assets() -> void:
	if _near_mesh != null: return
	_near_mesh = _blades(4, true)
	_mid_mesh = _blades(2, false)
	for reach in REACH:
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/atlas_grass.gdshader")
		material.set_shader_parameter("grass_distance", reach)
		_materials.append(material)

static func _blades(count: int, curved: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var forward := Vector3(cos(i * 2.39996), 0.0, sin(i * 2.39996))
		var side := Vector3(-forward.z, 0.0, forward.x)
		var root := forward * (0.09 + i * 0.029)
		var height: float = [0.65, 0.83, 0.49, 0.57][i]
		var wide := 0.057 + i * 0.007
		var mid := root + forward * 0.11 + Vector3.UP * height * 0.56
		var tip := root + forward * (0.26 + i * 0.055) + Vector3.UP * height
		var left := root - side * wide
		var right := root + side * wide
		if curved:
			var mid_left := mid - side * wide * 0.59
			var mid_right := mid + side * wide * 0.59
			_triangle(surface, [left, right, mid_left], [0.0, 0.0, 0.56])
			_triangle(surface, [right, mid_right, mid_left], [0.0, 0.56, 0.56])
			_triangle(surface, [mid_left, mid_right, tip], [0.56, 0.56, 1.0])
		else:
			_triangle(surface, [left, right, tip], [0.0, 0.0, 1.0])
	surface.generate_normals()
	return surface.commit()

static func _triangle(surface: SurfaceTool, points: Array, heights: Array) -> void:
	for i in 3:
		surface.set_uv(Vector2(0.0, heights[i]))
		surface.add_vertex(points[i])
