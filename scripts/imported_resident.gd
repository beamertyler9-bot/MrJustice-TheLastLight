extends RefCounted

static var _scenes: Dictionary = {}
const Appearance = preload("res://scripts/resident_appearance.gd")
const Motions = preload("res://scripts/resident_motions.gd")
const Townsfolk = preload("res://scripts/townsfolk.gd")
## Motion-captured clips for this model (null falls back to the original idle/walk).
var motions: AnimationLibrary
var walk_ground_speed := 1.1
var idle_clip := "natural/wait"
var idle_switch := 0.0
var profile: Dictionary = {}
const MODELS = ["peasant_1", "peasant_2", "peasant_3", "peasant_4", "peasant_5", "peasant_6", "city_dwellers_1", "city_dwellers_2", "rich_citizzens_1", "rich_citizzens_2", "rich_citizzens_3", "rich_citizzens_4"]
var skeleton: Skeleton3D
var player: AnimationPlayer
var rig: Node3D
var motion = ""
var elapsed = 0.0
var context = "home"
var travel_speed = 1.1
var wave_weight = 0.0
var task_weight := 0.0
var initial_phase = 0.0
var gaze_weight = 0.0
var neck = -1
var head_bone = -1
const GLANCES = [Vector2(0, 0), Vector2(1.5, 0), Vector2(2.5, 0.18), Vector2(3.8, 0.18), Vector2(4.6, 0), Vector2(6, 0), Vector2(7.2, -0.14), Vector2(8.6, -0.14), Vector2(9.6, 0), Vector2(12, 0)]
var upper = -1
var lower = -1
var hand = -1

static func eligible(actor) -> bool:
	return actor.race in ["human", "orc", "dwarf", "elf", "smallfolk"]

func attach(actor, coat: String = "#55776d") -> bool:
	if not eligible(actor): return false
	if Townsfolk.available(): return _attach_townsfolk(actor, coat)
	profile = Appearance.design(str(actor.get_meta("id", actor.name)), actor.race, actor.role, Color(coat))
	context = actor.role
	var index = posmod(hash(str(actor.get_meta("id", actor.name))), MODELS.size())
	var id = MODELS[index]
	if profile.id == "brindlewick_smith": id = "peasant_1"
	elif profile.id in ["ironbell_smith", "brindlewick_merchant", "brindlewick_baker"]: id = "peasant_6"
	if not _scenes.has(id): _scenes[id] = load("res://assets/imported/people/" + id + ".scn")
	if _scenes[id] == null: return false
	actor.visual = Node3D.new(); actor.visual.name = "AuthoredHouseholdResident"; actor.add_child(actor.visual)
	actor.visual.add_to_group("batch_dynamic"); actor.visual.set_meta("cast_generation", "v26-shared-skinned")
	actor.visual.set_meta("costume", profile.costume); actor.visual.set_meta("region", profile.region)
	rig = _scenes[id].instantiate(); actor.visual.add_child(rig)
	rig.scale = Vector3(float(profile.broad), float(profile.height) / 1.82, sqrt(float(profile.broad))) * (1.82 / float(rig.get_meta("model_height", 1.82)))
	skeleton = rig.find_children("*", "Skeleton3D", true, false)[0]
	player = rig.get_node("ResidentMotion"); player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	profile.head_level = skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin.y
	for mesh in rig.find_children("*", "GeometryInstance3D", true, false):
		mesh.visibility_range_end = 88; mesh.visibility_range_end_margin = 5
		if mesh is MeshInstance3D: mesh.mesh = Appearance.palette_mesh(mesh.mesh, profile)
	actor.body_radius = 0.31 * float(profile.broad)
	var collision = CollisionShape3D.new(); collision.name = "ResidentCapsule"; collision.shape = CapsuleShape3D.new(); collision.shape.radius = actor.body_radius; collision.shape.height = profile.height; collision.position.y = profile.height * 0.5; actor.add_child(collision)
	actor.greeting = Label3D.new(); actor.greeting.name = "BriefGreeting"; actor.greeting.position.y = profile.height + 0.24; actor.greeting.font_size = 36; actor.greeting.pixel_size = 0.0045; actor.greeting.outline_size = 6; actor.greeting.modulate = Color("#f8e7ba"); actor.greeting.billboard = BaseMaterial3D.BILLBOARD_ENABLED; actor.greeting.hide(); actor.add_child(actor.greeting)
	Appearance.add_features(actor, skeleton, profile)
	var natural = AnimationLibrary.new()
	for alias in ["idle", "wait", "chat", "work", "arms"]: natural.add_animation(alias, player.get_animation("idle").duplicate())
	player.add_animation_library("natural", natural)
	initial_phase = float(posmod(hash(str(actor.name)), 1000)) * 0.001
	if Motions.available():
		motions = Motions.library_for(id, player, skeleton)
		if motions != null:
			player.add_animation_library("mocap", motions)
			walk_ground_speed = Motions.ground_speed(motions)
			idle_clip = "mocap/idle_a" if initial_phase < 0.5 else "mocap/idle_b"
			idle_switch = 8.0 + initial_phase * 9.0
	upper = skeleton.find_bone("Upperarm_R"); lower = skeleton.find_bone("Lowerarm_R"); hand = skeleton.find_bone("Hand_R")
	neck = skeleton.find_bone("Neck_01"); head_bone = skeleton.find_bone("Head")
	animate(0, false, false)
	return true

## The generated townsfolk (scripts/townsfolk.gd): a baked body for the person's race, sex
## and trade, their own hair, beard and hat, and their own colours.
func _attach_townsfolk(actor, coat: String) -> bool:
	var id := str(actor.get_meta("id", actor.name))
	var l: Dictionary = Townsfolk.look(id, actor.race, actor.role, Color(coat), str(actor.get_meta("name", "")))
	context = actor.role
	actor.visual = Node3D.new(); actor.visual.name = "Townsfolk"; actor.add_child(actor.visual)
	actor.visual.add_to_group("batch_dynamic"); actor.visual.set_meta("cast_generation", "townsfolk-1")
	actor.visual.set_meta("costume", l.outfit); actor.visual.set_meta("region", l.region)
	actor.visual.set_meta("race_features", l.race)
	rig = Townsfolk.dress(actor.visual, l)
	if rig == null:
		actor.visual.queue_free(); actor.visual = null
		return false
	skeleton = rig.find_children("*", "Skeleton3D", true, false)[0]
	player = rig.get_node("ResidentMotion"); player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var height: float = float(rig.get_meta("model_height", 1.8)) * float(l.size)
	var broad: float = {"human": 1.0, "elf": 0.86, "dwarf": 1.3, "orc": 1.42, "smallfolk": 0.8}.get(l.race, 1.0)
	profile = {"id": l.id, "race": l.race, "role": l.role, "height": height, "broad": broad, "costume": l.outfit, "region": l.region, "look": l}
	profile.head_level = skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin.y
	for mesh in rig.find_children("*", "GeometryInstance3D", true, false):
		mesh.visibility_range_end = 88; mesh.visibility_range_end_margin = 5
	actor.body_radius = 0.28 * broad
	var collision = CollisionShape3D.new(); collision.name = "ResidentCapsule"; collision.shape = CapsuleShape3D.new(); collision.shape.radius = actor.body_radius; collision.shape.height = maxf(height, actor.body_radius * 2.0 + 0.05); collision.position.y = height * 0.5; actor.add_child(collision)
	actor.greeting = Label3D.new(); actor.greeting.name = "BriefGreeting"; actor.greeting.position.y = height + 0.24; actor.greeting.font_size = 36; actor.greeting.pixel_size = 0.0045; actor.greeting.outline_size = 6; actor.greeting.modulate = Color("#f8e7ba"); actor.greeting.billboard = BaseMaterial3D.BILLBOARD_ENABLED; actor.greeting.hide(); actor.add_child(actor.greeting)
	actor.head = skeleton.get_node_or_null("HeadPieces")
	var natural = AnimationLibrary.new()
	for alias in ["idle", "wait", "chat", "work", "arms"]: natural.add_animation(alias, player.get_animation("idle").duplicate())
	player.add_animation_library("natural", natural)
	initial_phase = float(posmod(hash(str(actor.name)), 1000)) * 0.001
	if Motions.available():
		# Each race has its own leg length, so each gets its own corrected clips.
		var model_id := "townsfolk_%s_%s" % [l.race, "f" if l.female else "m"]
		motions = Motions.library_for(model_id, player, skeleton)
		if motions != null:
			player.add_animation_library("mocap", motions)
			var stride := skeleton.get_bone_global_rest(skeleton.find_bone("Pelvis")).origin.y / 0.923
			walk_ground_speed = Motions.ground_speed(motions) * stride * float(l.size)
			idle_clip = "mocap/idle_a" if initial_phase < 0.5 else "mocap/idle_b"
			idle_switch = 8.0 + initial_phase * 9.0
	upper = skeleton.find_bone("Upperarm_R"); lower = skeleton.find_bone("Lowerarm_R"); hand = skeleton.find_bone("Hand_R")
	neck = skeleton.find_bone("Neck_01"); head_bone = skeleton.find_bone("Head")
	animate(0, false, false)
	return true


func _aim(bone: int, child: int, target: Vector3, weight: float) -> void:
	if bone < 0 or child < 0: return
	var global = skeleton.get_bone_global_pose(bone); var from = skeleton.get_bone_global_pose(child).origin - global.origin
	var to = target - global.origin
	if from.length_squared() < 1.0e-05 or to.length_squared() < 1.0e-05: return
	var q = global.basis.get_rotation_quaternion()
	var delta = q.inverse() * Quaternion(from.normalized(), to.normalized()) * q
	skeleton.set_bone_pose_rotation(bone, (skeleton.get_bone_pose_rotation(bone) * Quaternion.IDENTITY.slerp(delta, weight)).normalized())
	skeleton.force_update_all_bone_transforms()
func animate(dt: float, moving: bool, greeting: bool, counter_task: Vector3 = Vector3.INF) -> void:
	if player == null or dt < 0: return
	if dt == 0 and elapsed > 0: return
	var next = "walk" if moving else "natural/wait"
	if motions != null:
		# Alternate between two idles every so often, and talk while greeting someone.
		idle_switch -= dt
		if idle_switch <= 0.0 and not moving:
			idle_clip = "mocap/idle_b" if idle_clip == "mocap/idle_a" else "mocap/idle_a"
			idle_switch = 9.0 + fposmod(initial_phase * 37.0 + elapsed, 7.0)
		next = "mocap/walk" if moving else ("mocap/talk" if greeting else idle_clip)
	if next != motion:
		var blend := 0.18 if motions == null else (0.28 if moving or motion.ends_with("walk") else 0.55)
		player.play(next, blend); motion = next
		if elapsed == 0: player.seek(initial_phase * player.get_animation(next).length, true)
	player.speed_scale = clampf(travel_speed / walk_ground_speed, 0.15, 2.5) if moving else 1.0
	player.advance(dt); elapsed += dt
	gaze_weight = lerpf(gaze_weight, 0.0 if moving or greeting else 1.0, 1 - exp(-dt * 6))
	if gaze_weight > 0.0001:
		var phase = fposmod(elapsed + initial_phase * 12, 12.0); var yaw = 0.0
		for i in range(GLANCES.size() - 1):
			if phase <= GLANCES[i + 1].x:
				var blend = smoothstep(GLANCES[i].x, GLANCES[i + 1].x, phase)
				yaw = lerpf(GLANCES[i].y, GLANCES[i + 1].y, blend) * gaze_weight; break
		for link in [[neck, 0.45], [head_bone, 0.55]]:
			if link[0] < 0: continue
			var q = Quaternion(Vector3.UP, yaw * link[1]) * Quaternion(Vector3.RIGHT, absf(yaw) * 0.12 * link[1])
			skeleton.set_bone_pose_rotation(link[0], (skeleton.get_bone_pose_rotation(link[0]) * q).normalized())
		skeleton.force_update_all_bone_transforms()
	wave_weight = lerpf(wave_weight, 1.0 if greeting and not moving else 0.0, 1 - exp(-dt * 6))
	if wave_weight > 0.0001 and upper >= 0:
		var shoulder = skeleton.get_bone_global_pose(upper).origin


		var side = -1.0 if shoulder.x < 0 else 1.0
		_aim(upper, lower, shoulder + Vector3(side * 0.38, -0.08, 0.16), wave_weight)
		_aim(lower, hand, shoulder + Vector3(side * (0.25 + sin(elapsed * 5) * 0.035), 0.59, 0.28), wave_weight)
	task_weight = lerpf(task_weight, 1.0 if counter_task.is_finite() else 0.0, 1.0 - exp(-dt * 5.5))
	if task_weight > 0.001 and counter_task.is_finite() and upper >= 0 and lower >= 0:
		var target := skeleton.to_local(counter_task)
		var rhythm: float = elapsed * (5.3 if context == "smith" else 3.1) + initial_phase * TAU
		target.x += sin(rhythm) * 0.07
		target.y += 0.045 + absf(cos(rhythm)) * 0.1
		var shoulder: Vector3 = skeleton.get_bone_global_pose(upper).origin
		var crooked := target.lerp(shoulder, 0.38) + Vector3(signf(shoulder.x) * 0.11, -0.12, 0)
		_aim(upper, lower, crooked, task_weight * 0.84)
		_aim(lower, hand, target, task_weight * 0.86)
