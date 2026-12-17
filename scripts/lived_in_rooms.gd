extends RefCounted

const B = preload("res://scripts/build.gd")
const Furniture = preload("res://scripts/building_interiors.gd")
const Desk = preload("res://scripts/reading_desk.gd")
const Details = preload("res://scripts/household_details.gd")

static func furnish(room: Node3D, style: String, width: float, depth: float, identity: String, entry_side: float, plan) -> void:
	var station := Node3D.new()
	station.name = "DailyLife"
	room.add_child(station)
	var wood := B.world_surface("timber", "#7c573c")
	var cloth := B.world_surface("cloth", ["#915441", "#52746a", "#a68859", "#655f80"][posmod(hash(identity), 4)])
	var tools := B.mat("#af895c", 0.35)
	var x := width * 0.5 - 0.19
	var wall_side := 1.0 if style in ["market", "smithy", "inn"] else -1.0
	var wall := Node3D.new()
	wall.name = "UsedWallRack"
	wall.position = Vector3(x * wall_side, 1.47, -depth * 0.2 * entry_side)
	wall.rotation.y = -wall_side * PI * 0.5
	station.add_child(wall)
	_wall_objects(wall, style, wood, cloth, tools)
	var zone_x := maxf(width * 0.5 - 1.43, 1.65)
	var zone_z := depth * 0.19
	var bays := [
		Vector2(zone_x, zone_z * entry_side), Vector2(zone_x, -zone_z * entry_side),
		Vector2(zone_x, 0), Vector2(-zone_x, zone_z * entry_side),
		Vector2(-zone_x, -zone_z * entry_side), Vector2(-zone_x, 0)
	]
	if style == "inn":
		_inn_bunk(station, width, depth, wood, cloth, plan)
	if style == "cottage":
		_hearth_seating(station, bays, wood, cloth, plan)
	elif style == "hall":
		Desk.place(station, plan, Desk.wall_candidates(width, depth), "reading")
		_shared_table(station, style, width, depth, wood, cloth, plan)
	elif style != "inn" or not _shared_table(station, style, width, depth, wood, cloth, plan):
		_work_area(station, bays, style, entry_side, wood, cloth, tools, plan)
	_wall_storage(station, style, width, depth, wood, cloth, plan)
	B.merge_colored(station)
	B.batch_static(station)

static func _hearth_seating(parent: Node3D, bays: Array, wood: Material, cloth: Material, plan) -> void:
	var seat: Vector3 = plan.place(bays, Rect2(-0.82, -0.85, 1.64, 1.41))
	if not seat.is_finite(): return
	var nook := Node3D.new()
	nook.name = "HearthSeating"
	nook.position = seat
	parent.add_child(nook)
	B.box(nook, Vector3(0, 0.023, -0.1), Vector3(1.56, 0.018, 1.35), cloth)
	B.box(nook, Vector3(0, 0.45, 0.1), Vector3(1.39, 0.12, 0.49), wood, true)
	for side in [-1, 1]:
		B.box(nook, Vector3(side * 0.58, 0.22, 0.11), Vector3(0.12, 0.44, 0.4), wood, true)
	B.box(nook, Vector3(0, 0.68, 0.32), Vector3(1.41, 0.34, 0.1), wood, true)
	Details.place(nook, "interior_mdvl_interiors_cushion_01", Vector3(-0.2, 0.51, 0.12), Vector3(0.43, 0.11, 0.37))
	Details.place(nook, "kaykit_journal_closed", Vector3(0.31, 0.51, 0.07), Vector3(0.25, 0.08, 0.2), Vector3(0, -0.27, 0))

static func _shared_table(parent: Node3D, style: String, width: float, depth: float, wood: Material, cloth: Material, plan) -> bool:
	if width < 6.6 or depth < 7.0: return false
	var x := maxf(1.55, width * 0.25)
	var z := depth * 0.21
	var at: Vector3 = plan.place([
		Vector2(x, z), Vector2(-x, z), Vector2(x, -z), Vector2(-x, -z),
		Vector2(x, 0), Vector2(-x, 0)
	], Rect2(-0.69, -1.58, 1.38, 3.16))
	if not at.is_finite(): return false
	var table := Node3D.new()
	table.name = "ReadingCommons" if style == "hall" else "SharedSupper"
	table.position = at
	parent.add_child(table)
	B.box(table, Vector3(0, 0.755, 0), Vector3(1.22, 0.13, 1.94), wood, true)
	for x_leg in [-0.47, 0.47]:
		for z_leg in [-0.8, 0.8]:
			B.box(table, Vector3(x_leg, 0.35, z_leg), Vector3(0.13, 0.7, 0.13), wood, true)
	B.box(table, Vector3(0, 0.828, 0), Vector3(0.68, 0.018, 1.72), cloth)
	for side in [-1, 1]:
		Furniture.prop(table, "qprop_chair_1", Vector3(side * 0.08, 0, side * 1.29), Vector3(0.51, 0.8, 0.51), PI if side > 0 else 0, true)
		var display := "kaykit_journal_open" if style == "hall" else "qprop_table_plate"
		Details.place(table, display, Vector3(-0.025, 0.847, side * 0.59), Vector3(0.43, 0.06, 0.34),
			Vector3(-PI * 0.5 if style == "hall" else 0.0, side * 0.22, 0.0))
		if style == "inn":
			Details.place(table, "treat_bread_roll", Vector3(0.07, 0.9, side * 0.6), Vector3(0.19, 0.09, 0.17))
	Details.place(table, "interior_mdvl_interiors_candle_01", Vector3(0.18, 0.84, -0.055), Vector3(0.14, 0.28, 0.14))
	return true

static func _work_area(station: Node3D, bays: Array, style: String, entry_side: float, wood: Material, cloth: Material, tools: Material, plan) -> void:
	var work_extent := Rect2(-0.88, -1.6, 1.76, 3.2)
	var work_at: Vector3 = plan.place(bays, work_extent)
	var full := work_at.is_finite()
	if not full:

		work_at = plan.place(bays, Rect2(-0.8, -0.46, 1.6, 0.92))
	if not work_at.is_finite(): return
	var work := Node3D.new()
	work.position = work_at
	station.add_child(work)
	_workstation(work, style, wood, cloth, tools, full)
	if full: _at_work_area(station, style, work_at, entry_side, wood, cloth)

static func _wall_storage(parent: Node3D, style: String, width: float, depth: float, wood: Material, cloth: Material, plan) -> void:
	var edge := width * 0.5 - 0.56
	var sites := [Vector2(edge, -depth * 0.15), Vector2(-edge, -depth * 0.15), Vector2(edge, depth * 0.16), Vector2(-edge, depth * 0.16)]
	var at: Vector3 = plan.place(sites, Rect2(-0.28, -0.85, 0.56, 1.7))
	if not at.is_finite(): return
	var shelf := Node3D.new()
	shelf.name = "LinenChest" if style in ["inn", "cottage"] else "WallStorage"
	shelf.position = at
	shelf.rotation.y = -signf(at.x) * PI * 0.5
	parent.add_child(shelf)
	var tall := style in ["hall", "market"]
	var rows := 3 if tall else 2
	for row in rows:
		B.box(shelf, Vector3(0, 0.14 + row * 0.43, 0), Vector3(1.68, 0.07, 0.48), wood, row > 0)
	for end in [-1, 1]:
		B.box(shelf, Vector3(end * 0.8, 0.24 * rows, 0), Vector3(0.08, 0.48 * rows, 0.49), wood, true)
	if style in ["inn", "cottage"]:
		B.box(shelf, Vector3(-0.37, 0.64, 0), Vector3(0.49, 0.11, 0.36), cloth)
		B.box(shelf, Vector3(-0.31, 0.72, 0), Vector3(0.37, 0.07, 0.3), B.world_surface("cloth", "#b8a581"))
		Details.place(shelf, "qprop_bag", Vector3(0.32, 0.18, 0), Vector3(0.37, 0.3, 0.31))
	else:
		var asset := "qprop_bookgroup_small_2" if style == "hall" else "qprop_bag" if style in ["bakery", "mill"] else "qprop_pot_1"
		for row in rows:
			for index in 3:
				Details.place(shelf, asset, Vector3((index - 1) * 0.42, 0.176 + row * 0.43, 0), Vector3(0.28, 0.25, 0.29), Vector3(0, index * 0.13, 0))

static func _at_work_area(parent: Node3D, style: String, at: Vector3, entry_side: float, wood: Material, cloth: Material) -> void:
	var light := OmniLight3D.new()
	light.position = at + Vector3(-0.25, 2.25, -0.46)
	light.light_color = Color("#ffd1a1" if style in ["cottage", "inn", "bakery"] else "#ffe5c3")
	light.light_energy = 0.64
	light.omni_range = 4.1
	parent.add_child(light)
	match style:
		"cottage", "inn", "hall":
			var carpet := B.world_surface("cloth", "#a07855" if style == "hall" else "#8f6248")
			var center := Vector3(at.x + 0.05, 0.047, at.z + 0.22)
			B.box(parent, center, Vector3(2.2, 0.014, 2.07), carpet)
			for offset in [-0.94, 0.94]:
				B.box(parent, center + Vector3(offset, 0.013, 0), Vector3(0.08, 0.012, 1.89), cloth)
		"smithy", "mill", "market":
			var at_floor := Vector3(at.x + 0.32, 0.035, at.z - entry_side * 1.13)
			var crate := Furniture.prop(parent, "qprop_crate_wooden", at_floor, Vector3(0.77, 0.57, 0.64), 0.12, true)
			if crate == null: return
			var good := "resource_iron_bars_stack_small" if style == "smithy" else "qprop_bag" if style == "mill" else "kaykit_rope_bundle_a"
			Details.place(parent, good, at_floor + Vector3(0.02, 0.56, 0), Vector3(0.48, 0.18, 0.46), Vector3(0, 0.28, 0))
		"bakery":
			var bench_side := at + Vector3(0.3, 0, -entry_side * 1.21)
			B.cyl(parent, bench_side + Vector3.UP * 0.22, 0.29, 0.44, wood, true)
			Details.place(parent, "qprop_bag", bench_side + Vector3.UP * 0.44, Vector3(0.45, 0.42, 0.44), Vector3(0, 0.31, 0))

static func _inn_bunk(parent: Node3D, width: float, depth: float, wood: Material, cloth: Material, plan) -> void:
	var near_wall := width * 0.5 - 0.91
	var at: Vector3 = plan.place([
		Vector2(near_wall, -depth * 0.5 + 1.48), Vector2(near_wall, -depth * 0.27),
		Vector2(-near_wall, -depth * 0.5 + 1.48)
	], Rect2(-0.73, -1.19, 1.46, 2.83))
	if not at.is_finite(): return
	var bunk := Node3D.new()
	bunk.name = "GuestBunk"
	bunk.position = at
	parent.add_child(bunk)
	Furniture.prop(bunk, "qprop_bed_twin2", Vector3.ZERO, Vector3(1.24, 0.93, 2.23), 0, true)
	B.box(bunk, Vector3(-0.01, 0.91, 0.48), Vector3(1.09, 0.065, 0.62), cloth)
	var bag := Furniture.prop(bunk, "qprop_bag", Vector3(-0.37, 0, 1.4), Vector3(0.39, 0.47, 0.36), 0.25, true)
	if bag != null: bag.name = "GuestsTravelBag"
	B.box(bunk, Vector3(0.51, 1.38, 1.28), Vector3(0.075, 2.75, 0.075), wood, true)
	B.box(bunk, Vector3(0.5, 2.28, 1.29), Vector3(0.1, 0.82, 0.064), cloth)

static func _wall_objects(wall: Node3D, style: String, wood: Material, cloth: Material, trim: Material) -> void:
	B.beveled_box(wall, Vector3(0, 0.24, 0.09), Vector3(1.5, 0.12, 0.34), wood)
	for edge in [-0.55, 0.55]:
		B.branch(wall, Vector3(edge, -0.14, 0.05), Vector3(edge, 0.18, 0.25), 0.045, wood, 1)
	var shelf_items: Array = {
		"cottage": ["qprop_pot_1", "kaykit_journal_closed", "qprop_vase_2"],
		"bakery": ["qprop_bag", "qprop_pot_1_lid", "treat_bread"],
		"smithy": ["resource_iron_bars_stack_small", "qprop_bucket_metal", "kaykit_rope_bundle_a"],
		"market": ["qprop_bottle_1", "qprop_bag", "kaykit_map_rolled"],
		"inn": ["qprop_table_plate", "interior_mdvl_interiors_pot_01", "qprop_bottle_1"],
		"hall": ["qprop_book_stack_1", "qprop_bookgroup_small_3", "interior_mdvl_interiors_candle_01"],
		"mill": ["qprop_bag", "qprop_pot_1", "zappy_bowl_04"],
	}[style]
	for i in shelf_items.size():
		Details.place(wall, shelf_items[i], Vector3((i - 1) * 0.46, 0.3, 0.1), Vector3(0.28, 0.26, 0.24), Vector3(0, i * 0.21, 0))
	if style in ["cottage", "bakery", "inn"]:
		_hanging_cloth(wall, -0.43, cloth, trim)
		_hanging_cloth(wall, 0.24, B.world_surface("cloth", "#b7a985"), trim)
	elif style == "smithy":
		Details.place(wall, "kaykit_hammer", Vector3(-0.3, -0.56, 0.12), Vector3(0.28, 0.55, 0.12), Vector3(0, 0, -0.12))
		Details.place(wall, "kaykit_pickaxe", Vector3(0.26, -0.49, 0.12), Vector3(0.37, 0.47, 0.12), Vector3(0, 0, 0.25))
	else:
		for i in 3:
			var note := B.box(wall, Vector3((i - 1) * 0.28, -0.14 - 0.03 * i, 0.088), Vector3(0.24, 0.32, 0.022), B.mat("#c8b18a"))
			note.rotation.z = float(i - 1) * 0.14
			for line in 3:
				B.box(note, Vector3(0, (line - 1) * 0.17, 0.58), Vector3(0.62, 0.042, 0.12), B.mat("#695741"))

static func _hanging_cloth(wall: Node3D, x: float, cloth: Material, trim: Material) -> void:
	B.cyl(wall, Vector3(x, 0.075, 0.1), 0.043, 0.12, trim).rotation.x = PI * 0.5
	for fold in 5:
		var length := 0.56 - 0.015 * fold
		var strip := B.box(wall, Vector3(x + (fold - 2) * 0.067, 0.026 - length * 0.5, 0.128 + 0.014 * (fold % 2)), Vector3(0.073, length, 0.026), cloth)
		strip.rotation.z = -0.07 + 0.034 * fold

static func _workstation(work: Node3D, style: String, wood: Material, cloth: Material, metal: Material, chair: bool) -> void:
	var surface := 0.79
	if style == "smithy" or style == "mill":
		B.box(work, Vector3(0, 0.76, 0), Vector3(1.55, 0.11, 0.8), wood, true)
		for edge in [-0.59, 0.59]:
			B.box(work, Vector3(edge, 0.36, 0), Vector3(0.17, 0.72, 0.63), wood, true)
		surface = 0.82
	else:
		Furniture.prop(work, "qprop_table_large", Vector3.ZERO, Vector3(1.53, surface, 0.84), 0, true)
	match style:
		"cottage", "inn":
			work.name = "MealInProgress" if style == "cottage" else "TavernTable"
			if chair: Furniture.prop(work, "qprop_chair_1", Vector3(0, 0, 0.87), Vector3(0.5, 0.84, 0.52), PI, true)
			B.box(work, Vector3(0, surface + 0.007, 0), Vector3(1.29, 0.015, 0.54), cloth)
			for side in [-0.43, 0.38]:
				Details.place(work, "qprop_table_plate", Vector3(side, surface + 0.02, 0.03), Vector3(0.3, 0.045, 0.27))
				Details.place(work, "treat_bread_roll", Vector3(side + 0.02, surface + 0.06, 0.02), Vector3(0.165, 0.08, 0.13))
			Details.place(work, "qprop_bottle_1", Vector3(0.05, surface + 0.02, -0.2), Vector3(0.14, 0.34, 0.14))
			Details.place(work, "interior_mdvl_interiors_candle_01", Vector3(-0.12, surface + 0.02, -0.17), Vector3(0.1, 0.22, 0.1))
		"bakery":
			work.name = "BakersPrepTable"
			Details.place(work, "qprop_bag", Vector3(-0.52, surface, -0.13), Vector3(0.34, 0.38, 0.32))
			Details.place(work, "zappy_bowl_04", Vector3(-0.08, surface, -0.12), Vector3(0.35, 0.13, 0.34))
			B.box(work, Vector3(0.41, surface + 0.027, 0.06), Vector3(0.49, 0.054, 0.52), wood)
			for roll in 3:
				Details.place(work, "treat_bread_roll", Vector3(0.25 + roll * 0.16, surface + 0.055, 0.11), Vector3(0.14, 0.09, 0.13))
			B.cyl(work, Vector3(0.4, surface + 0.086, -0.17), 0.045, 0.41, wood).rotation.z = PI * 0.5
		"smithy":
			work.name = "SmithsRepairBench"
			Details.place(work, "kaykit_blueprint_stacked", Vector3(0.18, surface, 0.04), Vector3(0.62, 0.031, 0.47))
			Details.place(work, "resource_iron_bars_stack_small", Vector3(-0.42, surface, -0.095), Vector3(0.45, 0.15, 0.4))
			Details.place(work, "kaykit_hammer", Vector3(0.39, surface + 0.037, -0.04), Vector3(0.35, 0.12, 0.36), Vector3(PI * 0.5, 0, 0))
			for i in 3:
				B.cyl(work, Vector3(-0.09 + i * 0.12, surface + 0.018, 0.23), 0.046, 0.035, metal)
		_:
			work.name = "SortingAndPacking" if style == "market" else "GrainWeighingBench"
			Details.place(work, "kaykit_journal_closed", Vector3(0.29, surface, 0.08), Vector3(0.38, 0.08, 0.32))
			Details.place(work, "qprop_bag", Vector3(-0.49, surface, -0.05), Vector3(0.29, 0.34, 0.33))
			Details.place(work, "zappy_bowl_04", Vector3(-0.11, surface, -0.17), Vector3(0.27, 0.11, 0.28))
