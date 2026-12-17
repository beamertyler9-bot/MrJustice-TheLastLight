extends SceneTree

const Fixed = preload("res://scripts/fixed_world.gd")
const World = preload("res://scripts/world.gd")
const State = preload("res://scripts/state.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, message: String) -> void:
	if condition: return
	failures += 1
	push_error(message)

func run() -> void:
	var backdrop := load("res://assets/world/backdrop/current-terrain.res") as Resource
	var domain: Rect2i = backdrop.get_meta("domain")
	var tiles: Array = backdrop.get_meta("tiles")
	var origins: PackedVector2Array = backdrop.get_meta("origins")
	var strides: PackedByteArray = backdrop.get_meta("strides")
	var cells_per_tile := 8
	var tile_columns := ceili(float(domain.size.x) / cells_per_tile)
	for id in Fixed.settlement_terrain_bounds():
		var bounds: Rect2 = Fixed.settlement_terrain_bounds()[id]
		var p := (bounds.get_center() / 3.0).round() * 3.0
		var key := Vector2i((p / 48.0).floor()) - domain.position
		var tile := (key.y / cells_per_tile) * tile_columns + key.x / cells_per_tile
		var local := p - origins[tile]
		expect(strides[key.y * domain.size.x + key.x] == 3, id + " must use the current settlement grade on the horizon")
		var vertices: PackedVector3Array = tiles[tile].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var height := Fixed.height_at(p)
		expect(vertices.has(Vector3(local.x, height, local.y)), id + " backdrop height must equal the current surface")
		var mesh: ArrayMesh = tiles[tile]
		expect(mesh.get_surface_count() == 1, id + " should have one terrain surface per tile")

	var data := State.new()
	data.expanded_world = true
	var world := World.new()
	world.setup(data)
	world.set_process(false)
	root.add_child(world)
	for point in [Vector2(-48.1, 47.9), Vector2(7000, 1800), Vector2(-48.1, 47.9)]:
		var height := Fixed.height_at(point)
		world.stream_at(Vector3(point.x, height, point.y))
		var steps := 0
		while not world.arrival_ground_ready() and steps < 256:
			world.stream_step(true)
			steps += 1
		expect(world.arrival_ground_ready(), "arrival terrain did not complete at %s" % point)
		for x in range(world.center.x - 1, world.center.x + 2):
			for z in range(world.center.y - 1, world.center.y + 2):
				var chunk: Node3D = world.chunks.get(Vector2i(x, z))
				expect(chunk != null and chunk.has_node("TerrainCollider"), "missing ground collider at %s" % Vector2i(x, z))
		expect(world.dressing_job.is_empty(), "arrival did decoration work before publishing terrain")
		var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, height + 10, point.y), Vector3(point.x, height - 10, point.y))
		await physics_frame
		var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
		expect(not hit.is_empty() and absf(hit.position.y - world.surface_height_at(point.x, point.y)) < 0.001, "ground collision disagrees with the visible height at %s" % point)
	world.queue_free()
	if failures == 0: print("TERRAIN_STREAMING_PASS")
	quit(0 if failures == 0 else 1)
