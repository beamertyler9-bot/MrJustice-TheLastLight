extends RefCounted
## Builds skinned townsfolk on the resident skeleton.
##
## Every person shares the 41-bone rig the townsfolk motion capture was baked on (peasant_1
## for men, peasant_4 for women), so the existing idle, talk and walk clips drive them. Race
## proportions come from lengthening or shortening the rig's bones before sculpting. The
## body and its clothes are sculpted in the rig's rest pose (a T-pose facing +Z, the
## character's left at +X) with the creature sculpt kit; each part is tagged with the bone
## group that carries it and skin weights are worked out from that.
##
## Colour is split in two. Vertex colours hold shading and fixed details (eyes, stitching,
## patterns), and two custom channels hold how much of each palette slot a vertex shows:
## skin, hair, three cloth colours, trim, leather and metal. The townsfolk shader mixes the
## per-person palette in, so one baked body can be dressed in any colours.

const Sculpt = preload("res://tools/creature_sculpt.gd")

enum { SKIN, HAIR, CLOTH_A, CLOTH_B, CLOTH_C, TRIM, LEATHER, METAL }
const SLOTS := ["skin", "hair", "cloth_a", "cloth_b", "cloth_c", "trim", "leather", "metal"]

var skeleton: Skeleton3D
var source_scene: String
var female := false
var s := Sculpt.new()
## Global rest transform of every bone after the race proportions are applied.
var G: Dictionary = {}
## Weight groups: [{mode, bones, blend}] indexed by the Sculpt tag.
var groups: Array = []
var _group_keys: Dictionary = {}
## Palette slot spec per painter index: an int slot, or a Callable(p, n, v, w) -> Dictionary.
var regions: Dictionary = {}


func setup(is_female: bool, proportions: Dictionary) -> void:
	female = is_female
	source_scene = "res://assets/imported/people/%s.scn" % ("peasant_4" if female else "peasant_1")
	var src: Node = load(source_scene).instantiate()
	var original: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	skeleton = original.duplicate()
	for c in skeleton.get_children(): skeleton.remove_child(c); c.free()
	src.free()
	_proportion(proportions)
	for b in skeleton.get_bone_count():
		skeleton.set_bone_pose(b, skeleton.get_bone_rest(b))
		G[skeleton.get_bone_name(b)] = skeleton.get_bone_global_rest(b)


## Scales bone offsets: legs, torso, neck, arms, shoulder and hip spread.
func _proportion(k: Dictionary) -> void:
	var scale_of := func (bone: String) -> Vector3:
		var leg: float = k.get("legs", 1.0); var arm: float = k.get("arms", 1.0)
		match bone:
			"Calf_L", "Calf_R", "Foot_L", "Foot_R": return Vector3.ONE * leg
			"Ball_L", "Ball_R": return Vector3.ONE * float(k.get("feet", 1.0))
			"Thigh_L", "Thigh_R": return Vector3(float(k.get("hips", 1.0)), 1.0, 1.0)
			"Spine_01", "Spine_02", "Spine_03": return Vector3.ONE * float(k.get("torso", 1.0))
			"Neck_01", "Head": return Vector3.ONE * float(k.get("neck", 1.0))
			"Clavicle_L", "Clavicle_R": return Vector3.ONE * float(k.get("torso", 1.0))
			"Upperarm_L", "Upperarm_R": return Vector3.ONE * float(k.get("shoulders", 1.0))
			"Lowerarm_L", "Lowerarm_R", "Hand_L", "Hand_R": return Vector3.ONE * arm
		if bone.begins_with("Thumb") or bone.begins_with("Index") or bone.begins_with("Ring"): return Vector3.ONE * float(k.get("hands", 1.0))
		return Vector3.ONE
	for b in skeleton.get_bone_count():
		var rest := skeleton.get_bone_rest(b)
		var sc: Vector3 = scale_of.call(skeleton.get_bone_name(b))
		if skeleton.get_bone_name(b) == "Pelvis":
			# The pelvis sits on the legs: move it by how much the legs changed.
			var leg: float = k.get("legs", 1.0)
			rest.origin.y *= lerpf(1.0, leg, 0.97)
		else:
			# Bone offsets are in the parent's space; scale them in global terms instead so
			# "hips" always means sideways.
			var parent := skeleton.get_bone_parent(b)
			var pb: Basis = skeleton.get_bone_global_rest(parent).basis if parent >= 0 else Basis.IDENTITY
			var global_offset := pb * rest.origin
			if skeleton.get_bone_name(b).begins_with("Thigh"):
				global_offset.x *= float(k.get("hips", 1.0))
			else:
				global_offset *= sc
			rest.origin = pb.inverse() * global_offset
		skeleton.set_bone_rest(b, rest)


func p(bone: String) -> Vector3:
	return (G[bone] as Transform3D).origin


## A weight group: "rigid" (one bone), "chain" (bones along a line, blended at the joints)
## or "skirt" (pelvis, easing onto the thighs further down).
func group(mode: String, bones: Array, blend := 0.05) -> int:
	var key := "%s:%s:%s" % [mode, ",".join(bones), blend]
	if _group_keys.has(key): return _group_keys[key]
	groups.append({"mode": mode, "bones": bones, "blend": blend})
	_group_keys[key] = groups.size() - 1
	return groups.size() - 1


## Sets which bone group carries the next parts.
func on(mode: String, bones: Array, blend := 0.05) -> void:
	s._pad_tags()
	s.tag = group(mode, bones, blend)


## Registers a painter: `shade` gives the vertex colour; `slot` the palette slot (an int,
## -1 for a fixed colour, or a Callable returning {slot: weight}).
func paint(shade, slot) -> int:
	var f: Callable = shade if shade is Callable else func (_p, _n, _v, _w): return shade
	var i := s.add_painter(f)
	regions[i] = slot
	return i


# --- Skin weights ---------------------------------------------------------------------

func _chain_weights(v: Vector3, bones: Array, blend: float) -> Dictionary:
	var pts: Array = []
	for b in bones: pts.append(p(b))
	# The chain runs on past its last bone along that bone's own direction.
	var last: Transform3D = G[bones[-1]]
	pts.append(p(bones[-1]) + last.basis.y.normalized() * 0.3)
	var best := INF; var at := 0.0; var run := 0.0; var joints: Array = [0.0]
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]; var ab: Vector3 = (pts[i + 1] as Vector3) - a
		var l := ab.length()
		var t := clampf((v - a).dot(ab) / maxf(l * l, 1e-9), 0.0, 1.0)
		var d := (a + ab * t).distance_to(v)
		if d < best: best = d; at = run + t * l
		run += l; joints.append(run)
	var out := {}
	for i in bones.size():
		var lo := 0.0 if i == 0 else smoothstep(float(joints[i]) - blend, float(joints[i]) + blend, at)
		var hi := 0.0 if i == bones.size() - 1 else smoothstep(float(joints[i + 1]) - blend, float(joints[i + 1]) + blend, at)
		var w := (1.0 if i == 0 else lo) - hi
		if w > 0.001: out[bones[i]] = w
	return out


func _skirt_weights(v: Vector3, bones: Array) -> Dictionary:
	# bones: [pelvis, thigh_l, thigh_r, calf_l, calf_r]
	var hip := p(bones[1]).y
	var down := clampf((hip - v.y) / 0.5, 0.0, 1.0)
	var side := clampf(v.x / 0.12, -1.0, 1.0)
	var l := down * 0.75 * smoothstep(-0.6, 0.9, side)
	var r := down * 0.75 * smoothstep(-0.6, 0.9, -side)
	return {bones[0]: maxf(0.0, 1.0 - l - r), bones[1]: l, bones[2]: r}


func weights_for(v: Vector3, tag: int) -> Dictionary:
	if tag < 0: return {"Spine_02": 1.0}
	var g: Dictionary = groups[tag]
	match str(g.mode):
		"rigid": return {g.bones[0]: 1.0}
		"chain": return _chain_weights(v, g.bones, float(g.blend))
		"skirt": return _skirt_weights(v, g.bones)
	return {g.bones[0]: 1.0}


# --- Mesh ---------------------------------------------------------------------------

## Bakes the sculpt into a skinned mesh with palette weights.
func mesh(material: Material) -> ArrayMesh:
	var base := s.commit(material)
	var arrays: Array = base.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var n := verts.size()
	# A gentle fall-off of light towards the feet, as under an open sky, so the eye goes to
	# the face and the figure stands on the ground.
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var top := 0.0
	for v in verts: top = maxf(top, v.y)
	for i in n:
		var g := lerpf(0.8, 1.0, smoothstep(0.0, top * 0.62, verts[i].y))
		colors[i] = Color(colors[i].r * g, colors[i].g * g, colors[i].b * g, colors[i].a)
	arrays[Mesh.ARRAY_COLOR] = colors
	var bones := PackedInt32Array(); bones.resize(n * 4)
	var weights := PackedFloat32Array(); weights.resize(n * 4)
	var c0 := PackedFloat32Array(); c0.resize(n * 4)
	var c1 := PackedFloat32Array(); c1.resize(n * 4)
	s._pad_tags()
	for k in n:
		var src := s.source_of[k]
		var w: Dictionary = weights_for(verts[k], s._tags[src])
		var pairs: Array = []
		for b in w: pairs.append([float(w[b]), skeleton.find_bone(b)])
		pairs.sort_custom(func (a, b): return a[0] > b[0])
		pairs = pairs.slice(0, 4)
		var total := 0.0
		for pr in pairs: total += pr[0]
		for j in 4:
			if j < pairs.size():
				bones[k * 4 + j] = int(pairs[j][1]); weights[k * 4 + j] = float(pairs[j][0]) / maxf(total, 1e-6)
			else:
				bones[k * 4 + j] = 0; weights[k * 4 + j] = 0.0
		var spec = regions.get(s._painter[src], -1)
		var mix: Dictionary = {}
		if spec is Callable: mix = (spec as Callable).call(verts[k], normals[k], s._along[src], s._ridge[src])
		elif int(spec) >= 0: mix = {int(spec): 1.0}
		_store(mix, c0, c1, k)
	arrays[Mesh.ARRAY_BONES] = bones; arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_CUSTOM0] = c0; arrays[Mesh.ARRAY_CUSTOM1] = c1
	var flags := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	out.surface_set_material(0, material)
	return out


## Rigid accessory meshes (hair, hats, beards) built in head space: same palette channels,
## no skinning. The sculpt is given in rig rest space and moved into the head bone's frame.
static func rigid_mesh(sc: Sculpt, painter_slots: Dictionary, frame: Transform3D, material: Material) -> ArrayMesh:
	var base := sc.commit(material)
	var arrays: Array = base.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var n := verts.size()
	var c0 := PackedFloat32Array(); c0.resize(n * 4)
	var c1 := PackedFloat32Array(); c1.resize(n * 4)
	var inv := frame.affine_inverse()
	for k in n:
		var src := sc.source_of[k]
		var spec = painter_slots.get(sc._painter[src], -1)
		var mix: Dictionary = {}
		if spec is Callable: mix = (spec as Callable).call(verts[k], normals[k], sc._along[src], sc._ridge[src])
		elif int(spec) >= 0: mix = {int(spec): 1.0}
		_store(mix, c0, c1, k)
		verts[k] = inv * verts[k]; normals[k] = (inv.basis * normals[k]).normalized()
	arrays[Mesh.ARRAY_VERTEX] = verts; arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_CUSTOM0] = c0; arrays[Mesh.ARRAY_CUSTOM1] = c1
	var flags := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	out.surface_set_material(0, material)
	return out


## Palette weights (the compatibility renderer reads only float custom channels): slots 0-3 in CUSTOM0, 4-7 in CUSTOM1.
static func _store(mix: Dictionary, c0: PackedFloat32Array, c1: PackedFloat32Array, k: int) -> void:
	var total := 0.0
	for slot in mix: total += maxf(0.0, float(mix[slot]))
	var norm := 1.0 / total if total > 1.0 else 1.0
	for slot in mix:
		var i := int(slot)
		var b := maxf(0.0, float(mix[slot])) * norm
		if i < 4: c0[k * 4 + i] = b
		else: c1[k * 4 + i - 4] = b


## The finished person: Armature/Skeleton3D/Body plus the townsfolk motion player.
func scene(body: ArrayMesh, title: String, metas: Dictionary) -> Node3D:
	var root := Node3D.new(); root.name = title
	var arm := Node3D.new(); arm.name = "Armature"; root.add_child(arm); arm.owner = root
	arm.add_child(skeleton); skeleton.owner = root
	skeleton.reset_bone_poses()
	var mi := MeshInstance3D.new(); mi.name = "Body"; mi.mesh = body
	skeleton.add_child(mi); mi.owner = root
	mi.skin = skeleton.create_skin_from_rest_transforms()
	mi.skeleton = NodePath("..")
	# The original clips (used before the motion-capture library loads) come with the rig.
	var src: Node = load(source_scene).instantiate()
	var player: AnimationPlayer = src.find_child("ResidentMotion", true, false).duplicate()
	src.free()
	player.name = "ResidentMotion"; root.add_child(player); player.owner = root
	var top := 0.0
	for v in body.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: top = maxf(top, v.y)
	root.set_meta("model_height", top)
	root.set_meta("female", female)
	root.set_meta("context_motions", ["chat", "work", "arms"])
	for k in metas: root.set_meta(k, metas[k])
	return root
