extends RefCounted

const B = preload("res://scripts/build.gd")
const Props = preload("res://scripts/world_overhaul.gd")
const Shared = preload("res://scripts/alderhaven_masterplan.gd")

static func dress(life) -> void:
	var stall_count := 0
	for point in [Vector2(-35, 10), Vector2(-28, 10), Vector2(-20, 12), Vector2(-33, 22), Vector2(-23, 22)]:
		if stall(life, point, stall_count):
			load("res://scripts/settlement_density.gd").worker(life, point + Vector2(0, -1.2), stall_count)
			stall_count += 1
	life.set_meta("new_market_count", stall_count)
	life.picnic(Vector2(-39, 17))
	life.picnic(Vector2(-14, 19))
	for p in [Vector2(39, 5), Vector2(39, 17), Vector2(47, 21), Vector2(55, 17), Vector2(57, 4), Vector2(58, 10),
		Vector2(46, -4), Vector2(51, -2), Vector2(52, 26), Vector2(-10, 30), Vector2(-43, 31), Vector2(8, -23)]:
		palm(life, p)
	for p in [Vector2(40, 10), Vector2(42, 21), Vector2(55, 21), Vector2(54, 1), Vector2(38, 21), Vector2(-14, 12)]:
		life.prop("qprop_pot_1", p, Vector3(0.95, 1.1, 0.87))
	for p in [Vector2(37, 14), Vector2(52, 23), Vector2(58, 13)]:
		life.prop("qprop_bench", p, Vector3(2.1, 0.65, 0.54), PI / 2)
	life.prop("small_cart_1_a", Vector2(-73, -26), Vector3(2.8, 1.7, 3.1), -0.2)
	for p in [Vector2(-72, -31), Vector2(-69, -34), Vector2(-67, -33)]:
		life.prop("qprop_bag", p, Vector3(0.9, 1.0, 0.9))
	for p in [Vector2(-65, -28), Vector2(-76, -32)]:
		pack_camel(life, p)
	for p in [Vector2(15, -30), Vector2(5, -38), Vector2(11, -42)]:
		life.prop("qprop_pot_1", p, Vector3(0.92, 0.85, 0.9))

static func stall(life, point: Vector2, index: int) -> bool:
	var footprint := Vector2(4.9, 4)
	if not life.clear_spot(point, footprint): return false
	var stand := Node3D.new()
	stand.name = "SunspireBazaarStall_%d" % index
	stand.position = life.ground(point)
	life.add_child(stand)
	var timber := B.world_surface("timber", "#75503b")
	var linen := B.world_surface("cloth", "#dec698")
	var band := B.world_surface("cloth", ["#326a72", "#a55c43", "#64845c"][index % 3])
	for x in [-2.12, 2.12]:
		for z in [-1.72, 1.72]:
			B.box(stand, Vector3(x, 1.48, z), Vector3(0.16, 2.96, 0.16), timber, true)
	for i in range(9):
		var x := float(i - 4) * 0.51
		B.box(stand, Vector3(x, 2.94, 0), Vector3(0.515, 0.085, 3.64), band if i % 2 == 0 else linen)
		B.box(stand, Vector3(x, 2.82, 1.79), Vector3(0.515, 0.24, 0.08), band if i % 2 == 0 else linen)
	Props.fit(stand, "qprop_table_large", Vector3(0, 0, 0.4), Vector3(3.45, 0.84, 1.16))
	var stock := ["treat_bread_roll", "qprop_pot_1", "qprop_farmcrate_apple", "qprop_bag", "qprop_pot_1_lid"]
	for x in [-1.0, 0.0, 1.0]:
		Props.fit(stand, stock[index % stock.size()], Vector3(x, 0.84, 0.4), Vector3(0.62, 0.31, 0.49))
	life.placements.append({"p": point, "size": footprint, "asset": "sunspire_stall"})
	return true

static func palm(life, p: Vector2) -> void:
	var footprint := Vector2(1.8, 1.8)
	if not life.clear_spot(p, footprint): return
	var tree := Node3D.new()
	tree.name = "OasisDatePalm"
	tree.position = life.ground(p)
	life.add_child(tree)
	var h := 5.3 + 0.55 * sin(p.x)
	var top := Vector3(0.45, h, 0.16)
	var bark := B.world_surface("timber", "#806143")
	B.branch(tree, Vector3(0, -0.12, 0), Vector3(0.08, h * 0.45, 0), 0.28, bark, 0.8)
	B.branch(tree, Vector3(0.08, h * 0.45, 0), top, 0.22, bark, 0.67)
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.22
	trunk.height = h - 0.3
	B.solid(tree, Vector3(0.12, trunk.height * 0.5, 0), trunk).set_meta("climbable", true)
	for i in range(9):
		var angle := TAU * i / 9.0
		var outward := Vector3(cos(angle), 0, sin(angle))
		var across := Vector3(-outward.z, 0, outward.x) * 0.31
		var mid := top + outward * 1.45 + Vector3.UP * (0.45 if i % 2 else 0.76)
		var tip := top + outward * (2.7 if i % 2 else 3.1) - Vector3.UP * 0.7
		var blade := B._flat_geometry([
			PackedVector3Array([top, mid + across, mid]),
			PackedVector3Array([top, mid, mid - across]),
			PackedVector3Array([mid, mid + across, tip]),
			PackedVector3Array([mid, tip, mid - across])
		])
		var foliage := B.mat("#648b48" if i % 2 else "#839952")
		foliage.cull_mode = BaseMaterial3D.CULL_DISABLED
		B.mesh(tree, blade, foliage)
	life.placements.append({"p": p, "size": footprint, "asset": "date_palm"})

static func pack_camel(life, p: Vector2) -> void:
	var footprint := Vector2(2.2, 3.4)
	if not life.clear_spot(p, footprint): return
	var camel: Node3D = preload("res://scripts/roadlife_art.gd").mount(life, true).root
	camel.name = "CaravanCamel"
	camel.position = life.ground(p)
	camel.rotation.y = 1.32
	for side in [-1, 1]:
		Props.fit(camel, "qprop_bag", Vector3(side * 0.52, 1.3, -0.1), Vector3(0.48, 0.54, 0.48))
	life.placements.append({"p": p, "size": footprint, "asset": "caravan_camel"})

static func furnish(house: Node3D, width: float, depth: float, purpose: String) -> void:
	var stone := B.world_surface("stone", "#b37f59")
	var timber := B.world_surface("timber", "#714a31")
	var rear := -depth * 0.5 + 0.29
	var screen := Node3D.new()
	screen.name = "CarvedSunScreen"
	screen.position = Vector3(0, 0, rear)
	house.add_child(screen)
	for x in [-1.06, 1.06]:
		B.box(screen, Vector3(x, 1.48, 0), Vector3(0.12, 1.65, 0.13), timber)
	for y in [0.67, 2.3]:
		B.box(screen, Vector3(0, y, 0), Vector3(2.18, 0.12, 0.14), timber)
	for i in range(11):
		var x := float(i - 5) * 0.2
		B.box(screen, Vector3(x, 1.48, 0), Vector3(0.07, 1.57, 0.1), timber)
	for y in [1.06, 1.48, 1.91]:
		B.box(screen, Vector3(0, y, 0), Vector3(2.0, 0.065, 0.1), timber)
	Props.fit(house, "qprop_pot_1", Vector3(width * 0.32, 0.04, rear + 0.6), Vector3(0.65, 0.68, 0.65))
	if purpose == "bakery":
		var oven := Node3D.new()
		oven.name = "FlatbreadOven"
		oven.position = Vector3(width * 0.29, 0.04, rear + 1.55)
		house.add_child(oven)
		B.cyl(oven, Vector3(0, 0.28, 0), 0.79, 0.56, stone, true)
		B.ball(oven, Vector3(0, 0.64, 0), Vector3(1.56, 1.14, 1.55), stone)
		B.box(oven, Vector3(0, 0.72, 0.72), Vector3(0.61, 0.33, 0.15), B.mat("#4f3125"))
		B.flame(oven, Vector3(0, 0.61, 0.76), Vector3(0.36, 0.25, 0.09))
	if purpose == "workshop":
		Shared.compact_forge(house, width - 0.4, depth - 0.4)
		var station = load("res://scripts/locations.gd").interaction(house, "sunspire_forge", "workbench", "Use the copperworker’s forge", Vector3(0, 0.1, -depth * 0.5 + 2.7))
		station.set_meta("station", "forge"); station.add_to_group("forge")
