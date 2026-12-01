extends SceneTree
## Fits weapon swings to where the weapon's tip should be. For each job (an enemy, the
## weapon it holds and one of its attack styles), and for each key moment of that style,
## it searches the weapon arm's rotation and the forearm bend so the tip lands on the
## target (metres, in the enemy's frame: x right, y up, z toward Mr. Justice), with the
## rest of the pose as authored. Writes tools/swing_solutions.json, which
## tools/gen_attack_choreo.py folds back into the generated choreography.
##   godot --headless --path . --script res://tools/solve_swings.gd

const Enemy = preload("res://scripts/enemy.gd")
const Choreo = preload("res://scripts/enemy_attack_choreo.gd")

# Tip paths: a wind-up over the shoulder, an arc over the top, the blade in front of
# Mr. Justice's chest (he is 1.2 m tall) at impact, then a follow-through across the body.
const JOBS := [
	["cocoa_knight", "ChocolateGreatsword", "diagonal_cut", {
		"0.60": [0.9, 3.1, -0.7], "0.88": [0.95, 3.2, -0.9], "0.95": [0.75, 2.6, 1.3],
		"1.00": [0.0, 1.0, 2.0], "1.12": [-0.9, 0.35, 1.3], "1.60": [0.85, 0.6, 1.3]}],
	["cocoa_knight", "ChocolateGreatsword", "greatsword_thrust", {
		"0.60": [0.75, 1.3, 0.3], "0.88": [0.75, 1.25, 0.15], "1.00": [0.2, 1.05, 2.5],
		"1.10": [0.2, 1.05, 2.45], "1.60": [0.85, 0.6, 1.3]}],
	["mourning_knight", "Sword", "rising_slash", {
		"0.60": [0.9, 0.5, -1.0], "0.88": [1.0, 0.45, -1.1], "0.95": [0.8, 0.7, 1.3],
		"1.00": [0.1, 1.4, 1.9], "1.15": [-0.5, 3.3, 1.0], "1.60": [0.3, 3.2, 0.0]}],
	["mourning_knight", "Sword", "overhead_cut", {
		"0.60": [0.4, 3.6, -1.0], "0.88": [0.4, 3.7, -1.2], "0.95": [0.35, 3.4, 1.2],
		"1.00": [0.2, 1.2, 2.0], "1.12": [0.25, 0.3, 1.4], "1.60": [0.3, 2.8, 0.3]}],
	["blackthorn_regent", "Sword", "sword_sweep", {
		"0.60": [2.4, 1.8, -0.6], "0.88": [2.5, 1.8, -1.0], "0.95": [1.6, 1.6, 2.0],
		"1.00": [0.0, 1.3, 3.0], "1.12": [-2.0, 1.4, 1.8], "1.60": [0.3, 1.3, 2.6]}],
	["blackthorn_regent", "Sword", "royal_cleave", {
		"0.55": [0.4, 5.0, -2.5], "0.88": [0.4, 5.2, -3.0], "1.00": [0.1, 1.0, 3.2],
		"1.20": [0.1, 0.5, 3.0], "1.65": [0.2, 1.4, 2.8]}],
	["blackthorn_regent", "Sword", "thorn_sky", {
		"0.50": [0.5, 6.4, 0.3], "0.88": [0.5, 6.5, 0.2], "1.00": [0.2, 1.8, 3.3],
		"1.20": [0.2, 1.7, 3.2], "1.65": [0.2, 1.4, 2.8]}],
	["mourning_knight", "Sword", "blade_sky", {
		"0.50": [0.4, 4.6, 0.2], "0.88": [0.4, 4.7, 0.1], "1.00": [0.2, 1.6, 2.2],
		"1.20": [0.2, 1.5, 2.1], "1.65": [0.3, 3.0, 0.2]}],
	["shard_sentinel", "Maul", "maul_sweep", {
		"0.60": [1.6, 1.7, -0.8], "0.88": [1.7, 1.7, -1.0], "0.95": [1.4, 1.4, 1.4],
		"1.00": [0.0, 1.1, 2.3], "1.15": [-1.6, 1.0, 1.2], "1.65": [-0.6, 1.0, 1.3]}],
	["frost_brute", "FrozenClub", "club_smash", {
		"0.60": [0.9, 3.4, -1.0], "0.88": [0.9, 3.5, -1.2], "0.95": [0.7, 3.0, 1.2],
		"1.00": [0.4, 0.3, 2.2], "1.18": [0.5, 0.2, 2.0], "1.65": [1.1, 0.0, 1.1]}],
]

var actor
var weapon: Node3D
var tip_local := Vector3.ZERO
var arm_index := 0

func _initialize() -> void: _run()

func _pose(t: float) -> void:
	actor.windup = 0.0; actor.recovery = 0.0; actor.charge_time = 0.0
	actor.windup_total = float(actor.profile.windup)
	if t < 1.0: actor.windup = actor.windup_total * (1.0 - t)
	elif t > 1.0: actor.recovery = float(actor.profile.recovery) * (2.0 - t)
	else: actor.windup = 0.000001
	actor.clock = 1.3
	actor._animate(0.0, 0.0)

func _tip() -> Vector3:
	var world: Vector3 = weapon.global_transform * tip_local
	var local: Vector3 = actor.global_transform.affine_inverse() * world
	return Vector3(local.x, local.y, -local.z)

func _find_tip() -> void:
	# The weapon's two ends are its farthest-apart vertices; the tip is the end away from
	# the elbow (the other is the pommel or the butt of the haft).
	var points: Array[Vector3] = []
	for mi in ([weapon] + weapon.find_children("*", "MeshInstance3D", true, false)):
		if not (mi is MeshInstance3D) or mi.mesh == null: continue
		for s in mi.mesh.get_surface_count():
			for v in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]: points.append(mi.global_transform * v)
	var centre := Vector3.ZERO
	for p in points: centre += p
	centre /= maxf(1.0, points.size())
	var a := centre
	for p in points:
		if p.distance_to(centre) > a.distance_to(centre): a = p
	var b := a
	for p in points:
		if p.distance_to(a) > b.distance_to(a): b = p
	var elbow: Vector3 = actor.forearms[arm_index].global_position if arm_index < actor.forearms.size() else actor.arms[arm_index].global_position
	var tip := a if a.distance_to(elbow) > b.distance_to(elbow) else b
	tip_local = weapon.global_transform.affine_inverse() * tip

func _run() -> void:
	await process_frame
	var results := {}
	for job in JOBS:
		actor = Enemy.new(); actor.configure_species(job[0]); root.add_child(actor)
		await process_frame
		weapon = actor.find_child(job[1], true, false)
		for i in actor.arms.size():
			if actor.arms[i].is_ancestor_of(weapon): arm_index = i
		var arm_key := "a0" if arm_index % 2 == 0 else "a1"
		_pose(-1.0)
		actor.windup = 0.0
		actor._animate(0.0, 0.0)
		_find_tip()
		var style: String = job[2]
		actor.attack_style = style
		var keys: Array = Choreo.STYLES[style].duplicate(true)
		var verify := OS.get_environment("VERIFY") != ""
		if verify:
			var line := "VERIFY %s/%s" % [job[0], style]
			for key in keys:
				var label := "%.2f" % float(key[0])
				if not job[3].has(label): continue
				_pose(float(key[0]))
				var at := _tip()
				line += "  %s tip(%.2f,%.2f,%.2f) want(%s)" % [label, at.x, at.y, at.z, str(job[3][label])]
			print(line)
			actor.free()
			continue
		Choreo.overrides[style] = keys
		var solved := {}
		var report := "%s/%s" % [job[0], style]
		for key in keys:
			var label := "%.2f" % float(key[0])
			if not job[3].has(label): continue
			var target := Vector3(job[3][label][0], job[3][label][1], job[3][label][2])
			var d: Dictionary = key[2]
			var start: Vector3 = d.get(arm_key, Vector3.ZERO)
			var params := [start.x, start.y, start.z, float(d.get("fa", 0.0))]
			var initial := params.duplicate()
			var cost := func(values: Array) -> float:
				d[arm_key] = Vector3(values[0], values[1], values[2]); d["fa"] = values[3]
				Choreo._cache.clear()
				_pose(float(key[0]))
				var drift := 0.0
				for k in 4: drift += pow(float(values[k]) - float(initial[k]), 2.0)
				return _tip().distance_squared_to(target) + drift * 0.01
			var best: float = cost.call(params)
			for step in [0.5, 0.25, 0.12, 0.06, 0.03, 0.015]:
				var improved := true
				var rounds := 0
				while improved and rounds < 40:
					improved = false; rounds += 1
					for k in 4:
						for sign in [-1.0, 1.0]:
							var trial := params.duplicate()
							trial[k] = clampf(float(trial[k]) + sign * step, -3.3 if k < 3 else -2.4, 3.3 if k < 3 else 0.6)
							var c: float = cost.call(trial)
							if c < best - 0.00001: best = c; params = trial; improved = true
			cost.call(params)
			var reached := _tip()
			report += "  %s miss=%.2fm" % [label, reached.distance_to(target)]
			solved[label] = {"arm": arm_key, "v": [params[0], params[1], params[2]], "fa": params[3]}
		print(report)
		results[style] = solved
		Choreo.overrides.erase(style)
		Choreo._cache.clear()
		actor.free()
	if OS.get_environment("VERIFY") != "": quit(); return
	var file := FileAccess.open("res://tools/swing_solutions.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(results, "  "))
	file.close()
	print("WROTE swing_solutions.json")
	quit()
