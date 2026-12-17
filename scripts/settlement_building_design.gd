extends RefCounted

const B = preload("res://scripts/build.gd")
const Details = preload("res://scripts/household_details.gd")
const Character = preload("res://scripts/building_character.gd")

static func frontage(house: Node3D, width: float, depth: float, region: int, identity: String, detail: bool) -> void:
	var purpose := str(house.get_meta("purpose", "home"))
	var style := Character.profile(purpose)
	var art := Node3D.new()
	art.name = "RegionalBuildingFront"
	art.position.z = depth * 0.5
	house.add_child(art)
	var trim_name := str(house.get_meta("settlement_timber_color"))
	var trim := B.world_surface("stone" if region in [12, 15] else "timber", trim_name)
	var wall := B.world_surface("stone" if region == 12 else "plaster", str(house.get_meta("settlement_wall_color")))
	var roof := B.world_surface("stone", str(house.get_meta("settlement_roof_color")))
	var accent := _accent(region, identity)
	var glass := B.mat(accent, 0.16, 0.17)
	var offset := width * 0.32
	var span := clampf(width * 0.29, 1.05, 2.05)
	match style:
		"cottage":
			if width >= 7.0 and region in [9, 11] and not identity.begins_with("frostharbor"):
				for side in [-1, 1]:
					_bay(art, Vector3(side * offset, 3.36, 0.26), span, 1.22, wall, trim, roof, glass, region, detail)
			else:
				_bay(art, Vector3(-offset, 3.38, 0.15), span, 0.9, wall, trim, roof, glass, region, detail)
		"market", "bakery":
			_bay(art, Vector3(0, 3.36, 0.29), width * 0.78, 1.15, wall, trim, roof, glass, region, detail)
			if detail:
				var stand := Vector3(offset * (-1 if style == "bakery" else 1), 1.17, 0.62)
				B.box(art, stand, Vector3(span, 0.13, 0.49), trim, true)
				for slot in range(3):
					var item := "treat_bread_roll" if style == "bakery" else "qprop_pot_1"
					Details.place(art, item, stand + Vector3((slot - 1) * span * 0.25, 0.065, 0.06), Vector3(0.23, 0.21, 0.21))
		"hall", "inn":
			_bay(art, Vector3(0, 4.02 if style == "hall" else 3.87, 0.4), minf(width * 0.55, 4.8), 1.54 if style == "hall" else 1.23, wall, trim, roof, glass, region, detail)
		"smithy", "mill":
			_bay(art, Vector3(0, 3.83, 0.41), span, 0.9, trim, trim, roof, B.mat("#383832"), region, detail)
			if detail:
				B.box(art, Vector3(0, 3.58, 0.68), Vector3(span * 0.93, 0.095, 0.07), B.mat("#888470", 0.55))
	B.merge_colored(art)
	house.set_meta("regional_building_design", region)

static func _bay(parent: Node3D, at: Vector3, width: float, height: float, panel: Material, trim: Material, roof: Material, glass: Material, region: int, detail: bool) -> void:
	var bay := Node3D.new()
	bay.position = at
	parent.add_child(bay)
	B.box(bay, Vector3.ZERO, Vector3(width, height, 0.5), panel, detail)
	B.box(bay, Vector3(0, -height * 0.5 + 0.06, 0.058), Vector3(width + 0.16, 0.13, 0.59), trim)
	var pane := Vector3(0, 0.03, 0.267)
	B.box(bay, pane, Vector3(width * 0.72, height * 0.54, 0.045), trim)
	if region == 15:
		for side in [-1, 0, 1]:
			B.facet(bay, pane + Vector3(side * width * 0.21, 0, 0.043), Vector3(width * 0.19, height * 0.47, 0.07), glass)
	else:
		B.box(bay, pane + Vector3(0, 0, 0.031), Vector3(width * 0.65, height * 0.47, 0.04), glass)
		for side in [-1, 0, 1]:
			B.box(bay, pane + Vector3(side * width * 0.22, 0, 0.061), Vector3(0.048, height * 0.51, 0.058), trim)
	if region == 12:
		B.box(bay, Vector3(0, height * 0.5, 0.045), Vector3(width + 0.26, 0.19, 0.67), roof, detail)
		return
	var half := width * 0.5 + 0.11
	var rise := minf(0.75, width * 0.27)
	for side in [-1, 1]:
		var board := B.box(bay, Vector3(side * half * 0.5, height * 0.5 + rise * 0.5, 0.025), Vector3(Vector2(half, rise).length() + 0.11, 0.12, 0.75), roof, detail)
		board.rotation.z = -side * atan2(rise, half)
	var cap: Array[PackedVector3Array] = [PackedVector3Array([
		Vector3(-half, height * 0.5, 0.3), Vector3(0, height * 0.5 + rise, 0.3), Vector3(half, height * 0.5, 0.3)])]
	B.mesh(bay, B._flat_geometry(cap), panel)

static func room(level: Node3D, house: Node3D, width: float, depth: float, plan) -> void:
	var region := int(house.get_meta("regional_building_design"))
	var identity := str(house.get_meta("plot_id"))
	var style := Character.profile(str(house.get_meta("purpose", "home")))
	var decor := Node3D.new()
	decor.name = "RegionalRoomDetails"
	level.add_child(decor)
	var wood := B.world_surface("timber", str(house.get_meta("settlement_timber_color")))
	var textile := B.world_surface("cloth", _accent(region, identity))

	for side in [-1, 1]:
		var x: float = side * (width * 0.5 - 0.19)
		var z: float = side * depth * 0.17
		B.box(decor, Vector3(x, 2.08, z), Vector3(0.06, 0.57, 0.61), textile)
		B.box(decor, Vector3(x, 2.38, z), Vector3(0.1, 0.052, 0.78), wood)

	var edge := width * 0.5 - 0.6
	var at: Vector3 = plan.place([
		Vector2(-edge, -depth * 0.3), Vector2(edge, -depth * 0.3),
		Vector2(-edge, depth * 0.28), Vector2(edge, depth * 0.28)
	], Rect2(-0.3, -0.48, 0.6, 0.96))
	if at.is_finite():
		var rack := Node3D.new()
		rack.name = "SuppliesAtTheWall"
		rack.position = at
		rack.rotation.y = -signf(at.x) * PI * 0.5
		decor.add_child(rack)
		B.box(rack, Vector3(0, 0.28, 0), Vector3(0.92, 0.56, 0.51), wood, true)
		var goods: Array = {
			"cottage": ["qprop_bag", "qprop_pot_1"], "inn": ["qprop_table_plate", "qprop_bottle_1"],
			"market": ["kaykit_rope_bundle_a", "qprop_bag"], "bakery": ["qprop_bag", "treat_bread"],
			"mill": ["qprop_bag", "zappy_bowl_04"], "smithy": ["resource_iron_bars_stack_small", "qprop_bucket_metal"],
			"hall": ["qprop_book_stack_1", "kaykit_journal_closed"]
		}[style]
		for i in range(goods.size()):
			Details.place(rack, goods[i], Vector3((i - 0.5) * 0.39, 0.56, 0.02), Vector3(0.31, 0.24, 0.32))
	B.merge_colored(decor)

static func _accent(region: int, identity: String) -> String:
	if identity.begins_with("frostharbor"): return "#89b6bd"
	var shades: Array = {
		9: ["#667e69", "#9b6e51"], 10: ["#77ad9f", "#d68da8"], 11: ["#8c705a", "#7b9277"],
		12: ["#6f9792", "#aa775b"], 15: ["#9b8db8", "#89c0c4"]
	}.get(region, ["#8e8676", "#889a8c"])
	return shades[posmod(hash(identity), shades.size())]
