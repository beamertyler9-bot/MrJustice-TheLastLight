extends RefCounted

const B = preload("res://scripts/build.gd")
const Locations = preload("res://scripts/locations.gd")
const Palettes = preload("res://scripts/settlement_palettes.gd")
const BRIDGE_GATE := Vector2(-82.2973, 36)
const BRIDGE_WEST := Vector2(-111, 36)
const BRIDGE_EAST := Vector2(-72, 36)
const BRIDGE_WIDTH := 6.2
const TERRACE := Rect2(48, 154, 39, 23)
const CLIMB := [Vector2(54, 132), Vector2(47, 135), Vector2(42, 142),
	Vector2(44, 148), Vector2(51, 152), Vector2(57, 153), Vector2(67, 154)]

static func reserved(p: Vector2, padding: float) -> bool:
	if TERRACE.grow(padding + 1).has_point(p):
		return true
	if Rect2(-111, 32, 39, 8).grow(padding).has_point(p):
		return true
	if Rect2(-122, 39, 17, 18).grow(padding).has_point(p):
		return true
	for i in range(CLIMB.size() - 1):
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, CLIMB[i], CLIMB[i + 1])) < 2.5 + padding:
			return true
	return false

static func grade(world, center: Vector2, p: Vector2) -> float:
	return world.surface_height_at(center.x + p.x, center.y + p.y)

static func point(p: Vector2, height: float) -> Vector3:
	return Vector3(p.x, height, p.y)

static func build(world, parent: Node3D, center: Vector2, stone: Material, trim: Material, wood: Material) -> void:
	build_bridge(world, parent, center, stone, trim)
	build_landing(world, parent, center, stone, wood)
	build_keep(world, parent, center, stone, trim, wood)

static func build_bridge(world, parent: Node3D, center: Vector2, stone: Material, trim: Material) -> void:
	var bridge := Node3D.new()
	bridge.name = "TradeBridge"
	parent.add_child(bridge)
	var west := grade(world, center, BRIDGE_WEST)
	var east := grade(world, center, BRIDGE_EAST)
	var crest := maxf(west, east) + 1.42
	bridge.set_meta("deck_height", crest)
	var profile := [point(BRIDGE_WEST, west + 0.07), Vector3(-97, crest, 36),
		Vector3(-79, crest, 36), point(BRIDGE_EAST, east + 0.07)]
	for i in range(profile.size() - 1):
		var a: Vector3 = profile[i]
		var b: Vector3 = profile[i + 1]
		deck_span(bridge, a, b, BRIDGE_WIDTH, trim)
		for side in [-1, 1]:
			var offset := Vector3(0, 0.47, side * (BRIDGE_WIDTH * 0.5 - 0.23))
			deck_span(bridge, a + offset, b + offset, 0.46, stone, 0.49)

	for i in 14:
		var x := -97.0 + (i + 0.5) * (18.0 / 14.0)
		var radius := 7.8
		var arch := 34.85 + 3.75 * sqrt(maxf(0.0, 1.0 - pow((x + 88.0) / radius, 2)))
		var lower := minf(arch, crest - 0.38)
		B.box(bridge, Vector3(x, (crest + lower) * 0.5 - 0.07, 36),
			Vector3(18.0 / 14.0 + 0.016, crest - lower + 0.05, BRIDGE_WIDTH - 0.12), stone)
	for side in [-1, 1]:
		for i in 12:
			var angle := PI * (i + 0.5) / 12.0
			var x := -88.0 + 7.8 * cos(angle)
			var y := 34.85 + 3.75 * sin(angle)
			var block := B.box(bridge, Vector3(x, y + 0.2, 36 + side * 3.07), Vector3(1.02, 0.48, 0.24), trim)
			block.rotation.z = atan2(3.75 * cos(angle), -7.8 * sin(angle))
		Locations.lantern(bridge, Vector3(-100, lerpf(west, crest, 11.0 / 14.0) + 0.03, 36 + side * 2.32))
	B.merge_colored(bridge)
	B.batch_static(bridge)

static func deck_span(parent: Node3D, a: Vector3, b: Vector3, width: float, material: Material, depth: float = 0.24) -> void:
	var segment := Node3D.new()
	var along := (b - a).normalized()
	var right := Vector3.UP.cross(along).normalized()
	var up := along.cross(right)
	segment.basis = Basis(right, up, along)
	segment.position = (a + b) * 0.5
	parent.add_child(segment)
	B.box(segment, Vector3.DOWN * depth * 0.5, Vector3(width, depth, a.distance_to(b) + 0.08), material, true)

static func build_landing(world, parent: Node3D, center: Vector2, stone: Material, wood: Material) -> void:
	var landing := Node3D.new()
	landing.name = "WestTradeLanding"
	parent.add_child(landing)
	var roof := B.world_surface("timber", Palettes.roof_for(10))
	var overhaul = load("res://scripts/world_overhaul.gd")
	for x in [-118.0, -110.0]:
		var p := Vector2(x, 48)
		var base := grade(world, center, p) + 0.46
		var floor_at := point(p, base)
		B.box(landing, floor_at - Vector3.UP * 0.43, Vector3(6.6, 0.86, 5.4), stone, true)
		B.box(landing, floor_at + Vector3(0, 1.35, 2.25), Vector3(6.2, 2.7, 0.24), wood, true)
		for side in [-1, 1]:
			B.box(landing, floor_at + Vector3(side * 2.87, 1.5, -2), Vector3(0.23, 3.0, 0.23), wood, true)
			var panel := B.box(landing, floor_at + Vector3(0, 3.08, side * 1.43), Vector3(7.0, 0.21, 3.25), roof)
			panel.rotation.x = side * -0.27
		overhaul.fit(landing, "qprop_farmcrate_apple", floor_at + Vector3(-1.4, 0, 0.8), Vector3(1.1, 0.55, 0.9))
		overhaul.fit(landing, "qprop_farmcrate_carrot", floor_at + Vector3(0.4, 0, 1.35), Vector3(1.2, 0.6, 1.0))
	var sign_at := Vector2(-114, 40)
	Locations.signboard(landing, point(sign_at, grade(world, center, sign_at) + 2.0),
		"TRADE LANDING", PI, 3.1, "crossroads")
	B.merge_colored(landing)
	B.batch_static(landing)

static func build_keep(world, parent: Node3D, center: Vector2, stone: Material, trim: Material, wood: Material) -> void:
	var keep := Node3D.new()
	keep.name = "CrownCitadel"
	parent.add_child(keep)
	var base := -INF
	for x in range(49, 87, 3):
		for z in range(154, 177, 3):
			base = maxf(base, grade(world, center, Vector2(x, z)))
	base += 0.26
	keep.set_meta("terrace_height", base)
	var apron := point(TERRACE.get_center(), base)
	B.box(keep, apron - Vector3.UP * 3.4, Vector3(TERRACE.size.x, 6.8, TERRACE.size.y), stone, true)
	B.box(keep, apron - Vector3.UP * 0.13, Vector3(TERRACE.size.x + 0.3, 0.26, TERRACE.size.y + 0.25), trim, true)
	build_steps(world, keep, center, base, stone, trim)
	var slate := B.world_surface("stone", Palettes.roof_for(10))
	var wall := B.world_surface("stone", "#b1a08b")
	var amber := B.mat("#e5b36a", 0.0, 0.28)
	var block_at := point(Vector2(67, 168.3), base)
	B.box(keep, block_at + Vector3.UP * 5.5, Vector3(20, 11, 12.5), wall, true)
	B.box(keep, block_at + Vector3.UP * 10.7, Vector3(20.7, 0.55, 13.1), trim)
	var roof_shell := PrismMesh.new()
	var roof := B.mesh(keep, roof_shell, slate, block_at + Vector3.UP * 13.51)
	roof.rotation.y = PI * 0.5
	roof_shell.size = Vector3(9.2, 5.4, 16.4)
	B.box(keep, block_at + Vector3(0, 16.21, 0), Vector3(16.65, 0.16, 0.19), trim)
	for side in [-1, 1]:
		for x in [-7.8, -2.6, 2.6, 7.8]:
			B.box(keep, block_at + Vector3(x, 3.34, side * 6.27), Vector3(0.88, 6.68, 0.78), trim)
			B.box(keep, block_at + Vector3(x, 0.52, side * 6.37), Vector3(1.22, 1.04, 1.1), stone)
	for x in range(-9, 10, 3):
		for side in [-1, 1]:
			B.box(keep, block_at + Vector3(x, 11.38, side * 6.14), Vector3(1.34, 1.26, 0.84), stone)
	for x in [-5, 0, 5]:
		B.box(keep, block_at + Vector3(x, 6.7, -6.28), Vector3(0.66, 2.04, 0.14), amber)
	B.box(keep, block_at + Vector3(0, 1.8, -6.29), Vector3(3.2, 3.6, 0.18), wood)
	for entry in [Vector3(55, 12.3, 161), Vector3(80, 16.7, 161), Vector3(55, 10.5, 172), Vector3(80, 11.8, 172)]:
		var tower := Vector3(entry.x, base, entry.z)
		var height: float = entry.y
		B.cyl(keep, tower + Vector3.UP * height * 0.5, 3.02, height, wall, true)
		B.cyl(keep, tower + Vector3.UP * (height - 0.35), 3.24, 0.59, trim)
		B.cyl(keep, tower + Vector3.UP * (height + 2.82), 3.49, 5.65, slate, false, 0.13)
		B.box(keep, tower + Vector3(0, height - 3.8, -3.02), Vector3(0.5, 1.63, 0.16), amber)
		B.cyl(keep, tower + Vector3.UP * (height + 6.5), 0.064, 2.2, wood)
		B.box(keep, tower + Vector3(0.76, height + 7.13, 0), Vector3(1.5, 0.65, 0.055), B.mat("#a75246"))
	for side in [-1, 1]:
		Locations.lantern(keep, Vector3(67 + side * 3.8, base, 157.3))
		B.box(keep, Vector3(67 + side * 3.45, base + 1.84, 155.6), Vector3(1.37, 3.68, 1.55), wall, true)
	B.box(keep, Vector3(67, base + 3.58, 155.6), Vector3(8.35, 0.72, 1.51), trim, true)
	Locations.signboard(keep, Vector3(67, base + 3.62, 154.77), "CROWN CITADEL", PI, 3.7, "crossroads")
	B.merge_colored(keep)
	B.batch_static(keep)

static func build_steps(world, keep: Node3D, center: Vector2, base: float, stone: Material, trim: Material) -> void:
	var steps := Node3D.new()
	steps.name = "OrchardSwitchback"
	keep.add_child(steps)
	var samples: Array[Vector3] = []
	for i in range(CLIMB.size() - 1):
		var a: Vector2 = CLIMB[i]
		var b: Vector2 = CLIMB[i + 1]
		var count := ceili(a.distance_to(b) / 1.35)
		for j in count:
			var p := a.lerp(b, float(j) / count)
			var h := grade(world, center, p)
			for offset in [Vector2(1.4, 0), Vector2(-1.4, 0), Vector2(0, 1.4), Vector2(0, -1.4)]:
				h = maxf(h, grade(world, center, p + offset))
			var rise := clampf(p.distance_to(CLIMB[0]) / 3.0, 0.0, 1.0)
			samples.append(point(p, lerpf(grade(world, center, p) + 0.04, h + 0.14, rise)))
	samples.append(point(CLIMB[-1], base))
	for i in range(samples.size() - 1):
		var a := samples[i]
		var b := samples[i + 1]
		var start := Vector2(a.x, a.z)
		var end := Vector2(b.x, b.z)
		var edge := (end - start).normalized().orthogonal() * 1.68
		var depth := 0.6
		for side in [-1, 1]:
			depth = maxf(depth, a.y - grade(world, center, start + edge * side) + 0.3)
			depth = maxf(depth, b.y - grade(world, center, end + edge * side) + 0.3)
		deck_span(steps, a, b, 3.35, stone, depth)
		var yaw := atan2(b.x - a.x, b.z - a.z)
		var count := maxi(1, ceili(absf(b.y - a.y) / 0.19))
		for j in count:
			var tread := a.lerp(b, (j + 0.5) / count)
			var block := B.box(steps, tread - Vector3.UP * 0.105,
				Vector3(3.4, 0.24, Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) / count + 0.06), trim)
			block.rotation.y = yaw
