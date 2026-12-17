extends RefCounted

const B = preload("res://scripts/build.gd")

static func profile(purpose: String) -> String:
	match purpose:
		"smith_shop", "workshop": return "smithy"
		"bakery": return "bakery"
		"stores", "merchant_shop": return "market"
		"inn": return "inn"
		"library", "civic", "hall": return "hall"
		"mill": return "mill"
		_: return "cottage"

static func outside(house: Node3D, width: float, depth: float, detail: bool) -> void:
	var style := profile(str(house.get_meta("purpose", "home")))
	house.set_meta("building_form", style)
	var front := depth * 0.5
	var trim := B.world_surface("timber", str(house.get_meta("settlement_timber_color", "#6b5241")))
	var stone := B.world_surface("stone", str(house.get_meta("settlement_foundation_color", "#a19982")))
	var iron := B.mat("#494c50", 0.55)
	var facade := Node3D.new()
	facade.name = "BuildingFrontage"
	house.add_child(facade)
	match style:
		"smithy", "bakery":
			var chimney_x := width * 0.34
			var height := 5.4 if style == "smithy" else 4.8
			B.box(facade, Vector3(chimney_x, height * 0.5, -depth * 0.28), Vector3(0.85, height, 0.81), stone, detail)
			B.box(facade, Vector3(chimney_x, height + 0.08, -depth * 0.28), Vector3(1.05, 0.2, 1.02), iron if style == "smithy" else stone, detail)
			if style == "bakery":
				var canopy := B.world_surface("cloth", "#a35f47")
				for strip in 5:
					var at := Vector3((strip - 2) * minf(width * 0.13, 0.52), 2.72, front + 0.4)
					B.box(facade, at, Vector3(minf(width * 0.13, 0.52), 0.15, 0.95), canopy if strip % 2 == 0 else B.world_surface("cloth", "#e6c58d"), detail)
			else:
				B.box(facade, Vector3(0, 2.7, front + 0.17), Vector3(width - 0.32, 0.21, 0.34), iron, detail)
				for side in [-1, 1]:
					B.box(facade, Vector3(side * 1.27, 1.49, front + 0.19), Vector3(0.25, 2.82, 0.32), stone, detail)
			if detail:
				var hanging := 0.32 * width
				B.box(facade, Vector3(hanging, 2.17, front + 0.28), Vector3(0.5, 0.53, 0.13), iron if style == "smithy" else trim)
				if style == "smithy":
					B.box(facade, Vector3(hanging, 2.18, front + 0.36), Vector3(0.36, 0.09, 0.08), B.mat("#b9b3a0", 0.4))
				else:
					B.ball(facade, Vector3(hanging, 2.18, front + 0.37), Vector3(0.34, 0.22, 0.09), B.mat("#d5a463"))
		"market", "inn":
			var awning_width := minf(width - 0.2, 5.2)
			var overhang := 1.18 if style == "market" else 1.55
			var accent := B.world_surface("cloth", "#426e62" if style == "market" else "#904f41")
			var awning := B.box(facade, Vector3(0, 2.8, front + overhang * 0.45), Vector3(awning_width, 0.16, overhang), accent, detail)
			awning.rotation.x = 0.1
			if detail:
				for side in [-1, 1]:
					var x: float = side * (awning_width * 0.5 - 0.09)
					B.box(facade, Vector3(x, 1.35, front + overhang * 0.78), Vector3(0.15, 2.7, 0.15), trim, true)
					B.box(facade, Vector3(side * (width * 0.5 - 0.88), 0.25, front + 0.34), Vector3(1.01, 0.5, 0.47), trim, true)
				for stripe in 5:
					B.box(facade, Vector3((stripe - 2) * awning_width / 5.0, 2.71, front + overhang * 0.94), Vector3(awning_width / 10.0, 0.34, 0.08), B.world_surface("cloth", "#c3ab74"))
		"hall":
			B.box(facade, Vector3(0, 3.42, front + 0.18), Vector3(width - 0.28, 0.48, 0.42), stone, detail)
			for side in [-1, 1]:
				B.cyl(facade, Vector3(side * minf(1.56, width * 0.26), 1.57, front + 0.28), 0.2, 3.08, stone, detail)
				B.box(facade, Vector3(side * minf(1.56, width * 0.26), 0.18, front + 0.28), Vector3(0.6, 0.34, 0.62), stone, detail)
		"mill":
			B.box(facade, Vector3(0, 2.63, front + 0.19), Vector3(width - 0.4, 0.33, 0.36), trim, detail)
		_:
			if detail:
				for side in [-1, 1]:
					var x: float = side * maxf(1.62, width * 0.32)
					B.box(facade, Vector3(x, 0.87, front + 0.34), Vector3(0.87, 0.24, 0.41), trim, true)
					B.box(facade, Vector3(x, 0.98, front + 0.34), Vector3(0.78, 0.07, 0.32), B.mat("#574d3b"))
					for flower in 3:
						B.facet(facade, Vector3(x + (flower - 1) * 0.24, 1.11, front + 0.32), Vector3(0.16, 0.21, 0.16), B.mat("#e5ba75" if flower == 1 else "#84995c"))
	if detail:
		preload("res://scripts/building_fronts.gd").detail(house, style, width, depth, str(house.get_meta("settlement_timber_color", "#6b5241")))
	B.merge_colored(facade)

static func inside(room: Node3D, width: float, depth: float, purpose: String, identity: String, entry_side: float, plan, contents: Node3D) -> void:
	var style := profile(purpose)
	var accent := B.world_surface("cloth", {"smithy": "#754339", "bakery": "#9e654c", "market": "#557971", "inn": "#91583d", "hall": "#657391"}.get(style, "#797e58"))
	var wood := B.world_surface("timber", "#694e3b")
	var stone := B.world_surface("stone", "#7e7569")
	var detail := Node3D.new()
	detail.name = "RoomCharacter_" + style.capitalize()
	room.add_child(detail)
	var back := -depth * 0.5 + 0.2
	for side in [-1, 1]:
		var x: float = side * (width * 0.5 - 0.5)
		B.box(detail, Vector3(x, 2.65, back), Vector3(0.47, 0.76, 0.06), accent)
		B.box(detail, Vector3(x, 3.01, back + 0.035), Vector3(0.59, 0.08, 0.08), wood)
	var panel := B.world_surface("timber", "#83694f")
	var detail_trim := B.mat("#b49c73")
	for side in [-1, 1]:
		var rail_x: float = side * (width * 0.5 - 0.16)
		B.box(detail, Vector3(rail_x, 0.74, 0), Vector3(0.084, 1.32, depth - 0.25), panel)
		B.box(detail, Vector3(rail_x, 1.43, 0), Vector3(0.15, 0.085, depth - 0.2), wood)
		for bay in [-0.3, 0.3]:
			var window := Node3D.new()
			window.name = "InsetWallNiche"
			window.rotation.y = -side * PI * 0.5
			window.position = Vector3(side * (width * 0.5 - 0.22), 2.26, depth * bay)
			detail.add_child(window)
			B.box(window, Vector3.ZERO, Vector3(0.89, 1.08, 0.1), wood)
			B.box(window, Vector3(0, 0, 0.063), Vector3(0.7, 0.87, 0.06), B.mat("#768d8c", 0.05, 0.08))
			B.box(window, Vector3(0, 0, 0.111), Vector3(0.056, 0.89, 0.058), detail_trim)
			B.box(window, Vector3(0, -0.05, 0.111), Vector3(0.72, 0.05, 0.058), detail_trim)
	if style != "smithy" and style != "mill":
		var length := minf(depth - 1.8, 5.4)
		B.box(detail, Vector3(0, 0.073, 0), Vector3(1.72, 0.012, length), detail_trim)
		B.box(detail, Vector3(0, 0.082, 0), Vector3(1.54, 0.012, length - 0.18), accent)
	preload("res://scripts/lived_in_rooms.gd").furnish(room, style, width, depth, identity, entry_side, plan)
	if style == "bakery" and contents.find_child("FlatbreadOven", true, false) == null:
		var oven_site: Vector3 = plan.place([
			Vector2(width * 0.27, back + 0.73), Vector2(-width * 0.24, back + 0.73),
			Vector2(width * 0.28, back + 1.24)
		], Rect2(-0.74, -0.62, 1.48, 1.31))
		if oven_site.is_finite():
			var oven := Node3D.new()
			oven.name = "MasonryBakeOven"
			oven.position = oven_site
			detail.add_child(oven)
			var brick := B.world_surface("stone", "#916354")
			B.box(oven, Vector3(0, 0.36, 0), Vector3(1.36, 0.72, 1.05), stone, true)
			B.box(oven, Vector3(0, 0.72, 0), Vector3(1.43, 0.13, 1.15), brick)
			B.ball(oven, Vector3(0, 0.88, -0.08), Vector3(1.31, 0.95, 0.86), brick)
			B.box(oven, Vector3(0, 0.89, 0.4), Vector3(0.65, 0.28, 0.16), B.mat("#322927"))
			B.box(oven, Vector3(0, 0.8, 0.489), Vector3(0.4, 0.04, 0.025), B.mat("#ea8043", 0.0, 0.24))
			for step in 7:
				var angle := float(step) * PI / 6.0
				var voussoir := B.box(oven, Vector3(cos(angle) * 0.36, 0.8 + sin(angle) * 0.32, 0.5), Vector3(0.123, 0.16, 0.18), stone)
				voussoir.rotation.z = angle - PI * 0.5
