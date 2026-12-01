extends SceneTree

const Architecture = preload("res://scripts/village_architecture.gd")
const Colors = preload("res://scripts/settlement_palettes.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var examples := {
		"brindlewick_home_0": [9, Colors.VALLEY],
		"frostharbor_home_0": [9, Colors.FROST],
		"fizzbridge_home_0": [10, Colors.CANDY],
		"reedford_home_0": [11, Colors.PLAINS],
		"saffroncross_home_0": [12, Colors.DESERT],
		"prismarion_home_0": [15, Colors.CRYSTAL]
	}
	for identity in examples:
		var spec: Array = examples[identity]
		for detail in [true, false]:
			var building := Node3D.new()
			root.add_child(building)
			Architecture.build(building, 10, 9, spec[0], identity, "#ffffff", "#ffffff", detail)
			assert(building.get_meta("settlement_wall_color") == spec[1].wall)
			assert(building.get_meta("settlement_roof_color") == Colors.roof_for(spec[0]))
			assert(building.get_meta("settlement_timber_color") == spec[1].trim)
			assert(building.has_node("BuildingEntry") == detail)
			if spec[0] in [9, 11]:
				var roof_found := false
				for part in building.find_children("*", "MeshInstance3D", true, false):
					if part.mesh == null: continue
					for i in range(part.mesh.get_surface_count()):
						var material = part.material_override if part.material_override else part.mesh.surface_get_material(i)
						if material is ShaderMaterial and material.get_shader_parameter("palette_surface") == true:
							var color: Color = material.get_shader_parameter("tint")
							if color.is_equal_approx(Color(building.get_meta("settlement_roof_color"))):
								roof_found = true
				assert(roof_found, identity + " has a recolored tiled roof")
			building.free()
	print("SETTLEMENT_PALETTES_PASS")
	quit()
