extends RefCounted

var _floor: Rect2
var _reserved: Array[Rect2] = []

func _init(room: Node3D, contents: Node3D, width: float, depth: float, aisle_width := 1.54) -> void:
	_floor = Rect2(-Vector2(width, depth) * 0.5, Vector2(width, depth)).grow(-0.22)
	if aisle_width > 0.0:
		_reserved.append(Rect2(-aisle_width * 0.5, _floor.position.y, aisle_width, _floor.size.y))
	_reserved.append_array(floor_obstacles(room, contents))

static func floor_obstacles(room: Node3D, contents: Node3D) -> Array[Rect2]:
	var obstacles: Array[Rect2] = []
	var inverse := room.global_transform.affine_inverse()
	for shape in contents.find_children("*", "CollisionShape3D", true, false):
		if shape.disabled or shape.shape == null: continue
		var frame: Transform3D = inverse * shape.global_transform
		var bounds: AABB
		if shape.shape is BoxShape3D:
			var size: Vector3 = shape.shape.size
			bounds = frame * AABB(-size * 0.5, size)
		elif shape.shape is CylinderShape3D:
			var diameter: float = shape.shape.radius * 2.0
			var size := Vector3(diameter, shape.shape.height, diameter)
			bounds = frame * AABB(-size * 0.5, size)
		else:
			continue
		if bounds.end.y < 0.16 or bounds.position.y > 1.55: continue
		obstacles.append(Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z)))
	return obstacles

func reserve(area: Rect2) -> void:
	_reserved.append(area)


func place(candidates: Array, footprint: Rect2) -> Vector3:
	for candidate in candidates:
		var center: Vector2 = candidate
		var occupied := Rect2(center + footprint.position, footprint.size)
		if not _floor.encloses(occupied): continue
		var blocked := false
		for prior in _reserved:
			if prior.grow(0.1).intersects(occupied):
				blocked = true
				break
		if blocked: continue
		_reserved.append(occupied)
		return Vector3(center.x, 0.035, center.y)
	return Vector3.INF
