extends RefCounted

const B = preload("res://scripts/build.gd")
const SettlementDesign = preload("res://scripts/settlement_building_design.gd")
const Forms = preload("res://scripts/building_forms.gd")
const Character = preload("res://scripts/building_character.gd")
const O = preload("res://scripts/world_overhaul.gd")
const Palettes = preload("res://scripts/settlement_palettes.gd")
static var palette_meshes = {}
static func build(parent: Node3D, width: float, depth: float, region: int, identity: String, wall_color: String, roof_color: String, detail: bool = true) -> void:
	var variant = posmod(hash(identity), 4); var h = 3.15
	var style := Character.profile(str(parent.get_meta("purpose", "home")))
	parent.add_to_group("housing_representation"); parent.set_meta("building_generation", "v25-replacement")
	parent.set_meta("wooden_floor", Vector2(width, depth) * 0.5); parent.set_meta("shelter_height", h); parent.set_meta("door_position", Vector3(0, 0, depth * 0.5))
	var art = Node3D.new(); art.name = "ReplacementArchitecture"; parent.add_child(art)
	var palette := Palettes.for_building(region, identity)
	var resolved_wall: String = palette.get("wall", wall_color)
	var resolved_roof: String = Palettes.roof_for(region, roof_color)
	var trim: String = palette.get("trim", "#60594c")
	var base: String = palette.get("base", "#a09a87")
	parent.set_meta("settlement_wall_color", resolved_wall)
	parent.set_meta("settlement_timber_color", trim)
	parent.set_meta("settlement_roof_color", resolved_roof)
	parent.set_meta("settlement_foundation_color", base)
	var plaster = B.world_surface("stone" if region == 12 else "plaster", resolved_wall)
	var timber = B.world_surface("stone" if region == 15 else "timber", trim)
	var stone = B.world_surface("stone", base)
	var desert_dome := false
	B.box(art, Vector3(0, -0.13, 0), Vector3(width + 0.25, 0.32, depth + 0.25), stone, detail)
	for x in [-width * 0.5, width * 0.5]:
		B.box(art, Vector3(x, h * 0.5, 0), Vector3(0.24, h, depth), plaster, detail)
		B.box(art, Vector3(x, 0.32, 0), Vector3(0.29, 0.64, depth + 0.05), stone)
	B.box(art, Vector3(0, h * 0.5, -depth * 0.5), Vector3(width, h, 0.24), plaster, detail)
	for side in [-1, 1]:
		B.box(art, Vector3(side * (width * 0.25 + 0.5), h * 0.5, depth * 0.5), Vector3(width * 0.5 - 1, h, 0.24), plaster, detail)
		B.box(art, Vector3(side * (width * 0.25 + 0.5), 0.32, depth * 0.5 + 0.025), Vector3(width * 0.5 - 1, 0.64, 0.28), stone)
	B.box(art, Vector3(0, 2.77, depth * 0.5), Vector3(2, 0.76, 0.24), plaster, detail)
	# Occlusion: the solid walls hide what's behind the house (and the outside, from within).
	preload("res://scripts/occluders.gd").house(parent, width, depth, h)
	B.box(art, Vector3(0, 0.004, 0), Vector3(width, 0.06, depth), B.world_surface("timber", "#a99170")).name = "WalkableFloor"
	for x in [-width * 0.5, width * 0.5]:
		for z in [-depth * 0.5, depth * 0.5]: B.beveled_box(art, Vector3(x, h * 0.5, z), Vector3(0.19, h + 0.06, 0.22), timber)
	for z in [-depth * 0.5 - 0.14, depth * 0.5 + 0.14]:
		for y in [0.68, 2.6, h]:
			if z > 0 and y < 2:
				for side in [-1, 1]: B.box(art, Vector3(side * (width * 0.25 + 0.595), y, z), Vector3(width * 0.5 - 1.01, 0.13, 0.12), timber)
			else: B.box(art, Vector3(0, y, z), Vector3(width + 0.18, 0.13, 0.12), timber)
		for x in [-width * 0.28, width * 0.28]: B.box(art, Vector3(x, 1.9, z), Vector3(0.13, 2.45, 0.12), timber)
	for side in [-1, 1]:
		for z in [-depth * 0.18, depth * 0.18]: B.box(art, Vector3(side * (width * 0.5 + 0.14), 1.9, z), Vector3(0.12, 2.45, 0.13), timber)
		for y in [0.68, 2.6, h]: B.box(art, Vector3(side * (width * 0.5 + 0.14), y, 0), Vector3(0.12, 0.13, depth + 0.2), timber)
		if variant % 2 == 0: B.branch(art, Vector3(side * (width * 0.5 + 0.16), 0.75, -depth * 0.42), Vector3(side * (width * 0.5 + 0.16), 2.55, -depth * 0.21), 0.05, timber, 1)
	var framed_roof := Forms.roof(art, style, width, depth, h, region, resolved_roof, trim, detail)
	if not framed_roof and region == 12:
		B.box(art, Vector3(0, h + 0.06, 0), Vector3(width + 0.5, 0.18, depth + 0.5), stone)
		for side in [-1, 1]:
			B.box(art, Vector3(side * (width * 0.5 + 0.1), h + 0.29, 0), Vector3(0.18, 0.4, depth + 0.4), stone)
			B.box(art, Vector3(0, h + 0.29, side * (depth * 0.5 + 0.1)), Vector3(width + 0.4, 0.4, 0.18), stone)
		var plot_index := int(identity.get_slice("_", 2))
		desert_dome = identity.begins_with("sunspire_home_") and plot_index in [0, 3, 6, 7, 9, 11, 20]
		if desert_dome:
			B.ball(art, Vector3(0, h + 0.75, -0.38), Vector3(width * 0.61, 1.48, depth * 0.62), B.world_surface("plaster", resolved_roof))
			B.cyl(art, Vector3(0, h + 1.48, -0.38), 0.13, 0.47, B.mat("#b8884d", 0.45), false, 0.06)
		else:
			B.box(art, Vector3(0, h + 0.23, 0), Vector3(width * 0.62, 0.3, depth * 0.53), B.world_surface("stone", resolved_roof)).name = "FlatRoofTerrace"
			Forms.adobe_outline(art, style, width, depth, h, resolved_roof, detail)
		for i in range(6):
			var x := float(i) * 0.46 - 1.15
			B.box(art, Vector3(x, h - 0.65, depth * 0.5 + 0.43), Vector3(0.13, 0.14, 0.99), timber)
	elif not framed_roof and region == 10:
		candy_roof(art, width, depth, h, resolved_roof, variant)
	elif not framed_roof and region == 15:
		for side in [-1, 1]:
			var plane = B.box(art, Vector3(side * width * 0.25, h + 0.8, 0), Vector3(sqrt(width * width * 0.25 + 2.56) + 0.45, 0.16, depth + 0.65), B.mat(resolved_roof, 0.3))
			plane.rotation.z = -side * atan2(1.6, width * 0.5)
		B.branch(art, Vector3(0, h + 1.63, -depth * 0.5 - 0.25), Vector3(0, h + 1.63, depth * 0.5 + 0.25), 0.055, B.mat("#c9bf8c", 0.5), 1)
		B.facet(art, Vector3(0, h + 1.78, -depth * 0.25), Vector3(0.55, 0.8, 0.55), B.mat("#a8c4d1", 0.25, 0.08))
	elif not framed_roof:
		var roofs = ["qv_roof_roundtiles_6x8", "qv_roof_roundtiles_6x10", "qv_roof_roundtiles_8x8", "qv_roof_roundtiles_6x8"]
		var roof = O.fit(art, roofs[variant], Vector3(0, h - 0.03, 0), Vector3(width + 0.65, 1.55 + variant * 0.08, depth + 0.75))
		if roof:
			apply_asset_palette(roof, resolved_roof)
			O.structural(roof)
	if detail:
		var roof_collision := Node3D.new()
		roof_collision.name = "RoofCollision"
		parent.add_child(roof_collision)
		var slab := BoxShape3D.new()
		slab.size = Vector3(width, 0.16, depth)
		B.solid(roof_collision, Vector3(0, h + 0.03, 0), slab)
		if not framed_roof and region != 12:
			var rise: float = 1.6 if region in [10, 15] else 1.55 + variant * 0.08
			var half := width * 0.5 + 0.2
			var slope := BoxShape3D.new()
			slope.size = Vector3(Vector2(half, rise).length(), 0.16, depth + 0.48)
			for side in [-1, 1]:
				var wing := B.solid(roof_collision, Vector3(side * half * 0.5, h + rise * 0.5, 0), slope)
				wing.rotation.z = -side * atan2(rise, half)
	if region == 10: candy_front(art, width, depth, variant)
	if not framed_roof and region != 12:
		for z in [-depth * 0.5, depth * 0.5]:
			B.mesh(art, B._flat_geometry([PackedVector3Array([Vector3(-width * 0.5, h, z), Vector3(width * 0.5, h, z), Vector3(0, h + 1.5, z)])]), plaster)
			for side in [-1, 1]: B.branch(art, Vector3(side * width * 0.48, h, z), Vector3(0, h + 1.48, z), 0.07, timber, 1)
			if region in [9, 11]:
				var front: float = z + signf(z) * 0.055
				B.box(art, Vector3(0, h + 0.67, front), Vector3(0.13, 1.34, 0.13), timber)
				for side in [-1, 1]:
					B.branch(art, Vector3(side * width * 0.24, h + 0.14, front), Vector3(0, h + 1.14, front), 0.072, timber, 1.0)
	B.box(art, Vector3(0, h - 0.04, 0), Vector3(width, 0.1, depth), timber)
	var ww = minf(1.28, 2 * (width * 0.31 - 1.12))
	for side in [-1, 1]:
		var at = Vector3(side * width * 0.31, 1.05, depth * 0.5 + 0.15)
		O.fit(art, "qv_window_thin_round1" if variant % 2 else "qv_window_wide_flat1", at, Vector3(ww, 1.3, 0.18))
		var shutters = O.fit(art, "qv_windowshutters_wide_round_open" if variant % 2 else "qv_windowshutters_wide_flat_open", at + Vector3(0, 0, 0.09), Vector3(minf(1.7, 2 * (width * 0.31 - 1.1)), 1.3, 0.16))
		if region in [9, 11, 12]:
			apply_asset_palette(shutters, palette.get("accent", trim) if region in [9, 11] else trim)

		O.fit(art, "qv_window_thin_round1", Vector3(side * (width * 0.5 + 0.16), 1.04, 0), Vector3(1.1, 1.3, 0.16), side * PI * 0.5)
		O.fit(art, "qv_window_thin_round1", Vector3(side * (width * 0.5 - 0.17), 1.04, 0), Vector3(1.1, 1.3, 0.12), -side * PI * 0.5)
		for y in [0.68, 2.6]: B.box(art, Vector3(side * (width * 0.5 - 0.15), y, 0), Vector3(0.1, 0.12, depth - 0.1), timber)
		B.box(art, Vector3(side * width * 0.28, 1.9, -depth * 0.5 + 0.15), Vector3(0.12, 2.45, 0.1), timber)
	for y in [0.68, 2.6]: B.box(art, Vector3(0, y, -depth * 0.5 + 0.15), Vector3(width - 0.1, 0.12, 0.1), timber)
	var inner = O.fit(art, "qv_window_thin_round1", Vector3(0, 1.05, -depth * 0.5 + 0.17), Vector3(1.1, 1.3, 0.12))
	if inner: inner.name = "InteriorWindow"
	var frame = O.fit(art, "qv_doorframe_flat_brick" if region == 12 else "qv_doorframe_round_wooddark", Vector3(0, 0.04, depth * 0.5 + 0.16), Vector3(2.25, 2.5, 0.25))
	if region in [9, 11]: apply_asset_palette(frame, trim)
	O.fit(art, "qv_prop_chimney2" if variant % 2 else "qv_prop_chimney", Vector3(-width * 0.28, 3.65, -depth * 0.2), Vector3(0.65, 1.55, 0.65))
	B.box(art, Vector3(0, 2.58, depth * 0.5 + 0.5), Vector3(2.7, 0.12, 1.12), timber).rotation.x = -0.1
	for side in [-1, 1]:
		B.branch(art, Vector3(side * 1.28, 2.55, depth * 0.5 + 0.9), Vector3(side * 1.28, 1.9, depth * 0.5 + 0.15), 0.05, timber, 1)
		B.box(art, Vector3(side * width * 0.31, 0.93, depth * 0.5 + 0.28), Vector3(ww + 0.12, 0.14, 0.38), timber)
	O.structural(art)
	load("res://scripts/static_surfaces.gd").bake(art, "%s:%s:%s:%s:%s:%s:%s:%s" % [width, depth, region, variant, resolved_wall, resolved_roof, desert_dome, style])
	Character.outside(parent, width, depth, detail)
	if not parent.has_meta("building_concept"):
		SettlementDesign.frontage(parent, width, depth, region, identity, detail)
	if detail:
		load("res://scripts/household_details.gd").windows(parent, width, depth, region, variant)
		load("res://scripts/building_access.gd").attach_building(parent, width, depth, identity)


static func candy_roof(art: Node3D, width: float, depth: float, base_y: float, color: String, variant: int) -> void:
	var shell = B.mat(color)
	var icing = B.mat("#fff0e3")
	var sweet_colors = ["#dd6a90", "#85c9ac", "#dfac6b", "#ae86cb"]
	var span := width * 0.5 + 0.34
	var pitch := atan2(1.55, span)
	for side in [-1.0, 1.0]:
		var tile = B.beveled_box(art, Vector3(side * span * 0.5, base_y + 0.79, 0), Vector3(Vector2(span, 1.55).length(), 0.32, depth + 0.72), shell)
		tile.rotation.z = -side * pitch
		B.branch(art, Vector3(side * span, base_y + 0.04, -depth * 0.5 - 0.43), Vector3(side * span, base_y + 0.04, depth * 0.5 + 0.43), 0.16, icing, 1.0)
		for z in [-depth * 0.5 - 0.43, depth * 0.5 + 0.43]:
			B.branch(art, Vector3(side * span, base_y + 0.04, z), Vector3(0, base_y + 1.62, z), 0.145, icing, 1.0)
		for i in range(5):
			var z := (float(i) / 4.0 - 0.5) * depth
			var sweet = B.mat(sweet_colors[(i + variant) % 4])
			B.ball(art, Vector3(side * span, base_y - 0.04, z), Vector3(0.3, 0.34, 0.32), sweet)
	var badge := Vector3(0, base_y + 0.64, depth * 0.5 + 0.15)
	var biscuit = B.cyl(art, badge, 0.43, 0.16, icing)
	biscuit.rotation.x = PI / 2
	for i in range(6):
		var angle := TAU * float(i) / 6.0
		var wedge = B.box(art, badge + Vector3(cos(angle) * 0.22, sin(angle) * 0.22, 0.093), Vector3(0.31, 0.12, 0.034), B.mat(sweet_colors[variant]))
		wedge.rotation.z = angle + 0.35


static func candy_front(art: Node3D, width: float, depth: float, variant: int) -> void:
	var cream = B.mat("#fff0e3")
	var stripe = B.mat(["#cf6685", "#7bbda8", "#aa79ba", "#d9896d"][variant])
	var z := depth * 0.5 + 0.19
	for side in [-1.0, 1.0]:
		for i in range(10):
			B.cyl(art, Vector3(side * 1.28, 0.18 + float(i) * 0.24, z), 0.135, 0.242, stripe if i % 2 == 0 else cream)
		B.ball(art, Vector3(side * 1.28, 2.61, z), Vector3(0.34, 0.35, 0.34), stripe)
		B.beveled_box(art, Vector3(side * width * 0.31, 0.89, z + 0.14), Vector3(1.36, 0.22, 0.38), cream)


static func apply_asset_palette(model: Node3D, color: String) -> void:
	if model == null: return
	var leaf := model.get_child(0) as MeshInstance3D
	if leaf == null or leaf.mesh == null: return
	var key := "%s:%s" % [model.get_meta("imported_asset", ""), color]
	if not palette_meshes.has(key):
		var mesh = leaf.mesh.duplicate()
		for surface in range(mesh.get_surface_count()):
			var material = mesh.surface_get_material(surface)
			if material is ShaderMaterial:
				material = material.duplicate()
				material.set_shader_parameter("palette_surface", true)
				material.set_shader_parameter("tint", Color(color))
				mesh.surface_set_material(surface, material)
		palette_meshes[key] = mesh
	leaf.mesh = palette_meshes[key]
	if leaf.mesh.get_surface_count() == 1: leaf.material_override = leaf.mesh.surface_get_material(0)
