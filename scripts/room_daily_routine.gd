extends RefCounted

const B = preload("res://scripts/build.gd")
const Details = preload("res://scripts/household_details.gd")


static func dress(level: Node3D, house: Node3D, width: float, depth: float, entry_side: float) -> void:
	var purpose := str(house.get_meta("purpose", "home"))
	var kind := preload("res://scripts/building_character.gd").profile(purpose)
	var room := Node3D.new()
	room.name = "OccupiedRoom"
	level.add_child(room)
	var identity := str(house.get_meta("plot_id"))
	var variant := posmod(hash(identity), 4)
	var fabric := B.world_surface("cloth", ["#7c4438", "#416b61", "#7b6a3f", "#554761"][variant])
	var wood := B.world_surface("timber", "#6b5140")
	var trim := B.mat("#caae76")
	var wall_gap := width * 0.5 - 0.19
	_door_hook(room, width, depth, entry_side, fabric, wood, trim)
	_ceiling_lamp(room, width, depth, kind, trim)
	_work_floor(room, kind, width, depth)
	if house.has_meta("shop_layout"):
		_stock_for_today(room, kind, house.get_meta("shop_layout"), fabric, wood, trim)
	elif kind == "cottage" or kind == "hall":
		_personal_corner(room, kind, wall_gap, depth, fabric, wood, variant)
	B.merge_colored(room)
	B.batch_static(room)


static func _work_floor(room: Node3D, kind: String, width: float, depth: float) -> void:
	var palettes := {
		"bakery": ["#a7896d", "#bd9b78"],
		"smithy": ["#6f6b64", "#888079"],
		"mill": ["#88715a", "#a18b69"]
	}
	if not palettes.has(kind): return
	var stones: Array = palettes[kind]
	var shaded := B.world_surface("stone", stones[0])
	var light := B.world_surface("stone", stones[1])
	var step := Vector2(minf(0.66, width * 0.1), minf(0.83, depth * 0.13))
	var bed := Node3D.new()
	bed.name = "WornWorkPaving"
	bed.position.x = width * 0.26
	room.add_child(bed)
	for row in 5:
		for column in 4:
			var center := Vector3((column - 1.5) * step.x, 0.037, (row - 2) * step.y)
			B.box(bed, center, Vector3(step.x - 0.028, 0.012, step.y - 0.028), light if (column + row) % 2 == 0 else shaded)

static func _door_hook(parent: Node3D, width: float, depth: float, side: float, fabric: Material, wood: Material, trim: Material) -> void:
	var rack := Node3D.new()
	rack.name = "CoatAndSatchel"
	rack.position = Vector3(-minf(width * 0.34, width * 0.5 - 0.46), 1.24, side * (depth * 0.5 - 0.17))
	rack.rotation.y = PI if side > 0 else 0.0
	parent.add_child(rack)
	B.box(rack, Vector3(0, 0.52, 0), Vector3(0.91, 0.17, 0.12), wood)
	for x in [-0.31, 0.02, 0.32]:
		B.cyl(rack, Vector3(x, 0.53, 0.1), 0.041, 0.13, trim).rotation.x = PI * 0.5
	for i in 5:
		var panel := B.box(rack, Vector3(-0.31 + (i - 2) * 0.061, 0.23 - i * 0.027, 0.126 + (i % 2) * 0.012), Vector3(0.068, 0.48 + i * 0.035, 0.036), fabric)
		panel.rotation.z = 0.11 - i * 0.053
	Details.place(rack, "qprop_bag", Vector3(0.29, 0.08, 0.16), Vector3(0.28, 0.39, 0.19), Vector3(0, 0.18, -0.08))

static func _ceiling_lamp(parent: Node3D, width: float, depth: float, kind: String, metal: Material) -> void:
	var lamp := Node3D.new()
	lamp.name = "LamplightOverTheAisle"
	var ceiling := 4.4 if kind == "hall" else 3.75
	lamp.position = Vector3(0, ceiling - 0.52, -minf(depth * 0.14, 1.2))
	parent.add_child(lamp)
	B.cyl(lamp, Vector3(0, 0.2, 0), 0.022, 0.52, metal)
	var size := minf(width * 0.11, 0.58)
	B.cyl(lamp, Vector3(0, -0.08, 0), size, 0.1, metal, false, size * 0.81)
	B.cyl(lamp, Vector3(0, -0.17, 0), size * 0.72, 0.1, B.mat("#ffe2a7", 0.04, 0.22))
	for x in [-0.62, 0.62]:
		B.branch(lamp, Vector3(x * size, -0.13, 0), Vector3(0, 0.27, 0), 0.028, metal, 1)

static func _stock_for_today(parent: Node3D, kind: String, layout: Dictionary, fabric: Material, wood: Material, trim: Material) -> void:
	var counter: Vector3 = layout.counter
	var length: float = layout.counter_size.z
	var display := Node3D.new()
	display.name = "CounterInUse"
	display.position = counter + Vector3(0, 0.874, 0)
	parent.add_child(display)
	B.box(display, Vector3(0, 0.012, -length * 0.185), Vector3(0.46, 0.023, length * 0.54), fabric)
	var slate := B.mat("#4b5150")
	match kind:
		"bakery":
			B.box(display, Vector3(0, 0.046, -length * 0.24), Vector3(0.47, 0.056, 0.73), wood)
			for i in 4:
				Details.place(display, "treat_bread_roll", Vector3(0.065 * (i % 2), 0.076, -length * 0.24 - 0.27 + i * 0.16), Vector3(0.15, 0.1, 0.15))
		"smithy":
			Details.place(display, "kaykit_journal_open", Vector3(0, 0.029, -length * 0.25), Vector3(0.43, 0.065, 0.42), Vector3(-PI * 0.5, 0, 0))
			for i in 3:
				B.cyl(display, Vector3(-0.1 + i * 0.09, 0.04, 0.14), 0.038, 0.03, trim)
		"inn":
			for i in 3:
				Details.place(display, "qprop_pot_1", Vector3(-0.02, 0.027, -length * 0.35 + 0.22 * i), Vector3(0.15, 0.19, 0.16))
			B.box(display, Vector3(0.04, 0.037, 0.19), Vector3(0.27, 0.047, 0.39), wood)
		_:
			B.box(display, Vector3(-0.01, 0.047, -length * 0.26), Vector3(0.31, 0.055, 0.43), slate)
			Details.place(display, "kaykit_map_rolled", Vector3(-0.03, 0.077, -length * 0.26), Vector3(0.29, 0.1, 0.27), Vector3(0, 0.21, 0))
			B.cyl(display, Vector3(0.09, 0.039, 0.19), 0.066, 0.04, trim)
	var bell := B.cyl(display, Vector3(0.11, 0.085, length * 0.47 - 0.15), 0.094, 0.13, trim, false, 0.062)
	bell.name = "ServiceBell"

static func _personal_corner(parent: Node3D, kind: String, wall_gap: float, depth: float, fabric: Material, wood: Material, variant: int) -> void:
	var nook := Node3D.new()
	nook.name = "ThreadsAndKeepsakes" if kind == "cottage" else "CommunityNoticeboard"
	nook.position = Vector3(wall_gap, 1.2, depth * 0.26)
	nook.rotation.y = -PI * 0.5
	parent.add_child(nook)
	B.box(nook, Vector3(0, 0.39, 0.05), Vector3(1.3, 0.76, 0.095), wood)
	B.box(nook, Vector3(0, 0.39, 0.105), Vector3(1.11, 0.61, 0.035), fabric)
	for i in 2 + variant % 2:
		var page := B.box(nook, Vector3((i - 1) * 0.3, 0.4 - 0.045 * (i % 2), 0.139), Vector3(0.23, 0.34, 0.018), B.mat(["#ded2ae", "#ecd6a6", "#cdb68c"][i]))
		page.rotation.z = float(i - 1) * 0.19
		for line in 3:
			B.box(page, Vector3(0, 0.1 + line * 0.16, 0.58), Vector3(0.63, 0.035, 0.11), B.mat("#71634d"))
	if kind == "cottage":
		var keepsake: String = ["qprop_pot_1", "kaykit_rope_bundle_a", "qprop_book_stack_1", "treat_bread_roll"][variant]
		B.box(nook, Vector3(0, -0.12, 0.115), Vector3(0.69, 0.092, 0.24), wood)
		Details.place(nook, keepsake, Vector3(0.17, -0.071, 0.14), Vector3(0.23, 0.18, 0.17))
