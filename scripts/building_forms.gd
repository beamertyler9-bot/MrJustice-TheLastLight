extends RefCounted

const B = preload("res://scripts/build.gd")
static var end_meshes: Dictionary = {}


static func roof(parent: Node3D, style: String, width: float, depth: float, eaves: float, region: int, roof_color: String, trim_color: String, solid: bool) -> bool:
	if style == "cottage" or region == 12: return false
	var span := width * 0.5
	var row := _outline(style)
	var roof_paint := B.world_surface("stone", roof_color)
	var timber := B.world_surface("timber", trim_color)
	var cap := B.world_surface("plaster", trim_color)
	var glazing := B.mat("#bbddcf" if region == 15 else "#928879", 0.2, 0.12)
	var frame := Node3D.new()
	frame.name = "PurposeRoofFrame"
	frame.position.y = eaves
	parent.add_child(frame)
	for index in range(row.size() - 1):
		var a: Vector2 = Vector2(row[index].x * span, row[index].y)
		var b: Vector2 = Vector2(row[index + 1].x * span, row[index + 1].y)
		var delta := b - a
		var paint := glazing if absf(delta.x) < 0.05 else roof_paint
		_board(frame, a, b, depth + 0.4, paint, solid)
		for side in [-1, 1]:
			var z: float = side * (depth * 0.5 + 0.215)
			B.branch(frame, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), 0.062, B.mat("#f5dbc7") if region == 10 else timber, 1)
		if style in ["smithy", "market"] and absf(delta.x) < 0.05:
			for slot in [-0.35, -0.12, 0.12, 0.35]:
				B.box(frame, Vector3(a.x, (a.y + b.y) * 0.5, slot * depth), Vector3(0.19, absf(delta.y) + 0.06, 0.12), timber)
	var key := Vector3(width, depth, ["smithy", "market", "bakery", "inn", "hall", "mill"].find(style))
	if not end_meshes.has(key): end_meshes[key] = _closed_ends(row, span, depth)
	B.mesh(frame, end_meshes[key], cap).name = "ClosedGables"
	parent.set_meta("purpose_roof", style)
	return true

static func _outline(style: String) -> PackedVector2Array:
	match style:
		"smithy":
			return PackedVector2Array([Vector2(-1, 0), Vector2(-0.28, 1.12), Vector2(-0.28, 1.78), Vector2(0, 2.13), Vector2(0.28, 1.78), Vector2(0.28, 1.12), Vector2(1, 0)])
		"bakery":
			return PackedVector2Array([Vector2(-1, 0), Vector2(-0.87, 0.68), Vector2(-0.61, 1.17), Vector2(-0.32, 1.43), Vector2(0, 1.51), Vector2(0.32, 1.43), Vector2(0.61, 1.17), Vector2(0.87, 0.68), Vector2(1, 0)])
		"market":
			return PackedVector2Array([Vector2(-1, 0.12), Vector2(-0.12, 1.42), Vector2(-0.12, 0.64), Vector2(1, 0.03)])
		"inn":
			return PackedVector2Array([Vector2(-1, 0), Vector2(-0.64, 1.65), Vector2(0, 2.45), Vector2(0.64, 1.65), Vector2(1, 0)])
		"hall":
			return PackedVector2Array([Vector2(-1, 0), Vector2(-0.42, 0.53), Vector2(-0.42, 1.72), Vector2(0, 2.67), Vector2(0.42, 1.72), Vector2(0.42, 0.53), Vector2(1, 0)])
		_:
			return PackedVector2Array([Vector2(-1, 0), Vector2(-0.24, 2.28), Vector2(1, 0)])

static func _board(parent: Node3D, start: Vector2, finish: Vector2, depth: float, paint: Material, solid: bool) -> void:
	var section := Node3D.new()
	var mid := (start + finish) * 0.5
	section.position = Vector3(mid.x, mid.y, 0)
	section.rotation.z = (finish - start).angle()
	parent.add_child(section)
	B.box(section, Vector3.ZERO, Vector3(start.distance_to(finish) + 0.06, 0.15, depth), paint, solid)


static func _closed_ends(row: PackedVector2Array, span: float, depth: float) -> ArrayMesh:
	var shell: Array[PackedVector3Array] = []
	for edge in range(row.size() - 1):
		var a := row[edge]
		var b := row[edge + 1]
		if is_equal_approx(a.x, b.x): continue
		for side in [-1.0, 1.0]:
			var z: float = side * depth * 0.5
			var points := PackedVector3Array([Vector3(a.x * span, 0, z)])
			if not is_zero_approx(a.y): points.append(Vector3(a.x * span, a.y, z))
			if not is_zero_approx(b.y): points.append(Vector3(b.x * span, b.y, z))
			points.append(Vector3(b.x * span, 0, z))
			shell.append(points)
	return B._flat_geometry(shell)

static func adobe_outline(art: Node3D, style: String, width: float, depth: float, height: float, color: String, solid: bool) -> void:
	if style == "cottage": return
	var form := Node3D.new()
	form.name = "AdobePurposeRoof"
	form.position = Vector3(0, height + 0.42, 0)
	art.add_child(form)
	var adobe := B.world_surface("stone", color)
	var shade := B.world_surface("plaster", "#ad805e")
	match style:
		"smithy", "bakery":
			var vent := 1.14 if style == "smithy" else 0.82
			B.box(form, Vector3(-width * 0.3, vent * 0.5, -depth * 0.23), Vector3(0.96, vent, 1.04), adobe, solid)
			B.box(form, Vector3(-width * 0.3, vent + 0.07, -depth * 0.23), Vector3(1.2, 0.16, 1.32), shade, solid)
		"market", "inn":
			var depth_span := depth * (0.52 if style == "inn" else 0.31)
			B.box(form, Vector3(0, 0.31, -depth * 0.12), Vector3(width * 0.65, 0.64, depth_span), adobe, solid)
			B.box(form, Vector3(0, 0.67, -depth * 0.12), Vector3(width * 0.75, 0.16, depth_span + 0.32), shade, solid)
		_:
			B.box(form, Vector3(-width * 0.13, 0.48, -depth * 0.1), Vector3(width * 0.39, 0.98, depth * 0.42), adobe, solid)
			B.box(form, Vector3(-width * 0.13, 1.04, -depth * 0.1), Vector3(width * 0.46, 0.18, depth * 0.48), shade, solid)
