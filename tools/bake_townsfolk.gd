extends SceneTree
## Bakes the townsfolk: every race x sex x outfit body as a scene, and every hair, beard and
## hat piece per race as a mesh, into assets/cast/townsfolk/.
## godot --headless --path . --script res://tools/bake_townsfolk.gd -- [races...]

const Townsfolk = preload("res://scripts/townsfolk.gd")
const Design = preload("res://tools/sculpt_townsfolk.gd")
const DIR := "res://assets/cast/townsfolk/"
const EYES := {"human": "#4a3322", "elf": "#3f6a4c", "dwarf": "#46586a", "orc": "#8a5a1a", "smallfolk": "#5a3a22"}
const HATS := ["straw", "coif", "kerchief", "flat_cap", "baker", "wizard", "helmet"]


func _initialize() -> void:
	var races: Array = OS.get_cmdline_user_args()
	if races.is_empty(): races = Townsfolk.RACES
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "pieces"))
	for race in races:
		var spec := {"race": race, "eyes": Color(EYES[race])}
		for sex in ["m", "f"]:
			for outfit in Townsfolk.OUTFITS:
				var s := spec.duplicate(); s.female = sex == "f"; s.outfit = outfit
				var person: Node3D = Design.new().person(s)
				var packed := PackedScene.new(); packed.pack(person)
				var path := DIR + "%s_%s_%s.scn" % [race, sex, outfit]
				var err := ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
				var body: MeshInstance3D = person.find_child("Body", true, false)
				print("BAKE %s tris=%d %s" % [path.get_file(), body.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3, error_string(err)])
				person.free()
		var styles := {}
		for sex in ["m", "f"]:
			for st in Townsfolk.HAIR_STYLES[race][sex]: styles["hair:" + st] = true
		for st in Townsfolk.BEARDS[race]:
			if st != "": styles["beard:" + st] = true
		if race in ["human", "elf"]: styles["hair:silver_long"] = true; styles["beard:long"] = true
		styles["hair:crop"] = true
		for h in HATS: styles["hat:" + h] = true
		for key in styles:
			var kind: String = key.get_slice(":", 0); var style: String = key.get_slice(":", 1)
			var mesh: ArrayMesh = Design.new().piece(spec, kind, style)
			var path := DIR + "pieces/%s_%s_%s.res" % [race, kind, style]
			var err := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
			print("PIECE %s tris=%d %s" % [path.get_file(), mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3, error_string(err)])
	quit()
