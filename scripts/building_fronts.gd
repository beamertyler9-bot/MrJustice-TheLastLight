extends RefCounted

const B = preload("res://scripts/build.gd")

static func detail(parent: Node3D, style: String, width: float, depth: float, facade_color: String) -> void:
	var front := Node3D.new()
	front.name = "IndividualStreetFront"
	front.position.z = depth * 0.5
	parent.add_child(front)
	var civic := B.world_surface("stone", "#a29378")
	var wood := B.world_surface("timber", facade_color)
	var bronze := B.mat("#b69a63", 0.34)
	var dark := B.world_surface("timber", "#4c4436")
	var x := maxf(1.52, width * 0.3)
	match style:
		"cottage":
			for side in [-1, 1]:
				var frame_x: float = side * x
				B.box(front, Vector3(frame_x, 1.75, 0.26), Vector3(1.04, 0.08, 0.086), dark)
				for panel in [-1, 1]:
					var offset: float = frame_x + panel * 0.45
					var shutter := B.box(front, Vector3(offset, 1.42, 0.3), Vector3(0.33, 0.7, 0.08), wood)
					shutter.rotation.y = panel * 0.19
					B.cyl(front, Vector3(offset + float(panel) * 0.07, 1.43, 0.36), 0.019, 0.042, bronze).rotation.x = PI * 0.5
		"bakery", "market":
			var dye := B.world_surface("cloth", "#b06e4d" if style == "bakery" else "#4b7b68")
			for side in [-1, 1]:
				var window := Node3D.new()
				window.position = Vector3(side * x, 0.87, 0.36)
				front.add_child(window)
				B.box(window, Vector3(0, 0.06, 0.09), Vector3(1.45, 0.14, 0.41), wood)
				B.box(window, Vector3(0, 0.25, 0.285), Vector3(1.28, 0.34, 0.085), dye)
				B.box(window, Vector3(0, 0.425, 0.29), Vector3(1.34, 0.063, 0.08), bronze)
				for i in 3:
					var product := Vector3((i - 1) * 0.34, 0.24, 0.09)
					B.ball(window, product, Vector3(0.27, 0.19, 0.25), B.mat("#c38e58" if style == "bakery" else ["#879b5d", "#be704e", "#d7a658"][i]))
		"smithy", "mill":
			var iron := B.mat("#424a4e", 0.57)
			for side in [-1, 1]:
				var beam := B.box(front, Vector3(side * 1.4, 1.49, 0.348), Vector3(0.132, 2.37, 0.068), iron)
				beam.rotation.z = side * -0.035
				for slot in 3:
					B.cyl(front, Vector3(side * 1.4, 0.55 + slot * 0.86, 0.414), 0.043, 0.075, bronze).rotation.x = PI * 0.5
			B.box(front, Vector3(0, 2.51, 0.31), Vector3(2.9, 0.23, 0.11), iron)
		"inn":
			var flag := B.world_surface("cloth", "#975548")
			for side in [-1, 1]:
				var bracket_x: float = side * x
				B.branch(front, Vector3(bracket_x, 2.81, 0.1), Vector3(bracket_x, 2.81, 0.88), 0.045, dark, 1)
				B.box(front, Vector3(bracket_x, 2.35, 0.55), Vector3(0.47, 0.82, 0.055), flag).rotation.y = PI * 0.5
				B.facet(front, Vector3(bracket_x, 2.4, 0.56), Vector3(0.1, 0.31, 0.25), bronze)
		"hall":
			for side in [-1, 1]:
				B.box(front, Vector3(side * x, 1.65, 0.29), Vector3(0.48, 1.18, 0.08), civic)
				B.facet(front, Vector3(side * x, 1.7, 0.381), Vector3(0.26, 0.57, 0.13), bronze)
			B.box(front, Vector3(0, 3.57, 0.42), Vector3(minf(width * 0.68, 4.7), 0.18, 0.2), civic)
			B.facet(front, Vector3(0, 3.73, 0.39), Vector3(0.59, 0.38, 0.21), bronze)
	_projecting_front(front, style, width, str(parent.get_meta("settlement_roof_color", "#637071")), wood, civic, bronze)
	if style == "hall":
		_hall_marker(front, str(parent.get_meta("purpose", "hall")), bronze, dark)
	B.merge_colored(front)


static func _hall_marker(front: Node3D, purpose: String, brass: Material, dark: Material) -> void:
	var marker := Node3D.new()
	marker.name = "CivicDoorEmblem"
	marker.position = Vector3(0, 3.1, 0.56)
	front.add_child(marker)
	if purpose == "library":
		B.box(marker, Vector3.ZERO, Vector3(0.92, 0.4, 0.12), dark)
		for side in [-1, 1]:
			var page := B.box(marker, Vector3(side * 0.19, 0, 0.086), Vector3(0.38, 0.25, 0.066), brass)
			page.rotation.z = side * 0.12
		B.box(marker, Vector3(0, -0.016, 0.123), Vector3(0.042, 0.29, 0.044), dark)
	elif purpose == "civic":
		B.box(marker, Vector3.ZERO, Vector3(0.92, 0.4, 0.12), dark)
		for side in [-1, 1]:
			B.cyl(marker, Vector3(side * 0.23, -0.015, 0.093), 0.09, 0.055, brass).rotation.x = PI * 0.5
			B.branch(marker, Vector3(0, 0.15, 0.101), Vector3(side * 0.23, 0.074, 0.101), 0.019, brass, 1)

static func _projecting_front(front: Node3D, style: String, width: float, color: String, timber: Material, stone: Material, brass: Material) -> void:
	var roof := B.world_surface("stone", color)
	var bay := Node3D.new()
	bay.name = "ProjectingStreetFront"
	front.add_child(bay)
	match style:
		"cottage":
			var bx := minf(width * 0.2, 0.91)
			_bay_window(bay, Vector3(-bx, 3.39, -0.15), Vector2(0.88, 0.78), timber, roof, brass)
		"inn":
			_bay_window(bay, Vector3(0, 3.59, 0.2), Vector2(2.28, 1.02), timber, roof, brass)
			for side in [-1, 1]:
				B.branch(bay, Vector3(side * 0.84, 3.09, 0.05), Vector3(side * 0.84, 3.34, 0.58), 0.065, timber, 1)
		"market", "bakery":
			var side_span := minf(width * 0.25, 1.45)
			var right := 1.0 if style == "market" else -1.0
			var position := Vector3(right * minf(width * 0.3, width * 0.5 - 0.8), 1.81, 0.49)
			_bay_window(bay, position, Vector2(side_span, 1.03), timber, roof, brass)
		"hall":
			var span := minf(width * 0.68, 4.2)
			var lintel := B.box(bay, Vector3(0, 3.38, 0.42), Vector3(span, 0.22, 0.81), stone)
			lintel.name = "CarvedGateLintel"
			_gable(bay, Vector3(0, 3.54, 0.45), span, 0.67, 0.88, stone, roof)
		"smithy", "mill":
			var hatch := Node3D.new()
			hatch.name = "WorkshopLoft"
			hatch.position = Vector3(0, 3.42, 0.16)
			bay.add_child(hatch)
			B.box(hatch, Vector3(0, 0.06, 0), Vector3(1.36, 1.02, 0.34), timber)
			for side in [-1, 1]:
				B.box(hatch, Vector3(side * 0.3, 0.08, 0.19), Vector3(0.54, 0.8, 0.07), B.world_surface("timber", "#534734"))
				B.box(hatch, Vector3(side * 0.15, 0.08, 0.235), Vector3(0.042, 0.67, 0.043), brass)
			_gable(hatch, Vector3(0, 0.55, 0.08), 1.52, 0.46, 0.54, timber, roof)

static func _bay_window(parent: Node3D, at: Vector3, size: Vector2, timber: Material, roof: Material, brass: Material) -> void:
	var window := Node3D.new()
	window.name = "TimberWindowBay"
	window.position = at
	parent.add_child(window)
	var pane := B.mat("#84a498", 0.14, 0.08)
	B.box(window, Vector3(0, 0, 0), Vector3(size.x, size.y, 0.32), timber)
	B.box(window, Vector3(0, 0.04, 0.181), Vector3(size.x - 0.19, size.y - 0.2, 0.044), pane)
	B.box(window, Vector3(0, -size.y * 0.5, 0.09), Vector3(size.x + 0.17, 0.1, 0.46), timber)
	for x in [-0.23, 0, 0.23]:
		B.box(window, Vector3(x * size.x, 0.03, 0.23), Vector3(0.043, size.y - 0.19, 0.05), brass)
	B.box(window, Vector3(0, 0.08, 0.229), Vector3(size.x - 0.19, 0.038, 0.05), timber)
	_gable(window, Vector3(0, size.y * 0.5, 0.065), size.x + 0.19, 0.37, 0.49, timber, roof)

static func _gable(parent: Node3D, at: Vector3, width: float, rise: float, depth: float, trim: Material, roof: Material) -> void:
	var roof_frame := Node3D.new()
	roof_frame.position = at
	parent.add_child(roof_frame)
	var span := width * 0.5
	var z := depth * 0.5 - 0.09
	var faces: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-span, 0, z), Vector3(0, rise, z), Vector3(span, 0, z)])
	]
	B.mesh(roof_frame, B._flat_geometry(faces), trim)
	for side in [-1, 1]:
		var board := B.box(roof_frame, Vector3(side * span * 0.5, rise * 0.5, 0), Vector3(Vector2(span, rise).length() + 0.09, 0.105, depth), roof)
		board.rotation.z = -side * atan2(rise, span)
