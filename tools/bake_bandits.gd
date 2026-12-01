extends SceneTree
## Re-dresses the Scrapper bandits and their leader, the Dissonance, with townsfolk-kit bodies.
## Their scenes keep everything the game drives (the pose sockets, the rig bindings, weapons,
## the sling's pouch and bands, the speaker staff, the gang insignia); the old blocky body,
## costume and headwear are replaced by a skinned body and outfit and a rigid mask and hood.
## godot --headless --path . --script res://tools/bake_bandits.gd -- [ids...]

const Design = preload("res://tools/sculpt_townsfolk.gd")
const SHADER := preload("res://shaders/townsfolk.gdshader")

const CAST := {
	"scrapper_scout": {"outfit": "scrapper_scout", "bulk": 0.92, "pieces": [["hat", "scrapper_mask"], ["hair", "crop"]],
		"palette": {"skin": "#c99a78", "hair": "#1c1a1a", "cloth_a": "#4a4646", "cloth_b": "#1d1c1f", "cloth_c": "#26242a", "trim": "#a3241f", "leather": "#3a2a22", "metal": "#5a5a5e"}},
	"scrapper_bruiser": {"outfit": "scrapper_bruiser", "bulk": 1.3, "pieces": [["hat", "scrapper_mask"], ["hair", "mohawk"]],
		"palette": {"skin": "#b98564", "hair": "#141214", "cloth_a": "#2c2a2e", "cloth_b": "#1d1c1f", "cloth_c": "#9c2420", "trim": "#a3241f", "leather": "#2e2420", "metal": "#4e4f55"}},
	"scrapper_slinger": {"outfit": "scrapper_slinger", "bulk": 0.96, "pieces": [["hat", "scrapper_mask"], ["hat", "hood"]],
		"palette": {"skin": "#d1a585", "hair": "#2a1e18", "cloth_a": "#3d3a3c", "cloth_b": "#1d1c1f", "cloth_c": "#1f1e23", "trim": "#a3241f", "leather": "#3a2a22", "metal": "#5a5a5e"}},
	"dissonance": {"outfit": "dissonance", "bulk": 1.0, "pieces": [["hat", "dissonance_mask"], ["hat", "hood"]], "glow": 0.9,
		"palette": {"skin": "#d8c8bc", "hair": "#111014", "cloth_a": "#2a2533", "cloth_b": "#15131a", "cloth_c": "#1a1720", "trim": "#7d4bb3", "leather": "#221c24", "metal": "#b07aff"}},
}
## Old visuals to drop (by node name), unless they are part of a weapon.
const DROP := ["NPCBody", "FittedSkinnedCostume", "FittedHeadwear", "BanditBody", "BanditHead", "BootBuckle", "BeltBuckle", "HarnessClasp"]
const KEEP_UNDER := ["ScrapBladeGrip", "SlingGrip", "SpeakerStaffGrip"]


func _initialize() -> void:
	var ids: Array = OS.get_cmdline_user_args()
	if ids.is_empty(): ids = CAST.keys()
	for id in ids:
		var c: Dictionary = CAST[id]
		var path := "res://assets/creatures/%s.scn" % id
		var scene: Node3D = load(path).instantiate()
		var dropped := 0
		for n in scene.find_children("*", "", true, false):
			if not is_instance_valid(n) or n.get_parent() == null: continue
			var keep := false
			var up: Node = n
			while up != null:
				if str(up.name) in KEEP_UNDER: keep = true; break
				up = up.get_parent()
			if keep: continue
			if str(n.name) in DROP or (n is MeshInstance3D and str(n.name).begins_with("CastSurface")) or (n is MeshInstance3D and str(n.name).begins_with("RedWorkSleeve")):
				n.get_parent().remove_child(n); n.free(); dropped += 1
		var skeleton: Skeleton3D = scene.get_node("NPCBodyRig/Armature/Skeleton3D")
		var spec := {"race": "human", "female": false, "outfit": c.outfit, "bulk": c.bulk, "eyes": Color("#3a2a20")}
		var designer = Design.new()
		var person: Node3D = designer.person(spec)
		var body: MeshInstance3D = person.find_child("Body", true, false)
		var mat := ShaderMaterial.new(); mat.shader = SHADER
		for k in c.palette: mat.set_shader_parameter(k, Color(c.palette[k]))
		mat.set_shader_parameter("metal_glow", float(c.get("glow", 0.0)))
		var mi := MeshInstance3D.new(); mi.name = "BanditBody"; mi.mesh = body.mesh; mi.material_override = mat
		mi.skin = body.skin; skeleton.add_child(mi); mi.owner = scene; mi.skeleton = NodePath("..")
		var head := BoneAttachment3D.new(); head.name = "BanditHead"; head.bone_name = "Head"; skeleton.add_child(head); head.owner = scene
		var tris: int = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
		for pc in c.pieces:
			var mesh: ArrayMesh = Design.new().piece(spec, pc[0], pc[1])
			var pm := MeshInstance3D.new(); pm.name = str(pc[1]).capitalize().replace(" ", ""); pm.mesh = mesh; pm.material_override = mat
			head.add_child(pm); pm.owner = scene
			tris += mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
		person.free()
		_seat_insignia(scene, mi)
		scene.set_meta("geometry_revision", "townsfolk-bandit-1")
		var packed := PackedScene.new(); packed.pack(scene)
		print("BANDIT %s dropped=%d tris=%d %s" % [id, dropped, tris, error_string(ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS))])
		scene.free()
	quit()


## The gang badge was placed for the old, bulkier body: bring it back onto the new chest, just
## proud of the cloth where it sits (the bandits face -Z). Works in the scene's own space.
func _seat_insignia(scene: Node3D, body: MeshInstance3D) -> void:
	var ins: Node3D = scene.find_child("GangInsignia", true, false)
	if ins == null: return
	var ins_xf := _in_scene(ins, scene)
	var at := ins_xf.origin
	var front := INF
	var to_scene := _in_scene(body, scene)
	for v in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var g: Vector3 = to_scene * v
		if absf(g.x - at.x) < 0.03 and absf(g.y - at.y) < 0.03: front = minf(front, g.z)
	if front < INF:
		var parent_xf := _in_scene(ins.get_parent(), scene)
		ins.position = parent_xf.affine_inverse() * Vector3(at.x, at.y, front - 0.008)
		print("  insignia z %.3f -> %.3f" % [at.z, front - 0.008])


func _in_scene(n: Node, scene: Node) -> Transform3D:
	var xf := Transform3D()
	while n != scene and n != null:
		if n is Node3D: xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
