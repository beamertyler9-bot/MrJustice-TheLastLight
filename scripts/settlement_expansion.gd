extends RefCounted

const B = preload("res://scripts/build.gd")
const Wall = preload("res://scripts/sunspire_wall.gd")
const Palettes = preload("res://scripts/settlement_palettes.gd")
const Occupancy = preload("res://scripts/world_occupancy.gd")
const LEGACY_DISTRICTS := {"bellcrown": 6, "alderhaven": 6, "ironbell": 3}
const WARDS := {
	"bellcrown": ["Timbermarket", "Bellward", "Cedarhomes"],
	"alderhaven": ["Harborward", "Crescent Market", "Orchard Terrace"],
	"ironbell": ["Caravan Exchange", "Windmill Green", "Forge Quarter"]
}

static var layouts := {}

static func point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])

static func layout(id: String) -> Dictionary:
	if not LEGACY_DISTRICTS.has(id): return {}
	if layouts.has(id): return layouts[id]
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/%s_expansion.json" % id))
	var roads: Array = []
	var places: Array = []
	var plots: Array = []
	var sectors := {}
	var districts: Array = []
	var reserve := {}
	for row in raw.roads:
		var a := point(row[0])
		var b := point(row[1])
		var width := float(row[2])
		roads.append({"a": a, "b": b, "width": width, "owner": -1, "kind": "lane", "expansion": true})
		_register(reserve, Rect2(a, Vector2.ZERO).expand(b).grow(width * 0.5 + 4), {"a": a, "b": b, "width": width})
	for row in raw.places:
		var center := point(row.p)
		var size := point(row.size)
		places.append({"p": center, "size": size, "kind": row.kind, "title": row.title})
		var bounds := Rect2(center - size * 0.5, size)
		_register(reserve, bounds, {"bounds": bounds})
	for row in raw.plots:
		var center := point(row.p)
		var frontage := point(row.approach)
		var size := point(row.footprint)
		var sector: Dictionary = sectors.get_or_add(row.sector, {
			"index": int(LEGACY_DISTRICTS[id]) + sectors.size(), "name": WARDS[id][int(row.ward)], "p": Vector2.ZERO, "count": 0})
		sector.p += center
		sector.count += 1
		plots.append({"p": center, "footprint": size, "approach": frontage, "w": float(row.w), "d": float(row.d),
			"heading": float(row.heading), "district": sector.index, "title": row.title, "purpose": row.purpose,
			"shop": row.shop, "rotated_footprint": true, "expansion": true})
		var bounds := Rect2(center - size * 0.5, size).expand(frontage).grow(1)
		_register(reserve, bounds, {"bounds": bounds})
	for sector in sectors.values():
		districts.append({"index": sector.index, "name": sector.name, "p": sector.p / sector.count})
	var boundary := PackedVector2Array()
	for row in raw.boundary: boundary.append(point(row))
	if id != "ironbell":
		for i in boundary.size():
			var a := boundary[i]
			var b := boundary[(i + 1) % boundary.size()]
			_register(reserve, Rect2(a, Vector2.ZERO).expand(b).grow(4), {"a": a, "b": b, "width": 2.0})
	var gates := PackedVector2Array()
	for row in raw.gates: gates.append(point(row))
	var result := {"plots": plots, "roads": roads, "boundary": boundary, "gates": gates, "places": places,
		"districts": districts, "population": int(raw.population), "reserve": reserve}
	layouts[id] = result
	return result

static func append_to(id: String, plots: Array, streets: Array) -> void:
	var expansion := layout(id)
	for row in expansion.plots:
		var plot: Dictionary = row.duplicate()
		plot.index = plots.size()
		plots.append(plot)
	streets.append_array(expansion.roads)

static func _register(index: Dictionary, bounds: Rect2, record: Dictionary) -> void:
	var first := Vector2i((bounds.position / 32.0).floor())
	var last := Vector2i((bounds.end / 32.0).floor())
	for z in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			index.get_or_add(Vector2i(x, z), []).append(record)

static func reserved(id: String, p: Vector2, pad: float) -> bool:
	var cells: Dictionary = layout(id).reserve
	var first := Vector2i(((p - Vector2.ONE * pad) / 32.0).floor())
	var last := Vector2i(((p + Vector2.ONE * pad) / 32.0).floor())
	for z in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for record in cells.get(Vector2i(x, z), []):
				if record.has("bounds"):
					if record.bounds.grow(pad).has_point(p): return true
				elif p.distance_to(Geometry2D.get_closest_point_to_segment(p, record.a, record.b)) < record.width * 0.5 + pad + 1:
					return true
	return false

static func seat(world, center: Vector2, p: Vector2) -> Vector3:
	return Vector3(p.x, world.surface_height_at(center.x + p.x, center.y + p.y), p.y)

static func perimeter(world, parent: Node3D, site: Dictionary, special_gates := PackedVector2Array()) -> void:
	var data := layout(site.id)
	var stone := B.mat("#9c9b88" if site.region == 9 else "#a09084")
	var trim := B.mat("#c3bda0" if site.region == 9 else "#cbb79e")
	var gates: PackedVector2Array = data.gates.duplicate()
	var named := gates.size()
	gates.append_array(special_gates)
	var rim := Node3D.new()
	rim.name = "CapitalPerimeter"
	parent.add_child(rim)
	for i in data.boundary.size():
		var a: Vector2 = data.boundary[i]
		var b: Vector2 = data.boundary[(i + 1) % data.boundary.size()]
		var along := (b - a).normalized()
		var length := a.distance_to(b)
		var openings := {}
		for gate in gates.size():
			var p := gates[gate]
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) > 0.05: continue
			openings[(p - a).dot(along)] = gate
		var marks := openings.keys()
		marks.sort()
		var cursor := 0.0
		var wall := Node3D.new()
		wall.name = "Curtain_%02d" % i
		rim.add_child(wall)
		for distance: float in marks:
			var gate: int = openings[distance]
			var gap := 6.1 if gate < named else 4.5
			_wall_run(world, wall, site.pos, a, along, cursor, clampf(distance - gap, 0, length), stone, trim)
			cursor = clampf(distance + gap, 0, length)
			if gate < named:
				var title := ("West Valley Gate" if gate == 0 else "Cedar Gate") if site.id == "bellcrown" else "Alderhaven Gate"
				Wall.build_gate_at(world, rim, site.pos, title.replace(" ", ""), gates[gate], along, stone, trim)
				var locations = load("res://scripts/locations.gd")
				locations.signboard(rim, seat(world, site.pos, gates[gate] + along * 7.5) + Vector3.UP * 2.2, title, atan2(along.y, -along.x), 4, "settlement_entrance")
		_wall_run(world, wall, site.pos, a, along, cursor, length, stone, trim)
		B.merge_colored(wall)

static func _wall_run(world, root: Node3D, center: Vector2, start: Vector2, along: Vector2,
		from: float, to: float, stone: Material, trim: Material) -> void:
	var length := to - from
	if length <= 0.1: return
	var count := ceili(length / 11.0)
	for i in count:
		var a := start + along * lerpf(from, to, float(i) / count)
		var b := start + along * lerpf(from, to, float(i + 1) / count)
		var wet: Dictionary = world.atlas.liquid_at(center + a.lerp(b, 0.5))
		if not wet.is_empty() and float(wet.height) >= seat(world, center, a.lerp(b, 0.5)).y: continue
		Wall.section(world, root, center, a, b, stone, trim)

static func courts(world, parent: Node3D, site: Dictionary) -> void:
	var P = load("res://scripts/locations.gd")
	var O = load("res://scripts/world_overhaul.gd")
	for place in layout(site.id).places:
		if place.kind == "citadel": continue
		var center: Vector2 = place.p
		if Occupancy.conflicts(world.state, Rect2(site.pos + center - place.size * 0.5, place.size)): continue
		var node := Node3D.new()
		node.name = place.title.to_pascal_case()
		node.position = seat(world, site.pos, center)
		parent.add_child(node)
		var lanes: Array = layout(site.id).roads
		for side in [-1.0, 1.0]:
			var lamp := center + Vector2(side * (place.size.x * 0.5 - 2), place.size.y * 0.27)
			if _beside_lane(lamp, 1.0, lanes):
				P.lantern(node, seat(world, site.pos, lamp) - node.position)
			var bench := lamp - Vector2(0, 2.3)
			if _beside_lane(bench, 1.8, lanes):
				P.bench(node, seat(world, site.pos, bench) - node.position, 0)
		if place.kind == "market":
			var stall_color := ["#866274", "#ca9e61", "#779876", "#aa7168"]
			for i in 4:
				var stall := center + Vector2((i - 1.5) * 5.0, -place.size.y * 0.3)
				if _beside_lane(stall, 2.3, lanes):
					P.stall(node, seat(world, site.pos, stall) - node.position, stall_color[i])
			var cart := center + Vector2(0, 4.2)
			if _beside_lane(cart, 2.0, lanes):
				O.fit(node, "small_cart_1_a", seat(world, site.pos, cart) - node.position, Vector3(2.8, 1.9, 3.1))
		else:
			for side in [-1.0, 1.0]:
				var garden := center + Vector2(side * 3.7, place.size.y * 0.34)
				if _beside_lane(garden, 3.0, lanes):
					P.garden(node, seat(world, site.pos, garden) - node.position, true)
			if site.id == "ironbell":
				_windmill(node, seat(world, site.pos, center + Vector2(0, 4.6)) - node.position)
		B.batch_static(node)

	var trees: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(site.id)
	var limit := 17 if site.id == "ironbell" else 50
	var extent := 148 if site.id == "ironbell" else 238
	var boundary: PackedVector2Array = layout(site.id).boundary
	var candidates: Array[Vector2] = []
	for z in range(-extent, extent, 21):
		for x in range(-extent, extent, 21):
			var p := Vector2(x + rng.randf_range(-7, 7), z + rng.randf_range(-7, 7))
			if Geometry2D.is_point_in_polygon(p, boundary): candidates.append(p)

	for i in range(candidates.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var swap := candidates[i]
		candidates[i] = candidates[other]
		candidates[other] = swap
	var road = load("res://scripts/road_surface.gd")
	for p in candidates:
		if trees.size() >= limit: break
		if maxf(absf(p.x), absf(p.y)) < 85 or reserved(site.id, p, 4.2): continue
		if road.on_road(site.pos + p) or Occupancy.conflicts(world.state, Rect2(site.pos + p - Vector2.ONE * 2, Vector2.ONE * 4)): continue
		var at := seat(world, site.pos, p)
		var liquid: Dictionary = world.atlas.liquid_at(site.pos + p)
		if not liquid.is_empty() and at.y < float(liquid.height) + 0.5: continue
		if absf(at.y - seat(world, site.pos, p + Vector2(2, 2)).y) > 0.6: continue
		var height := rng.randf_range(3.8, 7.3)
		var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * height)
		trees.append(Transform3D(basis, at))
	var grove := Node3D.new()
	grove.name = "NeighborhoodTrees"
	parent.add_child(grove)
	B.instances(grove, trees, load("res://scripts/regional_trees.gd").mesh(site.region), null)
	for child in grove.get_children():
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _beside_lane(p: Vector2, radius: float, lanes: Array) -> bool:
	for lane in lanes:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, lane.a, lane.b)) < lane.width * 0.5 + radius:
			return false
	return true

static func _windmill(parent: Node3D, at: Vector3) -> void:
	var body := B.world_surface("plaster", "#d5c9a6")
	var oak := B.world_surface("timber", "#795740")
	var cloth := B.world_surface("cloth", "#ded3aa")
	var roof := B.world_surface("timber", Palettes.roof_for(11))
	B.cyl(parent, at + Vector3.UP * 2.65, 2.1, 5.9, body, true, 1.65)
	B.cyl(parent, at + Vector3.UP * 6.25, 2.22, 2.05, roof, false, 0.16)
	B.box(parent, at + Vector3(0, 1.03, 2.05), Vector3(0.89, 2.06, 0.16), oak)
	var hub := at + Vector3(0, 4.65, 2.33)
	B.cyl(parent, hub, 0.22, 0.52, oak).rotation_degrees.x = 90
	for i in 4:
		var angle := 0.3 + float(i) * TAU * 0.25
		var radial := Vector3(sin(angle), cos(angle), 0)
		var mast := B.box(parent, hub + radial * 1.47, Vector3(0.12, 2.95, 0.13), oak)
		mast.rotation.z = -angle
		var sail := B.box(parent, hub + radial * 2.07 + Vector3(cos(angle), -sin(angle), 0) * 0.31, Vector3(0.55, 1.58, 0.055), cloth)
		sail.rotation.z = -angle

static func vista(parent: Node3D, site: Dictionary, plot: Dictionary, identity: String) -> void:
	var palette := Palettes.for_building(int(site.region), identity)
	var roof := B.mat(Palettes.roof_for(int(site.region), str(site.roof_color)))
	var wall := B.mat(str(palette.get("wall", site.wall_color)))
	parent.add_to_group("housing_representation")
	var w: float = plot.w
	var d: float = plot.d
	B.box(parent, Vector3(0, 1.22, 0), Vector3(w, 4.0, d), wall)
	var rise := 1.65
	for sign_value in [-1.0, 1.0]:
		var panel := B.box(parent, Vector3(sign_value * w * 0.25, 3.22 + rise * 0.5, 0),
			Vector3(Vector2(w * 0.5, rise).length() + 0.37, 0.15, d + 0.48), roof)
		panel.rotation.z = -sign_value * atan2(rise, w * 0.5)
	B.merge_colored(parent)
