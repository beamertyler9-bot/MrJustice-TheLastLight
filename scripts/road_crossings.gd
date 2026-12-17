extends RefCounted

const B = preload("res://scripts/build.gd")
const Water = preload("res://scripts/water_profile.gd")
const Layout = preload("res://scripts/bridge_road_layout.gd")
const ROAD_WIDTH := 5.6
const DECK_DEPTH := 0.28

static func survey(_roads: Array) -> Array:
	var crossings: Array = []
	var designs := Layout.layouts()
	for name in designs:
		var design: Dictionary = designs[name]
		var points: PackedVector2Array = design.points
		var i: int = design.deck_index
		crossings.append({"name": name, "center": design.center, "start": points[i], "finish": points[i + 1],
			"land_a": points[i - 1], "land_b": points[i + 2], "width": ROAD_WIDTH})
	return crossings

static func _bank(center: Vector2, out: Vector2, width: float) -> Vector2:
	var side := out.orthogonal() * width * 0.5
	var dry := 0
	for step in range(1, 81):
		var at := center + out * (step * 0.5)
		if Water.sample(at - side).is_empty() and Water.sample(at).is_empty() and Water.sample(at + side).is_empty():
			dry += 1
			if dry == 3: return at
		else:
			dry = 0
	return Vector2.INF

static func build(parent: Node3D, world, crossing: Dictionary) -> void:
	var start: Vector2 = crossing.start
	var finish: Vector2 = crossing.finish
	var width: float = crossing.width
	var length := start.distance_to(finish)
	var axis := (finish - start).normalized()
	var height := -INF
	for step in range(ceili(length) + 1):
		var at := start.lerp(finish, float(step) / ceili(length))
		for column in [-0.5, 0.0, 0.5]:
			var p: Vector2 = at + axis.orthogonal() * width * column
			var water := Water.sample(p)
			height = maxf(height, world.surface_height_at(p.x, p.y) + 0.16)
			if not water.is_empty(): height = maxf(height, float(water.height) + 0.95)
	var shore_a: Vector2 = crossing.land_a
	var shore_b: Vector2 = crossing.land_b
	var lower_bank := minf(world.surface_height_at(shore_a.x, shore_a.y), world.surface_height_at(shore_b.x, shore_b.y))
	height = maxf(height, lower_bank - 0.48)

	var root := Node3D.new()
	root.name = "RoadBridge"
	parent.add_child(root)
	root.set_meta("road_name", crossing.name)
	root.set_meta("channel_center", crossing.center)
	var mid := start.lerp(finish, 0.5)
	root.position = Vector3(mid.x, height, mid.y)
	root.rotation.y = atan2(axis.x, axis.y)
	var timber := B.world_surface("timber", "#8f704d")
	var beam := B.world_surface("timber", "#67513a")
	var stone := B.world_surface("stone", "#82796c")
	B.box(root, Vector3(0, -DECK_DEPTH * 0.5, 0), Vector3(width, DECK_DEPTH, length), timber, true).name = "BridgeTread"
	for side in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 - 0.13)
		B.box(root, Vector3(x, -0.37, 0), Vector3(0.27, 0.28, length), beam)
		B.box(root, Vector3(x, 0.86, 0), Vector3(0.16, 0.16, length), beam, true)
		var count := ceili(length / 2.7)
		for post in range(count + 1):
			var z := (float(post) / count - 0.5) * (length - 0.35)
			B.box(root, Vector3(x, 0.44, z), Vector3(0.19, 0.95, 0.19), beam, true)
			if length > 20.0 and post < count:
				var run := (length - 0.35) / count
				var brace := B.box(root, Vector3(x, 0.34, z + run * 0.5), Vector3(0.13, 0.13, Vector2(run, 0.8).length()), beam)
				brace.rotation.x = atan2(0.8, run) * (1.0 if post % 2 == 0 else -1.0)

	var landings := PackedVector3Array()
	for side in [-1.0, 1.0]:
		var endpoint := start if side < 0 else finish
		var support: float = world.surface_height_at(endpoint.x, endpoint.y)
		var footing := maxf(0.38, height - support + 0.35)
		B.box(root, Vector3(0, -footing * 0.5 - 0.12, side * (length * 0.5 + 0.45)), Vector3(width + 0.12, footing, 0.88), stone, true)
		var shore := shore_a if side < 0 else shore_b
		var land := Vector3(shore.x, world.surface_height_at(shore.x, shore.y), shore.y)
		landings.append(land)
		build_approach(root, world, land, Vector3(endpoint.x, height, endpoint.y), world.ground_mat, width)
	root.set_meta("deck_stations", PackedVector3Array([landings[0], Vector3(start.x, height, start.y), Vector3(finish.x, height, finish.y), landings[1]]))
	B.merge_colored(root)
	B.batch_static(root)

static func build_approach(root: Node3D, world, land: Vector3, deck: Vector3, material: Material, width: float = ROAD_WIDTH + 0.19) -> void:


	var along := Vector2(deck.x - land.x, deck.z - land.z)
	var across := along.normalized().orthogonal()
	var rows := maxi(2, ceili(along.length() / 1.0))
	var grid := PackedVector3Array()
	var painted_ground: bool = material == world.ground_mat
	var div := 12
	for row in range(rows + 1):
		var t := float(row) / rows
		var at := land.lerp(deck, t)
		for column in range(div + 1):
			var xz := Vector2(at.x, at.z) + across * (float(column) / div - 0.5) * width
			var terrain: float = world.surface_height_at(xz.x, xz.y)
			var level := lerpf(terrain + 0.006, at.y, smoothstep(0.0, 0.94, t))
			if row > 0 and row < rows:
				var liquid := Water.liquid_at(xz)
				if not liquid.is_empty(): level = maxf(level, float(liquid.height) + 0.3)
			grid.append(root.to_local(Vector3(xz.x, level, xz.y)))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows:
		for column in div:
			var i := row * (div + 1) + column
			var a := grid[i]
			var b := grid[i + 1]
			var c := grid[i + div + 1]
			var d := grid[i + div + 2]
			for triangle in [[a, b, c], [b, d, c]]:
				if (triangle[1] - triangle[0]).cross(triangle[2] - triangle[0]).y > 0: triangle.reverse()
				for v in triangle:
					if painted_ground:
						var p: Vector3 = root.to_global(v)
						surface.set_color(world.ground_color_at(p.x, p.z, p.y, Vector3.UP))
					surface.set_uv(Vector2(v.x, v.z))
					surface.add_vertex(v)
	surface.generate_normals()
	var mesh := surface.commit()
	var visual := B.mesh(root, mesh, material)
	visual.name = "GroundedBridgeApproach"
	var shape := mesh.create_trimesh_shape()
	B.solid(root, Vector3.ZERO, shape).name = "GroundedBridgeApproachCollider"
