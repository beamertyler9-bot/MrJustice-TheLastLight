extends RefCounted

const B = preload("res://scripts/build.gd")
const Furniture = preload("res://scripts/building_interiors.gd")
const Details = preload("res://scripts/household_details.gd")
const FOOTPRINT := Rect2(-0.85, -0.44, 1.7, 2.04)


static func place(parent: Node3D, plan, candidates: Array, kind: String, allowed := Callable()) -> Node3D:
	for candidate in candidates:
		var point: Vector2 = candidate[0]
		var yaw: float = candidate[1]
		var across := Vector2(cos(yaw), -sin(yaw))
		var approach := Vector2(sin(yaw), cos(yaw))
		var area := Rect2(across * FOOTPRINT.position.x + approach * FOOTPRINT.position.y, Vector2.ZERO)
		for corner in [Vector2(FOOTPRINT.end.x, FOOTPRINT.position.y), FOOTPRINT.end, Vector2(FOOTPRINT.position.x, FOOTPRINT.end.y)]:
			area = area.expand(across * corner.x + approach * corner.y)
		if allowed.is_valid():

			var bounds := Rect2(point + area.position, area.size)
			var fits := true
			for sample in [bounds.get_center(), bounds.position, bounds.end, Vector2(bounds.position.x, bounds.end.y), Vector2(bounds.end.x, bounds.position.y)]:
				if not allowed.call(sample, 0.0):
					fits = false
					break
			if not fits: continue
		var at: Vector3 = plan.place([point], area)
		if not at.is_finite(): continue
		var desk := Node3D.new()
		desk.name = "ReadersDesk"
		desk.position = at
		desk.rotation.y = yaw
		desk.set_meta("desk_approach", Vector3(0, 0, 1.35))
		parent.add_child(desk)
		_furnish(desk, kind)
		return desk
	return null

static func wall_candidates(width: float, depth: float) -> Array:
	var candidates := []
	for z in [0.0, -depth * 0.26, depth * 0.26, -depth * 0.36, depth * 0.36]:
		for side in [-1, 1]:
			candidates.append([Vector2(side * (width * 0.5 - 0.7), z), -side * PI * 0.5])
	for x in [-width * 0.29, width * 0.29, 0.0]:
		candidates.append([Vector2(x, -depth * 0.5 + 0.72), 0.0])
		candidates.append([Vector2(x, depth * 0.5 - 0.72), PI])
	return candidates

static func _furnish(desk: Node3D, kind: String) -> void:
	Furniture.prop(desk, "qprop_table_large", Vector3.ZERO, Vector3(1.52, 0.79, 0.78), 0, true).name = "WritingSurface"
	var chair := Node3D.new()
	chair.name = "DeskSeat"
	chair.position.z = 0.87
	chair.set_meta("desk_chair_support", true)
	desk.add_child(chair)
	Furniture.prop(chair, "qprop_chair_1", Vector3.ZERO, Vector3(0.51, 0.84, 0.52), PI, true).name = "DeskChair"
	if kind == "map":
		Details.place(desk, "kaykit_map", Vector3(0.06, 0.794, 0.06), Vector3(0.52, 0.055, 0.39))
	else:
		var rest := Node3D.new()
		rest.name = "SlopedWritingRest"
		rest.position = Vector3(0.05, 0.895, 0.025)
		rest.rotation.x = 0.23
		desk.add_child(rest)
		var oak := B.world_surface("timber", "#a17a54")
		B.box(rest, Vector3.ZERO, Vector3(0.64, 0.075, 0.47), oak)
		B.box(rest, Vector3(0.0, 0.052, 0.219), Vector3(0.64, 0.034, 0.037), oak)
		Details.place(rest, "kaykit_journal_open", Vector3(0, 0.04, -0.02), Vector3(0.52, 0.047, 0.34), Vector3(-PI * 0.5, 0, 0))
		B.cyl(desk, Vector3(0.41, 0.837, 0.18), 0.052, 0.089, B.mat("#42494a"))
		B.branch(desk, Vector3(0.41, 0.88, 0.18), Vector3(0.48, 1.06, 0.13), 0.013, B.mat("#e0d1ac"), 0.3)
	Details.place(desk, "qprop_book_stack_2", Vector3(0.47, 0.795, -0.15), Vector3(0.28, 0.2, 0.27))
	Details.place(desk, "interior_mdvl_interiors_candle_01", Vector3(-0.46, 0.795, -0.12), Vector3(0.12, 0.24, 0.12))
