extends SceneTree
## Fits weapon moves to how the weapon is really held and used. Each job names an enemy, one
## of its attack styles and, for key moments of that style, where the weapon hand should be
## and which way the weapon should point:
##   h    the hand (the grip), from the weapon shoulder in arm lengths: x right, y up, z toward
##        Mr. Justice (in the enemy's frame, so the body's own lean and lunge are included);
##   d    the weapon's direction, grip to tip; or aim: "chest" / "ground" to point it at
##        Mr. Justice's chest or the ground at his feet;
##   gs   how far the lead hand has slid up a haft (a sledgehammer swing), metres;
##   o    the off hand (a shield or a lantern), from its own shoulder in arm lengths;
##   edge true when the blade's edge, not its flat, should lead along the swing.
## It solves the weapon arm (rotation and elbow) for the hand, then the wrist for the
## direction and edge, then the off arm, and writes tools/swing_solutions.json, which
## tools/gen_attack_choreo.py folds back into the generated choreography.
##   godot --headless --path . --script res://tools/solve_swings.gd
## Two-handed weapons need no off-hand targets: the runtime closes the off hand on the grip.

const Enemy = preload("res://scripts/enemy.gd")
const Choreo = preload("res://scripts/enemy_attack_choreo.gd")


const JOBS := [
	# Longsword, both hands: Oberhau from vom Tag, through to Alber, back to Pflug.
	["mourning_knight", "overhead_cut", {
		"0.55": {"h": [-0.35, 0.95, 0.1], "d": [0.1, 0.6, -0.8]},
		"0.88": {"h": [-0.35, 1.0, -0.05], "d": [0.1, 0.15, -1.0]},
		"0.95": {"h": [-0.35, 0.85, 0.45], "d": [0.0, 1.0, 0.15]},
		"1.00": {"h": [-0.35, -0.4, 0.85], "aim": "chest", "edge": true},
		"1.12": {"h": [-0.5, -0.55, 0.65], "d": [-0.35, -0.8, 0.5], "edge": true},
		"1.30": {"h": [-0.5, -0.6, 0.6], "d": [-0.35, -0.85, 0.45]},
		"1.65": {"rest": 0.5}}],
	# Unterhau: from the low tail guard behind the right hip, rising across to high left.
	["mourning_knight", "rising_slash", {
		"0.60": {"h": [0.0, -0.85, -0.25], "d": [0.3, -0.45, -0.85]},
		"0.88": {"h": [0.05, -0.85, -0.35], "d": [0.35, -0.3, -0.9]},
		"0.95": {"h": [-0.2, -0.75, 0.3], "d": [0.45, -0.45, 0.75]},
		"1.00": {"h": [-0.3, -0.55, 0.8], "aim": "chest", "edge": true},
		"1.15": {"h": [-0.55, 0.7, 0.45], "d": [-0.35, 0.85, -0.2], "edge": true},
		"1.32": {"h": [-0.55, 0.75, 0.4], "d": [-0.35, 0.9, -0.2]},
		"1.65": {"rest": 0.5}}],
	["mourning_knight", "blade_sky", {
		"0.50": {"h": [-0.3, 1.1, 0.15], "d": [0.0, 1.0, 0.05]},
		"0.88": {"h": [-0.3, 1.15, 0.1], "d": [0.0, 1.0, 0.0]},
		"1.00": {"h": [-0.35, -0.45, 0.85], "aim": "chest"},
		"1.20": {"h": [-0.35, -0.47, 0.83], "aim": "chest"},
		"1.65": {"rest": 0.5}}],
	# Greatsword in one hand behind a chocolate-bar shield: the shield keeps the body covered
	# and only gives way as the blade passes.
	["cocoa_knight", "diagonal_cut", {
		"0.60": {"h": [0.0, 0.55, -0.2], "d": [0.15, 0.45, -0.85], "o": [0.3, -0.3, 0.6]},
		"0.88": {"h": [0.05, 0.6, -0.3], "d": [0.2, 0.0, -1.0], "o": [0.3, -0.3, 0.65]},
		"0.95": {"h": [-0.05, 0.55, 0.35], "d": [0.2, 1.0, 0.1], "o": [0.25, -0.35, 0.55]},
		"1.00": {"h": [-0.2, -0.3, 0.85], "aim": "chest", "edge": true, "o": [0.1, -0.45, 0.45]},
		"1.12": {"h": [-0.5, -0.4, 0.55], "d": [-0.55, -0.6, 0.5], "edge": true, "o": [0.0, -0.5, 0.4]},
		"1.30": {"h": [-0.5, -0.42, 0.52], "d": [-0.55, -0.65, 0.45], "o": [0.05, -0.5, 0.45]},
		"1.65": {"rest": 0.5, "o": [0.3, -0.3, 0.6]}}],
	# A thrust keeps the point on the line the whole way: the arm extends first, then the lunge.
	["cocoa_knight", "greatsword_thrust", {
		"0.60": {"h": [0.0, -0.2, -0.2], "aim": "chest", "o": [0.3, -0.25, 0.65]},
		"0.88": {"h": [0.05, -0.15, -0.35], "aim": "chest", "o": [0.3, -0.2, 0.7]},
		"0.95": {"h": [-0.05, -0.25, 0.35], "aim": "chest", "o": [0.2, -0.3, 0.55]},
		"1.00": {"h": [-0.15, -0.35, 0.9], "aim": "chest", "o": [0.05, -0.45, 0.35]},
		"1.12": {"h": [-0.15, -0.35, 0.88], "aim": "chest", "o": [0.05, -0.45, 0.35]},
		"1.60": {"rest": 0.5, "o": [0.3, -0.3, 0.6]}}],
	# Shield punch, surface first, with the sword cocked back ready to follow.
	["cocoa_knight", "shield_bash", {
		"0.60": {"h": [0.15, 0.25, -0.3], "d": [0.0, 0.75, 0.65], "o": [0.35, -0.2, 0.3]},
		"0.88": {"h": [0.15, 0.3, -0.35], "d": [0.0, 0.75, 0.6], "o": [0.35, -0.2, 0.25]},
		"1.00": {"h": [0.1, 0.25, -0.2], "d": [0.0, 0.7, 0.7], "o": [0.3, -0.05, 0.95]},
		"1.08": {"h": [0.1, 0.25, -0.2], "d": [0.0, 0.7, 0.7], "o": [0.3, -0.05, 0.95]},
		"1.30": {"h": [0.1, -0.1, 0.4], "d": [0.0, 0.5, 1.0], "o": [0.3, -0.2, 0.7]},
		"1.65": {"rest": 0.5, "o": [0.3, -0.3, 0.6]}}],
	# One-handed sword with a lantern in the other hand, swung back for balance.
	["blackthorn_regent", "royal_cleave", {
		"0.55": {"h": [0.0, 0.95, 0.0], "d": [0.0, 0.75, -0.65], "o": [0.20, -0.60, 0.25]},
		"0.88": {"h": [0.0, 1.0, -0.15], "d": [0.05, 0.1, -1.0], "o": [0.10, -0.62, 0.12]},
		"0.95": {"h": [-0.05, 0.85, 0.4], "d": [0.0, 1.0, 0.15], "o": [0.10, -0.62, 0.12]},
		"1.00": {"h": [-0.15, -0.35, 0.9], "aim": "chest", "edge": true, "o": [0.00, -0.62, 0.12]},
		"1.20": {"h": [-0.2, -0.6, 0.75], "d": [0.0, -0.85, 0.5], "edge": true, "o": [0.00, -0.62, 0.12]},
		"1.40": {"h": [-0.2, -0.62, 0.72], "d": [0.0, -0.85, 0.45], "o": [0.05, -0.62, 0.12]},
		"1.70": {"rest": 0.5, "o": [0.25, -0.55, 0.35]}}],
	# A flat cut driven by the hips, carried well past the centre line before it is stopped.
	["blackthorn_regent", "sword_sweep", {
		"0.60": {"h": [0.55, 0.05, -0.35], "d": [0.45, 0.1, -0.85], "o": [0.25, -0.55, 0.45]},
		"0.88": {"h": [0.6, 0.1, -0.45], "d": [0.35, 0.1, -0.95], "o": [0.30, -0.50, 0.50]},
		"0.95": {"h": [0.6, -0.05, 0.4], "d": [0.95, -0.1, -0.15], "o": [0.15, -0.60, 0.20]},
		"1.00": {"h": [0.0, -0.2, 0.95], "aim": "chest", "edge": true, "o": [-0.05, -0.62, 0.12]},
		"1.12": {"h": [-0.75, -0.2, 0.5], "d": [-0.95, -0.25, 0.25], "edge": true, "o": [-0.05, -0.60, 0.12]},
		"1.30": {"h": [-0.75, -0.22, 0.48], "d": [-0.95, -0.3, 0.2], "o": [0.00, -0.60, 0.12]},
		"1.65": {"rest": 0.5, "o": [0.25, -0.55, 0.35]}}],
	["blackthorn_regent", "thorn_sky", {
		"0.50": {"h": [0.0, 1.05, 0.15], "d": [0.0, 1.0, 0.05], "o": [0.25, -0.50, 0.45]},
		"0.88": {"h": [0.0, 1.1, 0.1], "d": [0.0, 1.0, 0.0], "o": [0.25, -0.50, 0.45]},
		"1.00": {"h": [-0.1, -0.35, 0.9], "aim": "chest", "o": [0.15, -0.60, 0.20]},
		"1.20": {"h": [-0.1, -0.37, 0.88], "aim": "chest", "o": [0.15, -0.60, 0.20]},
		"1.65": {"rest": 0.5, "o": [0.25, -0.55, 0.35]}}],
	# Sledgehammer: off hand fixed at the butt, the lead hand starts up near the head and
	# slides down to meet it as the head falls; gravity and the drop do the work.
	["shard_sentinel", "hammer_quake", {
		"0.65": {"h": [-0.3, 0.8, -0.05], "d": [0.15, 0.45, -0.85], "gs": 0.45},
		"0.90": {"h": [-0.3, 0.9, -0.15], "d": [0.1, -0.25, -0.95], "gs": 0.5},
		"0.96": {"h": [-0.35, 0.75, 0.4], "d": [0.0, 1.0, 0.25], "gs": 0.3},
		"1.00": {"h": [-0.35, -0.6, 0.8], "aim": "ground", "gs": 0.0},
		"1.30": {"h": [-0.35, -0.62, 0.78], "aim": "ground", "gs": 0.0},
		"1.65": {"rest": 0.5}}],
	["shard_sentinel", "maul_nova", {
		"0.60": {"h": [-0.3, 0.8, -0.05], "d": [0.15, 0.45, -0.85], "gs": 0.45},
		"0.88": {"h": [-0.3, 0.9, -0.15], "d": [0.1, 0.0, -1.0], "gs": 0.5},
		"0.95": {"h": [-0.35, 0.75, 0.35], "d": [0.0, 1.0, 0.2], "gs": 0.3},
		"1.00": {"h": [-0.35, -0.65, 0.7], "aim": "ground", "gs": 0.0},
		"1.30": {"h": [-0.35, -0.67, 0.68], "aim": "ground", "gs": 0.0},
		"1.65": {"rest": 0.5}}],
	["shard_sentinel", "maul_sweep", {
		"0.60": {"h": [0.35, 0.05, -0.35], "d": [0.55, 0.3, -0.75], "gs": 0.35},
		"0.88": {"h": [0.4, 0.1, -0.45], "d": [0.6, 0.35, -0.7], "gs": 0.4},
		"0.95": {"h": [0.15, -0.45, 0.4], "d": [0.9, 0.2, -0.25], "gs": 0.15},
		"1.00": {"h": [-0.25, -0.35, 0.85], "aim": "chest", "gs": 0.0},
		"1.15": {"h": [-0.7, -0.25, 0.4], "d": [-0.95, 0.1, 0.2], "gs": 0.0},
		"1.35": {"h": [-0.7, -0.27, 0.38], "d": [-0.9, 0.1, 0.25], "gs": 0.0},
		"1.65": {"rest": 0.5}}],
	# One-handed club: chambered behind the shoulder, the elbow leads, the wrist snaps last.
	["frost_brute", "club_smash", {
		"0.60": {"h": [-0.05, 0.45, -0.2], "d": [0.1, 0.35, -0.95]},
		"0.88": {"h": [0.0, 0.5, -0.3], "d": [0.15, -0.25, -0.95]},
		"0.95": {"h": [-0.1, 0.45, 0.35], "d": [0.0, 1.0, 0.15]},
		"1.00": {"h": [-0.25, -0.2, 0.85], "aim": "chest"},
		"1.18": {"h": [-0.3, -0.6, 0.6], "aim": "ground"},
		"1.40": {"h": [-0.3, -0.62, 0.58], "aim": "ground"},
		"1.65": {"rest": 0.5}}],
	# The was-sceptre is chopped down head first like a poleaxe, then planted again.
	["glass_anubid", "sceptre_chop", {
		"0.60": {"h": [0.0, 0.6, -0.1], "d": [0.05, 0.6, -0.8]},
		"0.88": {"h": [0.05, 0.7, -0.2], "d": [0.05, 0.3, -0.95]},
		"0.95": {"h": [-0.05, 0.6, 0.35], "d": [0.0, 1.0, 0.1]},
		"1.00": {"h": [-0.15, 0.0, 0.85], "aim": "chest"},
		"1.15": {"h": [-0.2, -0.3, 0.75], "aim": "ground"},
		"1.35": {"h": [-0.2, -0.32, 0.72], "aim": "ground"},
		"1.70": {"rest": 0.5}}],
]

var actor
var rig: Dictionary
var arm_index := 0
var off_index := -1
var arm_len := 1.0
var off_len := 1.0
var off_hand := Vector3.ZERO
var width_local := Vector3.ZERO

func _initialize() -> void: _run()

func _pose(t: float) -> void:
	actor.windup = 0.0; actor.recovery = 0.0; actor.charge_time = 0.0
	actor.windup_total = float(actor.profile.windup)
	if t < 1.0: actor.windup = actor.windup_total * (1.0 - t)
	elif t > 1.0: actor.recovery = float(actor.profile.recovery) * (2.0 - t)
	else: actor.windup = 0.000001
	actor.clock = 1.3
	actor._animate(0.0, 0.0)

func _local(world: Vector3) -> Vector3:
	var p: Vector3 = actor.global_transform.affine_inverse() * world
	return Vector3(p.x, p.y, -p.z)

func _local_dir(world: Vector3) -> Vector3:
	var p: Vector3 = actor.global_transform.basis.inverse() * world
	return Vector3(p.x, p.y, -p.z).normalized()

func _grip() -> Vector3: return _local(rig.pivot.global_position)
func _dir() -> Vector3: return _local_dir(rig.pivot.global_basis * rig.axis)
func _width() -> Vector3: return _local_dir(rig.pivot.global_basis * width_local)
func _shoulder(i: int) -> Vector3: return _local(actor.arms[i].global_position)
func _off_hand() -> Vector3: return _local(actor.forearms[off_index].global_transform * off_hand)

func _far_point(fore: Node3D, mesh_name: String) -> Vector3:
	var best := Vector3.ZERO
	var mesh: Node3D = fore.get_node_or_null(mesh_name)
	if mesh == null: return best
	var space: Transform3D = fore.global_transform.affine_inverse()
	for mi in [mesh] + mesh.find_children("*", "MeshInstance3D", true, false):
		if not (mi is MeshInstance3D): continue
		for s in mi.mesh.get_surface_count():
			for v in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = space * (mi.global_transform * v)
				if p.length() > best.length(): best = p
	return best

## The blade's width: the direction, across its length, in which its points spread most.
func _blade_width() -> Vector3:
	var slider: Node3D = rig.slider
	var pts: Array = []
	var space: Transform3D = rig.pivot.global_transform.affine_inverse()
	for mi in slider.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			for v in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]: pts.append(space * (mi.global_transform * v))
	var axis: Vector3 = rig.axis
	var best := Vector3.ZERO
	var spread := -1.0
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	for k in 36:
		var w := side.rotated(axis, PI * float(k) / 36.0)
		var lo := INF; var hi := -INF
		for p in pts:
			var d: float = p.dot(w)
			lo = minf(lo, d); hi = maxf(hi, d)
		if hi - lo > spread: spread = hi - lo; best = w
	return best

## How far a pose is from what a real arm does: the upper arm stays in front of the torso
## (no winding back behind it), the elbow points down and out (never up or toward the
## target), and the weapon leaves the fist within a wrist's reach of the forearm line.
func _anatomy(i: int, hand_world: Vector3, blade: Vector3) -> float:
	var body: Basis = actor.model.global_basis.orthonormalized().inverse()
	var to_body := func(v: Vector3) -> Vector3:
		var b: Vector3 = body * v
		return Vector3(b.x, b.y, -b.z)
	var shoulder: Vector3 = actor.arms[i].global_position
	var elbow: Vector3 = actor.forearms[i].global_position
	var side := 1.0 if (actor.model.global_transform.affine_inverse() * shoulder).x > 0.0 else -1.0
	var upper: Vector3 = to_body.call(elbow - shoulder).normalized()
	var pen := 0.0
	pen += pow(maxf(0.0, -0.3 - upper.z), 2.0) * 8.0          # not swung back behind the body
	pen += pow(maxf(0.0, -0.5 - upper.x * side), 2.0) * 4.0    # not wrapped far across the chest
	var reach: Vector3 = to_body.call(hand_world - shoulder)
	var line := reach.normalized()
	var off: Vector3 = to_body.call(elbow - shoulder)
	off -= line * off.dot(line)
	if off.length() > 0.04 and reach.length() > 0.05:
		var pole := Vector3(side * 0.55, -1.0, -0.3).normalized()
		pole -= line * pole.dot(line)
		if pole.length() > 0.15:
			var c := off.normalized().dot(pole.normalized())
			pen += pow(maxf(0.0, 0.2 - c), 2.0) * 6.0 + (1.0 - c) * 0.12
	if blade != Vector3.ZERO:
		var fore: Vector3 = to_body.call(hand_world - elbow).normalized()
		var angle := fore.angle_to(to_body.call(blade).normalized())
		pen += pow(maxf(0.0, angle - deg_to_rad(105.0)), 2.0) * 6.0
	return pen

func _weapon_anatomy() -> float:
	return _anatomy(arm_index, rig.pivot.global_position, rig.pivot.global_basis * rig.axis)

func _descend(params: Array, lows: Array, highs: Array, cost: Callable, steps: Array) -> Array:
	var best: float = cost.call(params)
	for step in steps:
		var improved := true
		var rounds := 0
		while improved and rounds < 25:
			improved = false; rounds += 1
			for k in params.size():
				for sign in [-1.0, 1.0]:
					var trial := params.duplicate()
					trial[k] = clampf(float(trial[k]) + sign * step, lows[k], highs[k])
					var c: float = cost.call(trial)
					if c < best - 0.000001: best = c; params = trial; improved = true
	return params

func _run() -> void:
	await process_frame
	var only := OS.get_environment("ONLY")
	var results := {}
	if FileAccess.file_exists("res://tools/swing_solutions.json"):
		results = JSON.parse_string(FileAccess.get_file_as_string("res://tools/swing_solutions.json"))
	for job in JOBS:
		var style: String = job[1]
		if only != "" and not (style in only.split(",")): continue
		actor = Enemy.new(); actor.configure_species(job[0]); root.add_child(actor)
		await process_frame
		actor.attack_style = style
		_pose(-1.0)
		rig = Choreo.weapon_rig(actor)
		arm_index = int(rig.arm)
		off_index = -1
		for i in actor.arms.size(): if i != arm_index: off_index = i; break
		var arm_key := "a0" if arm_index % 2 == 0 else "a1"
		var off_key := "a1" if arm_key == "a0" else "a0"
		# Arm lengths, from the rest pose.
		actor.windup = 0.0; actor.recovery = 0.0; actor._animate(0.0, 0.0)
		arm_len = _grip().distance_to(_shoulder(arm_index))
		var hand_name := ""
		for spec in Choreo.WEAPONS[job[0]]: hand_name = spec.hand; break
		if off_index >= 0:
			off_hand = _far_point(actor.forearms[off_index], hand_name)
			off_len = _off_hand().distance_to(_shoulder(off_index))
		width_local = _blade_width()
		var rest_hand := _grip()
		var rest_dir := _dir()
		var reach := float(actor.profile.reach)
		var chest := Vector3(0, 1.0, reach * 0.95)
		var ground := Vector3(0, 0.05, reach * 0.85)
		var keys: Array = Choreo.STYLES[style].duplicate(true)
		Choreo.overrides[style] = keys
		var targets: Dictionary = job[2]
		# Absolute targets for every key, so a cut can know which way it is moving.
		var abs_hand := {}
		var abs_dir := {}
		for key in keys:
			var label := "%.2f" % float(key[0])
			if not targets.has(label): continue
			Choreo._cache.clear()
			_pose(float(key[0]))
			var tg: Dictionary = targets[label]
			if tg.has("rest"):
				# Part way home from the previous key, so the settle into the idle pose is short.
				var last: String = abs_hand.keys()[-1]
				var u := float(tg.rest)
				abs_hand[label] = (abs_hand[last] as Vector3).lerp(rest_hand, u)
				abs_dir[label] = (abs_dir[last] as Vector3).slerp(rest_dir, u).normalized()
				continue
			var h: Vector3 = _shoulder(arm_index) + Vector3(tg.h[0], tg.h[1], tg.h[2]) * arm_len
			abs_hand[label] = h
			if tg.has("aim"):
				# Chest: the blade's strong (three quarters along) meets Mr. Justice's chest
				# height; ground: the head comes down on the ground. Either way it points ahead,
				# toward the centre line.
				var reach_along: float = (rig.length + float(rig.to_butt)) * (0.75 if tg.aim == "chest" else 0.95)
				var height: float = chest.y if tg.aim == "chest" else ground.y
				var dy := clampf((height - h.y) / maxf(0.1, reach_along), -0.97, 0.6)
				var flat := Vector3(-h.x * 0.35, 0.0, 1.0).normalized() * sqrt(1.0 - dy * dy)
				abs_dir[label] = Vector3(flat.x, dy, flat.z).normalized()
			else: abs_dir[label] = Vector3(tg.d[0], tg.d[1], tg.d[2]).normalized()
		var labels: Array = abs_hand.keys()
		var length: float = rig.length
		var report := "%s/%s L=%.2f" % [job[0], style, arm_len]
		var solved := {}
		var prev_arm := []
		var prev_wrist := [0.0, 0.0, 0.0]
		var prev_off: Array = []
		var prev_t := 0.0
		for key in keys:
			var label := "%.2f" % float(key[0])
			if not abs_hand.has(label): continue
			var tg: Dictionary = targets[label]
			var d: Dictionary = key[2]
			var t := float(key[0])
			var t_mid := (t + prev_t) * 0.5
			var H: Vector3 = abs_hand[label]
			var D: Vector3 = abs_dir[label]
			var gs := float(tg.get("gs", 0.0))
			var floor_y := -0.05 if str(tg.get("aim", "")) == "ground" else 0.15
			d["gs"] = gs
			var at := labels.find(label)
			var swing := Vector3.ZERO
			if tg.get("edge", false) and at > 0 and at < labels.size() - 1:
				var a: String = labels[at - 1]; var b: String = labels[at + 1]
				swing = ((abs_hand[b] + abs_dir[b] * length) - (abs_hand[a] + abs_dir[a] * length)).normalized()
			var start: Vector3 = d.get(arm_key, Vector3.ZERO)
			var seeds: Array = [[start.x, start.y, start.z, float(d.get("fa", 0.0))]]
			if not prev_arm.is_empty(): seeds.push_front(prev_arm)
			for extra in [[0.0, 0.0, 0.0, -0.3], [1.2, 0.0, 0.2, -0.8], [2.4, 0.0, 0.3, -1.2], [0.6, 0.0, 0.3, -1.5], [1.6, 0.4, 0.0, -1.8]]: seeds.append(extra)
			# 1) the arm and elbow put the grip on the hand target
			d["wr"] = Vector3(prev_wrist[0], prev_wrist[1], prev_wrist[2])
			var hand_cost := func(v: Array) -> float:
				d[arm_key] = Vector3(v[0], v[1], v[2]); d["fa"] = v[3]
				Choreo._cache.clear()
				_pose(t_mid)
				var path := _weapon_anatomy()
				_pose(t)
				var reg := 0.0
				if not prev_arm.is_empty():
					for k in 4: reg += pow(float(v[k]) - float(prev_arm[k]), 2.0)
				for k in 3: reg += pow(float(v[k]), 2.0) * 0.5
				return _grip().distance_squared_to(H) * 4.0 + reg * 0.004 + (_weapon_anatomy() + path) * 1.5
			var best_arm: Array = []
			var best_c := INF
			for seed in seeds:
				var got := _descend(seed, [-3.4, -3.4, -3.4, -2.4], [3.4, 3.4, 3.4, 0.1], hand_cost, [0.5, 0.25, 0.12, 0.06, 0.03])
				var c: float = hand_cost.call(got)
				if c < best_c: best_c = c; best_arm = got
			best_arm = _descend(best_arm, [-3.4, -3.4, -3.4, -2.4], [3.4, 3.4, 3.4, 0.1], hand_cost, [0.015])
			hand_cost.call(best_arm)
			# 2) the wrist turns the weapon onto its line (and its edge into the cut)
			var wrist_cost := func(w: Array) -> float:
				d["wr"] = Vector3(w[0], w[1], w[2])
				Choreo._cache.clear(); _pose(t)
				var c := pow(length, 2.0) * _dir().distance_squared_to(D) * (1.6 if tg.has("aim") else 0.6)
				if swing != Vector3.ZERO: c += pow(length, 2.0) * 0.25 * (1.0 - pow(_width().dot(swing), 2.0))
				# Keep the tip out of the ground (a hammer or club meant to strike it may touch).
				var tip_y: float = (_grip() + _dir() * (length + float(rig.to_butt) - gs)).y
				c += pow(maxf(0.0, floor_y - tip_y), 2.0) * 40.0
				for k in 3: c += pow(maxf(0.0, absf(float(w[k])) - 1.5), 2.0) * 8.0 + pow(float(w[k]), 2.0) * 0.01
				return c
			var best_wrist: Array = []
			best_c = INF
			for seed in [prev_wrist, [0.0, 0.0, 0.0]]:
				var got := _descend(seed.duplicate(), [-2.4, -2.4, -2.4], [2.4, 2.4, 2.4], wrist_cost, [0.5, 0.25, 0.12, 0.06, 0.03, 0.015])
				var c: float = wrist_cost.call(got)
				if c < best_c: best_c = c; best_wrist = got
			wrist_cost.call(best_wrist)
			# 3) together: the arm's own twist about the shoulder-hand line can turn the weapon
			# too, so a natural wrist and the right line can both be had.
			var joint_cost := func(v: Array) -> float:
				var c: float = hand_cost.call(v.slice(0, 4)) * 6.0
				return c + wrist_cost.call(v.slice(4, 7))
			var joint := _descend(best_arm + best_wrist, [-3.4, -3.4, -3.4, -2.4, -2.4, -2.4, -2.4], [3.4, 3.4, 3.4, 0.1, 2.4, 2.4, 2.4], joint_cost, [0.25, 0.12, 0.06, 0.03, 0.015])
			joint_cost.call(joint)
			best_arm = joint.slice(0, 4); best_wrist = joint.slice(4, 7)
			prev_arm = best_arm; prev_wrist = best_wrist; prev_t = t
			var entry := {"arm": arm_key, "v": [best_arm[0], best_arm[1], best_arm[2]], "fa": best_arm[3],
				"wr": best_wrist, "gs": gs}
			var miss_h := _grip().distance_to(H)
			var miss_d := rad_to_deg(_dir().angle_to(D))
			report += "  %s h%.2fm d%.0f°" % [label, miss_h, miss_d]
			if swing != Vector3.ZERO: report += " e%.2f" % absf(_width().dot(swing))
			# 3) the off hand (a shield, a lantern) on its own target
			if tg.has("o") and off_index >= 0:
				var O: Vector3 = _shoulder(off_index) + Vector3(tg.o[0], tg.o[1], tg.o[2]) * off_len
				var off_start: Vector3 = d.get(off_key, Vector3.ZERO)
				var off_cost := func(v: Array) -> float:
					d[off_key] = Vector3(v[0], v[1], v[2]); d["fb"] = v[3]
					Choreo._cache.clear(); _pose(t)
					var off_err: float = _off_hand().distance_squared_to(O)
					var off_pen := _anatomy(off_index, actor.forearms[off_index].global_transform * off_hand, Vector3.ZERO)
					_pose(t_mid)
					off_pen += _anatomy(off_index, actor.forearms[off_index].global_transform * off_hand, Vector3.ZERO)
					_pose(t)
					return off_err * 4.0 + (pow(float(v[0]), 2.0) + pow(float(v[1]), 2.0) + pow(float(v[2]), 2.0)) * 0.002 + off_pen * 1.5
				var got: Array = []
				var got_c := INF
				var off_seeds: Array = [[off_start.x, off_start.y, off_start.z, float(d.get("fb", 0.0))], [0.0, 0.0, 0.0, -0.3], [1.2, 0.0, 0.0, -1.0], [0.8, 0.5, 0.0, -1.4], [0.8, -0.5, 0.0, -1.4], [0.6, 0.0, 0.3, -1.6]]
				if not prev_off.is_empty(): off_seeds.push_front(prev_off)
				for seed in off_seeds:
					var tried := _descend(seed, [-3.4, -3.4, -3.4, -2.4], [3.4, 3.4, 3.4, 0.1], off_cost, [0.5, 0.25, 0.12, 0.06, 0.03, 0.015])
					var tc: float = off_cost.call(tried)
					if tc < got_c: got_c = tc; got = tried
				off_cost.call(got)
				prev_off = got
				entry["off"] = off_key; entry["ov"] = [got[0], got[1], got[2]]; entry["fb"] = got[3]
				report += " o%.2fm" % _off_hand().distance_to(O)
			solved[label] = entry
		print(report)
		results[style] = solved
		Choreo.overrides.erase(style)
		Choreo._cache.clear()
		actor.free()
	var file := FileAccess.open("res://tools/swing_solutions.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(results, "  "))
	file.close()
	print("WROTE swing_solutions.json")
	quit()
