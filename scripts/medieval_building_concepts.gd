extends RefCounted

const B = preload("res://scripts/build.gd")
const Furniture = preload("res://scripts/building_interiors.gd")
const Details = preload("res://scripts/household_details.gd")

static func frontage(house: Node3D, width: float, depth: float, concept: String) -> void:
	var front := Node3D.new()
	front.name = "ConceptFront"
	front.position.z = depth * 0.5
	house.add_child(front)
	var oak := B.world_surface("timber", "#584138")
	var stone := B.world_surface("stone", "#857969")
	var plaster := B.world_surface("plaster", "#d8bf91")
	var roof := B.world_surface("stone", "#525f66")
	match concept:
		"hall_house":
			for side in [-1, 1]:
				var wing := Node3D.new()
				wing.position.x = side * width * 0.32
				front.add_child(wing)
				B.box(wing, Vector3(0, 2.25, 0.12), Vector3(2.5, 4.5, 0.67), plaster, true)
				_gable(wing, Vector3(0, 4.5, 0.15), 2.6, 1.1, 1.2, oak, roof)
				for x in [-1.12, 1.12]:
					B.box(wing, Vector3(x, 2.3, 0.48), Vector3(0.19, 4.58, 0.15), oak)
				for y in [0.4, 1.03, 2.17, 3.3]:
					B.box(wing, Vector3(0, y, 0.49), Vector3(2.45, 0.15, 0.14), oak)
				_window(wing, Vector3(0, 2.7, 0.56), Vector2(1.15, 0.93), oak)
				B.branch(wing, Vector3(-1.13, 0.48, 0.56), Vector3(1.12, 1.01, 0.56), 0.09, oak, 1)
		"shop_house":
			var x := width * 0.28
			B.box(front, Vector3(x, 1.5, 0.45), Vector3(2.38, 1.5, 0.32), oak, true)
			B.box(front, Vector3(x, 1.55, 0.64), Vector3(2.11, 1.15, 0.08), B.mat("#44382a"))
			for side in [-1, 1]:
				B.box(front, Vector3(x + side * 1.12, 1.43, 0.75), Vector3(0.17, 1.58, 0.26), oak)
			B.box(front, Vector3(x, 0.97, 0.91), Vector3(2.53, 0.15, 0.57), oak, true)
			B.box(front, Vector3(x, 2.18, 0.85), Vector3(2.57, 0.13, 0.44), oak)
			for i in 4:
				Details.place(front, "treat_bread_roll" if i % 2 == 0 else "qprop_pot_1",
					Vector3(x + (i - 1.5) * 0.48, 1.05, 0.96), Vector3(0.28, 0.24, 0.28))

			B.box(front, Vector3(0, 3.65, 0.22), Vector3(width - 0.25, 1.36, 1.04), plaster)
			B.box(front, Vector3(0, 2.96, 0.36), Vector3(width - 0.1, 0.17, 1.08), oak)
			var eaves := B.box(front, Vector3(0, 4.42, 0.19), Vector3(width + 0.13, 0.16, 1.5), roof)
			eaves.rotation.x = 0.18
			for i in range(7):
				B.box(front, Vector3((i - 3) * width / 7.1, 3.63, 0.77), Vector3(0.1, 1.38, 0.09), oak)
			for side in [-1, 1]:
				_window(front, Vector3(side * width * 0.26, 3.59, 0.79), Vector2(1.48, 0.85), oak)
				B.branch(front, Vector3(side * width * 0.38, 2.58, 0.18), Vector3(side * width * 0.38, 2.97, 0.68), 0.09, oak, 1)
		"guild_archive":
			var central := minf(width * 0.57, 5.0)
			B.box(front, Vector3(0, 3.6, 0.43), Vector3(central, 1.61, 0.76), plaster, true)
			B.box(front, Vector3(0, 2.81, 0.45), Vector3(central + 0.19, 0.2, 0.96), oak)
			_gable(front, Vector3(0, 4.405, 0.51), central + 0.31, 1.77, 1.32, oak, roof)
			_window(front, Vector3(0, 3.68, 0.86), Vector2(central * 0.69, 1.05), oak)
			for side in [-1, 1]:
				B.box(front, Vector3(side * (central * 0.5 + 0.62), 1.3, 0.48), Vector3(0.52, 2.65, 0.87), stone, true)
				B.box(front, Vector3(side * central * 0.44, 3.66, 0.82), Vector3(0.16, 1.44, 0.13), oak)
				B.branch(front, Vector3(side * central * 0.38, 4.48, 1.16), Vector3(0, 5.57, 1.16), 0.09, oak, 1)
	B.merge_colored(front)

static func room(level: Node3D, width: float, depth: float, concept: String, plan) -> void:
	var detail := Node3D.new()
	detail.name = "ConceptRoom"
	level.add_child(detail)
	var oak := B.world_surface("timber", "#704f3a")
	var cloth := B.world_surface("cloth", "#7e5847")
	var wall := B.world_surface("plaster", "#a98c6b")
	match concept:
		"hall_house":
			var edge := width * 0.5 - 0.67
			var at: Vector3 = plan.place([Vector2(-edge, -depth * 0.08), Vector2(edge, -depth * 0.11)], Rect2(-0.34, -1.1, 0.68, 2.2))
			if at.is_finite():
				var screen := Node3D.new()
				screen.name = "SleepingBayScreen"
				screen.position = at
				detail.add_child(screen)
				for i in 7:
					B.box(screen, Vector3(0, 0.96, (i - 3) * 0.28), Vector3(0.09, 1.84, 0.18), oak, true)
				for y in [0.2, 1.73]:
					B.box(screen, Vector3(0, y, 0), Vector3(0.16, 0.16, 2.05), oak, true)
				B.box(screen, Vector3(0.064, 1.35, 0.35), Vector3(0.045, 0.76, 0.84), cloth)
		"shop_house":
			var edge := width * 0.5 - 0.93
			var at: Vector3 = plan.place([Vector2(-edge, -depth * 0.26), Vector2(edge, -depth * 0.26)], Rect2(-0.64, -0.55, 1.28, 1.1))
			if at.is_finite():
				Furniture.prop(detail, "qprop_crate_wooden", at, Vector3(1.1, 0.63, 0.94), 0, true)
				for i in 3:
					Details.place(detail, "qprop_bag", at + Vector3((i - 1) * 0.3, 0.63, 0.01), Vector3(0.27, 0.32, 0.28))
		"guild_archive":
			for side in [-1, 1]:
				var p := Vector3(side * (width * 0.5 - 0.16), 2.52, 0)
				var reveal := Node3D.new()
				reveal.position = p
				reveal.rotation.y = -side * PI * 0.5
				detail.add_child(reveal)
				_window(reveal, Vector3.ZERO, Vector2(2.25, 1.15), oak)
				B.box(reveal, Vector3(0, -0.61, 0.13), Vector3(2.5, 0.11, 0.25), wall)
			var desk := level.find_child("ReadersDesk", true, false) as Node3D
			if desk != null:
				var lamp := OmniLight3D.new()
				lamp.position = detail.to_local(desk.global_position) + Vector3.UP * 2.15
				lamp.light_color = Color("#ffce97")
				lamp.light_energy = 0.78
				lamp.omni_range = 5.0
				detail.add_child(lamp)
	B.merge_colored(detail)
	B.batch_static(detail)

static func _window(parent: Node3D, at: Vector3, size: Vector2, frame: Material) -> void:
	B.box(parent, at, Vector3(size.x + 0.14, size.y + 0.14, 0.1), frame)
	B.box(parent, at + Vector3(0, 0, 0.063), Vector3(size.x, size.y, 0.05), B.mat("#788f87", 0.1, 0.15))
	for x in [-0.25, 0, 0.25]:
		B.box(parent, at + Vector3(x * size.x, 0, 0.098), Vector3(0.055, size.y, 0.06), frame)
	B.box(parent, at + Vector3(0, 0, 0.094), Vector3(size.x, 0.061, 0.05), frame)

static func _gable(parent: Node3D, at: Vector3, width: float, rise: float, depth: float, frame: Material, roof: Material) -> void:
	var half := width * 0.5
	for side in [-1, 1]:
		var slope := B.box(parent, at + Vector3(side * half * 0.5, rise * 0.5, 0), Vector3(Vector2(half, rise).length() + 0.14, 0.16, depth), roof)
		slope.rotation.z = -side * atan2(rise, half)
	var face: Array[PackedVector3Array] = [PackedVector3Array([at + Vector3(-half, 0, depth * 0.42), at + Vector3(0, rise, depth * 0.42), at + Vector3(half, 0, depth * 0.42)])]
	B.mesh(parent, B._flat_geometry(face), frame)
