extends Node3D

const B = preload("res://scripts/build.gd")
const Ring = preload("res://scripts/entrance_ring.gd")
const LEVEL_ORIGIN := Vector3(0, -4096, 0)
const HEIGHT := 3.75

var house: Node3D
var level: Node3D
var contents: Node3D
var doorstep := Vector3.INF
var vendor: Node3D
var vendor_return := {}

static func seal(building: Node3D, width: float, depth: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(width - 0.2, 3.32, depth - 0.2)
	var seal_body := B.solid(building, Vector3(0, 1.6, 0), shape)
	seal_body.name = "ExteriorShellBlocker"
	seal_body.add_to_group("building_door_blocker")
	seal_body.set_meta("building_frame", NodePath(".."))
	building.set_meta("separate_interior", true)
	building.get_node("BuildingEntry").set_meta("settlement_room_entry", true)
	var old_exit := building.get_node("BuildingExit") as Node3D
	old_exit.remove_from_group("interactable")
	old_exit.hide()

func contains(point: Vector3) -> bool:
	if not is_instance_valid(level): return false
	var local := point - LEVEL_ORIGIN
	return absf(local.x) < 36.0 and absf(local.z) < 36.0 and local.y > -2.0 and local.y < 12.0

func open(building: Node3D, entered_from: Vector3) -> Vector3:
	if is_instance_valid(level): return Vector3.INF
	contents = building.get_node_or_null("HouseholdInterior") as Node3D
	if contents == null: return Vector3.INF
	house = building
	doorstep = entered_from
	level = Node3D.new()
	level.name = "HouseInteriorLevel"
	level.position = LEVEL_ORIGIN
	add_child(level)
	var rear := house.to_local(entered_from).z < 0
	var direction := -1.0 if rear else 1.0
	var width := float(house.get_meta("building_width", 7.0))
	var depth := float(house.get_meta("building_depth", 7.0))
	_build_shell(width, depth, direction)
	contents.reparent(level, false)
	contents.show()
	contents.process_mode = Node.PROCESS_MODE_INHERIT
	var planner = preload("res://scripts/room_furniture_plan.gd")
	var plan = planner.new(level, contents, width, depth)
	if house.has_meta("separate_room_vendor"):
		var at := _vendor_standing(house.get_meta("shop_layout"))
		plan.reserve(Rect2(at.x - 0.34, at.z - 0.57, 0.68, 1.14))
	if house.has_meta("scholar_workspace"):
		plan.reserve(house.get_meta("scholar_workspace"))
	var purpose := str(house.get_meta("purpose", "home"))
	preload("res://scripts/building_character.gd").inside(level, width, depth, purpose, str(house.get_meta("plot_id", "")), direction, plan, contents)
	preload("res://scripts/room_daily_routine.gd").dress(level, house, width, depth, direction)
	if house.has_meta("regional_building_design"):
		preload("res://scripts/settlement_building_design.gd").room(level, house, width, depth, plan)
	var concept := str(house.get_meta("building_concept", ""))
	if not concept.is_empty():
		var apron = planner.new(level, contents, width, depth)
		for footprint in planner.floor_obstacles(level, level.get_node("DailyLife")):
			apron.reserve(footprint)
		load("res://scripts/medieval_building_concepts.gd").room(level, width, depth, concept, apron)
	_move_vendor()
	var arrival := Vector3(0, 0.2, direction * (depth * 0.5 - 1.63))
	var exit := Node3D.new()
	exit.name = "ReturnToStreet"
	exit.position = arrival + Vector3(0, 0, 0.45 * direction)
	exit.set_meta("id", str(house.get_meta("plot_id", "")) + "_interior_exit")
	exit.set_meta("kind", "entrance")
	exit.set_meta("label", "Leave " + str(house.get_meta("building_title", "building")))
	exit.set_meta("settlement_room_exit", true)
	exit.set_meta("ring_ground_offset", -0.165)
	exit.add_to_group("interactable")
	level.add_child(exit)
	Ring.build_marker(exit)
	return level.to_global(arrival)

func close() -> void:
	if not is_instance_valid(level): return
	if is_instance_valid(vendor) and is_instance_valid(vendor_return.get("parent")):
		vendor.reparent(vendor_return.parent, false)
		vendor.transform = vendor_return.frame
		vendor.route = vendor_return.route
		vendor.work_target = vendor_return.target
		vendor.counter_task = Vector3.INF
		vendor.hide()
		vendor.process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(house) and is_instance_valid(contents):
		contents.reparent(house, false)
		contents.hide()
		contents.process_mode = Node.PROCESS_MODE_DISABLED
	remove_child(level)
	level.queue_free()
	level = null
	house = null
	contents = null
	vendor = null
	vendor_return.clear()
	doorstep = Vector3.INF

func _move_vendor() -> void:
	if not house.has_meta("separate_room_vendor"): return
	var bound: Variant = house.get_meta("separate_room_vendor")
	if not bound is WeakRef: return
	vendor = bound.get_ref()
	if not is_instance_valid(vendor): return
	vendor_return = {"parent": vendor.get_parent(), "frame": vendor.transform, "route": vendor.route, "target": vendor.work_target}
	vendor.reparent(level, false)
	var layout: Dictionary = house.get_meta("shop_layout")

	var counter: Vector3 = layout.counter
	vendor.position = _vendor_standing(layout)
	vendor.work_target = layout.customer
	vendor.counter_task = counter + Vector3(-0.2, 0.94, -0.11)
	vendor.route = PackedVector3Array([vendor.position + Vector3(0, 0, -0.23), vendor.position + Vector3(0, 0, 0.23)])
	vendor.rotation.y = PI * 0.5
	vendor.process_mode = Node.PROCESS_MODE_INHERIT
	vendor.show()

func _vendor_standing(layout: Dictionary) -> Vector3:
	var standing: Vector3 = layout.keeper
	standing.x = maxf(standing.x, layout.counter.x - float(layout.counter_size.x) * 0.5 - 0.5)
	return standing

func _build_shell(width: float, depth: float, direction: float) -> void:
	var wall := B.world_surface("plaster", str(house.get_meta("settlement_wall_color", "#a89679")))
	var beams := B.world_surface("timber", str(house.get_meta("settlement_timber_color", "#584536")))
	var stone := B.world_surface("stone", "#7c7164")
	var purpose := str(house.get_meta("purpose", "home"))
	var floor_material: Material = stone
	match purpose:
		"workshop", "smith_shop", "mill": floor_material = stone
		"bakery": floor_material = B.world_surface("stone", "#b49069")
		"library", "civic", "hall": floor_material = B.world_surface("timber", "#775e4c")
		_: floor_material = B.world_surface("timber", "#957859")
	var height := HEIGHT + (0.65 if purpose in ["library", "civic", "hall"] else 0.0)
	B.box(level, Vector3(0, -0.1, 0), Vector3(width, 0.26, depth), floor_material, true).name = "InteriorFloor"
	B.box(level, Vector3(0, height, 0), Vector3(width, 0.24, depth), beams, true).name = "InteriorCeiling"
	for side in [-1, 1]:
		B.box(level, Vector3(side * width * 0.5, height * 0.5, 0), Vector3(0.25, height, depth), wall, true)
		B.box(level, Vector3(0, height * 0.5, side * depth * 0.5), Vector3(width, height, 0.24), wall, true)
		B.box(level, Vector3(side * (width * 0.5 - 0.15), 0.25, 0), Vector3(0.1, 0.45, depth - 0.25), beams)
		B.box(level, Vector3(0, 0.25, side * (depth * 0.5 - 0.15)), Vector3(width - 0.25, 0.45, 0.1), beams)
	for z in [-0.34, 0.0, 0.34]:
		B.box(level, Vector3(0, height - 0.19, z * depth), Vector3(width - 0.2, 0.26, 0.24), beams)
	var door := B.world_surface("timber", "#554235")
	B.box(level, Vector3(0, 1.2, direction * (depth * 0.5 - 0.15)), Vector3(1.46, 2.4, 0.16), door)
	for x in [-0.79, 0.79]:
		B.box(level, Vector3(x, 1.22, direction * (depth * 0.5 - 0.19)), Vector3(0.17, 2.48, 0.17), beams)
	B.box(level, Vector3(0, 2.46, direction * (depth * 0.5 - 0.19)), Vector3(1.75, 0.19, 0.21), beams)
	B.ball(level, Vector3(0.49, 1.1, direction * (depth * 0.5 - 0.27)), Vector3(0.12, 0.12, 0.1), B.mat("#b69b56", 0.5))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.75, 0.3)
	lamp.light_color = Color("#ffd8ac")
	lamp.light_energy = 1.75
	lamp.omni_range = maxf(width, depth)
	lamp.shadow_enabled = false
	level.add_child(lamp)
	B.merge_colored(level)
