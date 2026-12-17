extends SceneTree
## Renders inventory icons for every arsenal weapon and material into
## assets/items/refined/<id>.png (256 × 144, transparent) and prints the tight square crop
## for each, ready for scripts/item_icon_bounds.gd.
##   godot --path . --script res://tools/render_arsenal_icons.gd [ids...]
const Arsenal = preload("res://scripts/arsenal.gd")
const Models = preload("res://scripts/weapon_models.gd")
const ItemModels = preload("res://scripts/item_models.gd")
const B = preload("res://scripts/build.gd")
const INGOTS := {"iron_ingot": ["#8e9195", 0.75, 0.0], "steel_ingot": ["#c3ccd4", 0.9, 0.0], "mythril_ingot": ["#9fd8ff", 0.65, 0.8],
	"ember_ingot": ["#e0582a", 0.4, 1.6], "sunsteel_ingot": ["#ffd25a", 0.6, 1.8]}
const ORES := {"mythril_ore": ["#8fd8ff", 0.3, 2.4], "sunsteel_ore": ["#ffd84a", 0.0, 4.5]}

func _initialize() -> void: _run()

func _run() -> void:
	await process_frame
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		ids = Arsenal.GEAR.keys()
		for id in Arsenal.MATERIALS: ids.append(id)
	var vp := SubViewport.new(); vp.size = Vector2i(256, 144); vp.transparent_bg = true; vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new(); var psky := ProceduralSkyMaterial.new(); psky.sky_top_color = Color("#8fb6e8"); psky.sky_horizon_color = Color("#e8eef5"); psky.ground_bottom_color = Color("#4a4038"); psky.ground_horizon_color = Color("#9c958c"); sky.sky_material = psky
	e.sky = sky; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.92, 0.94, 1.0); e.ambient_light_energy = 0.6
	e.glow_enabled = true; e.glow_intensity = 0.5; e.glow_bloom = 0.05
	env.environment = e; vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.light_energy = 1.3; vp.add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-15, -150, 0); fill.light_energy = 0.5; vp.add_child(fill)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; vp.add_child(cam)
	var lines := []
	for id in ids:
		var holder := Node3D.new(); vp.add_child(holder)
		var pivot := Node3D.new(); holder.add_child(pivot)
		var weapon := Arsenal.GEAR.has(id)
		if weapon:
			Models.build(pivot, id)
			# Diagonal, point up and to the right, the flat of the blade toward us.
			pivot.rotation = Vector3(0, 0, -PI * 0.25)
			if Arsenal.weapon_class(id) in ["axe", "pickaxe", "halberd", "warhammer"]:
				pivot.rotation = Vector3(0, PI * 0.5, 0); pivot.rotate(Vector3.BACK, -PI * 0.25)
		else:
			_material(pivot, str(id))
			holder.rotation = Vector3(0.5, 0.45, 0)
		for k in 2: await process_frame
		var box := AABB(); var first := true
		for mi in holder.find_children("*", "MeshInstance3D", true, false):
			if mi.get_parent().name in ["Flames", "Rings"]: continue
			var b: AABB = mi.global_transform * mi.get_aabb()
			if first: box = b; first = false
			else: box = box.merge(b)
		var c := box.get_center()
		cam.size = maxf(box.size.y, box.size.x / (256.0 / 144.0)) * 1.08
		cam.position = c + Vector3(0, 0, 8)
		cam.look_at(c, Vector3.UP)
		for k in 5: await process_frame
		var img := vp.get_texture().get_image()
		img.save_png("res://assets/items/refined/%s.png" % id)
		var used := img.get_used_rect()
		var side := maxi(used.size.x, used.size.y) + 6
		side = mini(side, 144)
		var centre := used.get_center()
		var x := clampi(centre.x - side / 2, 0, 256 - side); var y := clampi(centre.y - side / 2, 0, 144 - side)
		lines.append('\t"%s": Rect2(%d, %d, %d, %d),' % [id, x, y, side, side])
		holder.queue_free()
		await process_frame
	print("BOUNDS_BEGIN")
	for line in lines: print(line)
	print("BOUNDS_END")
	quit()

func _material(parent: Node3D, id: String) -> void:
	if INGOTS.has(id):
		var look: Array = INGOTS[id]
		var mat := B.mat(look[0], look[1], look[2]) if float(look[2]) <= 0 else _glow_metal(look)
		for at in [Vector3(-0.42, 0, 0), Vector3(0.42, 0, 0), Vector3(0, 0.32, 0)]:
			var bar := MeshInstance3D.new(); var m := CylinderMesh.new()
			m.radial_segments = 4; m.rings = 1; m.bottom_radius = 0.5; m.top_radius = 0.36; m.height = 0.32
			bar.mesh = m; bar.material_override = mat
			bar.rotation.y = PI * 0.25; bar.scale = Vector3(0.55, 1, 1.25)
			bar.position = at
			parent.add_child(bar)
		return
	match id:
		"coal":
			for i in 5:
				var a := float(i) * 2.4
				B.ball(parent, Vector3(cos(a) * 0.32 * float(i > 0), 0.1 + 0.18 * float(i == 0), sin(a) * 0.3 * float(i > 0)), Vector3(0.42, 0.34, 0.38) * (1.2 if i == 0 else 0.85), B.mat("#1e1b1c", 0.35))
		"mythril_ore", "sunsteel_ore":
			var rock := ItemModels.build(parent, "stone"); rock.scale = Vector3.ONE * 3.2
			var look: Array = ORES[id]
			if id == "sunsteel_ore": _tint(rock, Color("#8a7d55"))
			for i in 6:
				var a := float(i) * 1.1 + 0.3
				var spar := B.facet(parent, Vector3(cos(a) * 0.32, 0.5 + float(i % 2) * 0.15, sin(a) * 0.3), Vector3(0.12, 0.42, 0.12), B.mat(look[0], look[1], look[2]))
				spar.rotation = Vector3(sin(a) * 0.55, 0, -cos(a) * 0.55)
		"forge":
			preload("res://scripts/forge.gd").build_art(parent)

func _glow_metal(look: Array) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(look[0]); m.metallic = look[1]; m.roughness = 0.3
	m.emission_enabled = true; m.emission = Color(look[0]); m.emission_energy_multiplier = float(look[2]) * 0.4
	return m

func _tint(node: Node, color: Color) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		var m := StandardMaterial3D.new(); m.albedo_color = color; m.roughness = 0.85
		mi.material_override = m
