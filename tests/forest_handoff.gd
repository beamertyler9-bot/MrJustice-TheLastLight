extends SceneTree

const World = preload("res://scripts/world.gd")
const State = preload("res://scripts/state.gd")
const Atlas = preload("res://scripts/atlas_scenery.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var state := State.new()
	state.expanded_world = true
	var world := World.new()
	world.setup(state)
	world.set_process(false)
	root.add_child(world)
	var scene := Atlas.new()
	scene.world = world
	scene.atlas = world.atlas
	world.add_child(scene)
	world.atlas_scenery = scene
	scene._distant_terrain()
	scene._distant_forests()
	scene.set_process(false)
	expect(scene._forest_instances.size() > 7000, "distant trees retain their saved identities")

	var first := Vector2(345, 1265)
	world.stream_at(seat(world, first), true)
	scene._update_forest_visibility()
	expect(not scene._forest_hidden.is_empty(), "walking activates nearby detailed trees")
	if scene._forest_hidden.is_empty():
		world.free()
		quit(1)
		return
	var id: String = scene._forest_hidden.keys()[0]
	var tree: Node3D
	var tree_chunk: Node3D
	for chunk in world.chunks.values():
		var records: Dictionary = chunk.get_meta("detailed_forest", {})
		if not records.has(id): continue
		tree = records[id].get_ref()
		tree_chunk = chunk
		break
	expect(is_instance_valid(tree), "owned proxy has a live tree on the terrain")
	if is_instance_valid(tree):
		var proxy: Dictionary = scene._forest_instances[id]
		var proxy_origin: Vector3 = proxy.batch.to_global(proxy.frame.origin)
		expect(proxy_origin.distance_to(tree.global_position) < 0.04, "tree does not jump between detailed model and distant proxy")
		expect(proxy.hidden, "the live detailed tree owns its position")
		tree_chunk.set_meta("chunk_detail_level", 1)
		scene._update_forest_visibility()
		expect(not proxy.hidden, "medium distance restores the same tree")
		tree_chunk.set_meta("chunk_detail_level", 0)
		scene._update_forest_visibility()
		expect(proxy.hidden, "returning closer restores the detailed tree")
		state.taken[id] = true
		scene.retire_tree(id)
		world.stream_at(seat(world, Vector2(790, 1670)), true)
		scene._update_forest_visibility()
		expect(proxy.hidden, "a harvested tree stays gone beyond the detailed terrain ring")
	print("FOREST_HANDOFF_QA proxies=", scene._forest_instances.size(), " failures=", failures)
	world.free()
	quit(1 if failures else 0)

func seat(world, p: Vector2) -> Vector3:
	return Vector3(p.x, world.surface_height_at(p.x, p.y) + 1.2, p.y)

func expect(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)
