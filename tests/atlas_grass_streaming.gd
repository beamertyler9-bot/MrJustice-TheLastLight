extends SceneTree

const World = preload("res://scripts/world.gd")
const State = preload("res://scripts/state.gd")
const Fixed = preload("res://scripts/fixed_world.gd")
const Grass = preload("res://scripts/atlas_grass.gd")
const Water = preload("res://scripts/water_profile.gd")
const Road = preload("res://scripts/road_surface.gd")
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := World.new()
	var state := State.new()
	state.expanded_world = true
	state.settings.quality = 1
	world.setup(state)
	world.set_process(false)
	root.add_child(world)
	var start := Vector2(1518, 561)
	var shore := Vector3(start.x, world.height_at(start.x, start.y), start.y)
	world.stream_at(shore)
	var steps := 0
	while world.has_stream_work() and steps < 16000:
		world.stream_step()
		steps += 1
	check(not world.has_stream_work(), "grass and scenery complete within the fixture budget")
	var chunk: Node3D = world.chunks.get(world.center, null)
	check(is_instance_valid(chunk), "terrain is present at Meadow Trade Road")
	if not is_instance_valid(chunk):
		world.free()
		quit(1)
		return
	var batch := chunk.get_node_or_null("AtlasGrass") as MultiMeshInstance3D
	check(batch != null, "grass batch exists on the green banks")
	if batch != null:
		check(batch.multimesh.instance_count >= 500, "healthy landscape has dense coverage")
		check(batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "grass avoids a shadow draw")
		Grass.update(chunk, shore, 1)
		var near_mesh := batch.multimesh.mesh
		var near := batch.multimesh.visible_instance_count
		Grass.update(chunk, shore + Vector3.UP * 68.0, 1)
		check(near_mesh != batch.multimesh.mesh and batch.multimesh.visible_instance_count < near, "middle distance draws fewer blades and instances")
		Grass.update(chunk, shore + Vector3.UP * 145.0, 1)
		check(not batch.visible, "grass geometry retires at distance")
	var job := Grass.start(world, world.center, chunk)
	while not Grass.step(world, job): pass
	var vertices: PackedFloat32Array = job.buffer
	var basis := Vector2(chunk.position.x, chunk.position.z)
	var bins := {}
	for i in range(0, vertices.size(), 16):
		var point := basis + Vector2(vertices[i + 3], vertices[i + 11])
		var height := vertices[i + 7]
		bins[Vector2i(((point - basis) / 6.0).floor())] = true
		var water := Water.sample(point)
		check(not Road.on_road(point), "grass does not grow on the road center")
		check(water.is_empty() or height >= float(water.height) + 0.09, "grass stays above the water surface")
		check(absf(world.surface_height_at(point.x, point.y) - height - 0.032) < 0.002, "grass roots follow terrain")
	check(bins.size() >= 46, "verified clumps cover most of the green terrain grid")
	var error := 0.0
	for origin in [Vector2i(1518, 561), Vector2i(3096, 1995), Vector2i(4731, 441), Vector2i(7002, 1800)]:
		for z in range(-9, 10):
			for x in range(-9, 10):
				var slot: Vector2i = origin / 3 + Vector2i(x, z)
				error = maxf(error, absf(Fixed.stream_height(slot) - Fixed.height_at(Vector2(slot) * 3.0)))
	check(error < 0.00025, "cached heights agree with the road and terrain profile")
	print("ATLAS_GRASS_QA clumps=", vertices.size() / 16, " covered_cells=", bins.size(), " maximum_height_error=", error, " failures=", errors)
	world.free()
	quit(1 if errors else 0)

func check(ok: bool, message: String) -> void:
	if ok: return
	errors += 1
	if errors <= 12: push_error(message)
