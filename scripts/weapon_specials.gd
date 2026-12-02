extends Node3D
## The Special button: each top-tier sword carries one ability on its own cooldown.
##   Mythril Arc        – a crescent of blue magic sweeps out ahead as a horizontal slash.
##   Phoenix Cross      – an X of flame, then a phoenix crashes down from the sky.
##   Final Judgement    – wings and halo lift Mr. Justice into the air and a colossal
##                        Judgement Pillar falls on the enemy.
## Also handles the fire and light edges of elemental melee hits.
const Arsenal = preload("res://scripts/arsenal.gd")
const Fx = preload("res://scripts/arsenal_fx.gd")
var game
var cooldowns := {}
var _burns: Array = []
var _busy := 0.0

func setup(owner_game) -> void:
	game = owner_game
	name = "WeaponSpecials"

func current() -> Dictionary:
	if game == null or game.state == null: return {}
	var id: String = game.state.equipment
	if game.state.unlocked.get(id, false) != true: return {}
	return Arsenal.special(id)

func remaining(key: String) -> float:
	return float(cooldowns.get(key, 0.0))

func busy() -> bool:
	return _busy > 0.0

func _process(dt: float) -> void:
	_busy = maxf(0.0, _busy - dt)
	for key in cooldowns.keys():
		cooldowns[key] = maxf(0.0, float(cooldowns[key]) - dt)
	for burn in _burns.duplicate():
		var target = burn.target.get_ref()
		if not is_instance_valid(target) or target.is_queued_for_deletion():
			_burns.erase(burn); continue
		burn.clock -= dt
		if burn.clock <= 0.0:
			burn.clock = 0.55; burn.left -= 1
			if target.get("health") == null or float(target.get("health")) > 0.0:
				target.take_damage(1)
				game.burst(target.global_position + Vector3.UP * 1.0, Color("#ff8a2a"), 4)
			if burn.left <= 0: _burns.erase(burn)

## A fire weapon sets what it strikes alight for a few seconds.
func ignite(target: Node3D, ticks: int = 3) -> void:
	if not is_instance_valid(target): return
	if game.get("magic") != null and game.magic.has_method("set_status"): game.magic.set_status(target, "burning", 0.55 * ticks + 0.3)
	for burn in _burns:
		if burn.target.get_ref() == target:
			burn.left = maxi(int(burn.left), ticks); return
	if _burns.size() < 24: _burns.append({"target": weakref(target), "left": ticks, "clock": 0.55})

## Elemental edge of an ordinary melee hit.
func melee_hit(target: Node3D, facing: Vector3) -> void:
	match Arsenal.element(game.state.equipment):
		"fire":
			ignite(target)
			game.burst(target.global_position + Vector3.UP * 1.1, Color("#ff7a2a"), 7)
		"light":
			if target.has_method("receive_impulse"): target.receive_impulse(facing.normalized() * 2.4 + Vector3.UP * 1.2)
			game.burst(target.global_position + Vector3.UP * 1.1, Color("#ffe27a"), 7)

func trigger() -> bool:
	var special := current()
	var p = game.player
	if special.is_empty():
		game.toast("Mythril, ember and sunsteel swords carry a special ability.", 2.5)
		return false
	var key: String = special.id
	if remaining(key) > 0.0:
		game.toast("%s recharging · %d s" % [special.name, ceili(remaining(key))], 1.5)
		return false
	if game.mode != "play" or not p.active or p.climbing or p.swimming or p.mantle_time > 0 or busy() or is_instance_valid(p.held_body):
		return false
	cooldowns[key] = float(special.cooldown)
	match key:
		"mythril_arc": _mythril_arc()
		"ember_phoenix": _phoenix_cross()
		"sunsteel_judgement": _final_judgement()
	return true

# --- shared --------------------------------------------------------------------------

func _facing() -> Vector3:
	var f: Vector3 = -game.player.visual.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD

func _ground(at: Vector3) -> Vector3:
	var y: float = game.world.surface_height_at(at.x, at.z) if game.world.has_method("surface_height_at") else at.y
	if absf(y - at.y) > 12.0: y = at.y
	return Vector3(at.x, y, at.z)

## Where an area special lands: the locked target, else the nearest foe ahead, else ahead.
func aim_point(reach: float) -> Vector3:
	var p = game.player
	var lock = p.get("lock_target")
	if is_instance_valid(lock): return _ground(lock.global_position)
	var facing := _facing()
	var best: Node3D = null; var best_score := INF
	for enemy in p.combat_damage_targets():
		var offset: Vector3 = enemy.global_position - p.global_position
		var d := offset.length()
		if d > reach or d < 0.5: continue
		var along := offset.normalized().dot(facing)
		if along < 0.35: continue
		var score := d * (2.0 - along)
		if score < best_score: best_score = score; best = enemy
	if best != null: return _ground(best.global_position)
	return _ground(p.global_position + facing * minf(reach * 0.55, 10.0))

func _hurt_area(center: Vector3, radius: float, amount: int, burn := false, push := 0.0, height := 3.0, hit: Dictionary = {}) -> int:
	var count := 0
	for enemy in game.player.combat_damage_targets():
		var id: int = enemy.get_instance_id()
		if hit.has(id): continue
		var at: Vector3 = enemy.global_position
		var flat := Vector2(at.x - center.x, at.z - center.z).length()
		if flat > radius or absf(at.y - center.y) > height: continue
		hit[id] = true
		enemy.take_damage(amount)
		count += 1
		if burn: ignite(enemy, 4)
		if push > 0.0 and enemy.has_method("receive_impulse"):
			var away := Vector3(at.x - center.x, 0, at.z - center.z)
			enemy.receive_impulse((away.normalized() if away.length() > 0.1 else Vector3.UP) * push + Vector3.UP * push * 0.4)
	return count

func _shake(amount: float, rumble_ms: int = 120) -> void:
	var p = game.player
	p.camera_trauma = minf(1.0, p.camera_trauma + amount)
	p.feel_rumble(rumble_ms, clampf(amount, 0.2, 1.0))

func _sound(id: String, gain := -6.0, pitch := 1.0) -> void:
	if game.audio != null and game.audio.has_method("sfx"): game.audio.sfx(id, gain, pitch)

func _later(seconds: float, callback: Callable) -> void:
	get_tree().create_timer(seconds, false).timeout.connect(callback)

# --- Mythril Arc -----------------------------------------------------------------------

func _mythril_arc() -> void:
	var p = game.player
	p.attack()
	_busy = 0.35
	_sound("arc_slash", -5.0)
	_later(0.14, func() -> void:
		if not is_instance_valid(p) or not p.active: return
		var facing := _facing()
		var origin: Vector3 = p.global_position + Vector3.UP * 1.0 + facing * 0.4
		var speed := 15.0
		var life := 1.0
		var looks := [[Color("#2f8cff"), 2.6], [Color("#c8eeff"), 3.4], [Color("#4aa8ff"), 2.4]]
		var meshes := [Fx.crescent(160.0, 0.42), Fx.crescent(150.0, 0.14), Fx.arc_band(150.0, 1.7)]
		var mats := []
		for look in looks: mats.append(Fx.glow_material(look[0], look[1]))
		var hit := {}
		var spark := [0.0]
		var ghost := [0.0]
		var tilt := Basis.looking_at(facing, Vector3.UP) * Basis(Vector3.BACK, 0.18)
		var fx := Fx.spawn(self, origin, life, func(node: Node3D, age: float, dt: float) -> void:
			var t := age / life
			var radius := lerpf(1.6, 4.4, sqrt(t))
			node.global_position = origin + facing * (age * speed)
			for child in node.get_children():
				if child is MeshInstance3D: child.scale = Vector3(radius, 1.0, radius)
			var fade := 1.0 - smoothstep(0.65, 1.0, t)
			for m in mats: Fx.fade(m, fade)
			# Afterimages: fading copies left behind as the arc flies.
			ghost[0] -= dt
			if ghost[0] <= 0.0 and fade > 0.2:
				ghost[0] = 0.045
				var echo_mats := []
				for look in looks: echo_mats.append(Fx.glow_material(look[0], look[1] * 0.5))
				var echo := Fx.spawn(self, node.global_position, 0.22, func(e: Node3D, a: float, _d: float) -> void:
					for m in echo_mats: Fx.fade(m, (1.0 - a / 0.22) * fade)
				)
				echo.global_basis = tilt
				for k in meshes.size():
					var piece := Fx.mesh_node(echo, meshes[k], echo_mats[k])
					piece.scale = Vector3(radius, 1.0, radius)
			var centre: Vector3 = node.global_position
			for enemy in p.combat_damage_targets():
				var id: int = enemy.get_instance_id()
				if hit.has(id): continue
				var offset: Vector3 = enemy.global_position + Vector3.UP * 0.8 - centre
				var flat := Vector3(offset.x, 0, offset.z)
				var d := flat.length()
				var behind_front := flat.dot(facing)
				if absf(offset.y) < 2.4 and d < radius * 1.25 and behind_front > -radius * 0.4:
					hit[id] = true
					enemy.take_damage(9)
					if enemy.has_method("receive_impulse"): enemy.receive_impulse(facing * 4.0 + Vector3.UP)
					game.burst(enemy.global_position + Vector3.UP, Color("#9adfff"), 10)
					game.comic_impact("SLASH!", enemy.global_position + Vector3.UP * 1.9, Color("#9adfff"))
			spark[0] -= dt
			if spark[0] <= 0.0 and fade > 0.3:
				spark[0] = 0.05
				var right := facing.cross(Vector3.UP)
				for side in [-1.0, 1.0]:
					game.burst(node.global_position + facing * radius * 0.3 + right * side * radius * 0.85, Color("#7fd2ff"), 2)
		)
		fx.global_basis = tilt
		for k in meshes.size(): Fx.mesh_node(fx, meshes[k], mats[k])
		var glow := Fx.light(fx, Color("#7fd2ff"), 3.5, 8.0)
		glow.position = Vector3(0, 0.2, -1.5)
		_shake(0.18, 60)
	)

# --- Phoenix Cross ---------------------------------------------------------------------

func _phoenix_cross() -> void:
	var p = game.player
	p.attack()
	_busy = 0.6
	_sound("flame_x", -5.0)
	var target := aim_point(20.0)
	_later(0.12, func() -> void:
		if not is_instance_valid(p) or not p.active: return
		var facing := _facing()
		var centre: Vector3 = p.global_position + Vector3.UP * 1.5 + facing * 2.8
		var mats := [Fx.glow_material(Color("#ff6a1a"), 1.8), Fx.glow_material(Color("#ffd27a"), 2.2)]
		var mesh := Fx.crescent(140.0, 0.3)
		var fire := Fx.flame_material(Color("#ffc060"), Color("#ff3a08"), 1.4, 3.0)
		var hit := {}
		var fx := Fx.spawn(self, centre, 0.7, func(node: Node3D, age: float, _dt: float) -> void:
			var grow := smoothstep(0.0, 0.12, age)
			node.global_position = centre + facing * age * 4.0
			node.scale = Vector3.ONE * lerpf(0.4, 1.0, grow)
			var fade := 1.0 - smoothstep(0.35, 0.7, age)
			for m in mats: Fx.fade(m, fade)
			Fx.fade(fire, 1.4 * fade)
			if age > 0.06 and hit.is_empty():
				hit[-1] = true
				for enemy in p.combat_damage_targets():
					var offset: Vector3 = enemy.global_position - p.global_position
					if offset.length() < 4.2 and Vector3(offset.x, 0, offset.z).normalized().dot(facing) > 0.25 and absf(offset.y) < 2.2:
						enemy.take_damage(7); ignite(enemy, 4)
						if enemy.has_method("receive_impulse"): enemy.receive_impulse(facing * 3.0)
						game.burst(enemy.global_position + Vector3.UP, Color("#ff7a2a"), 10)
		)
		fx.global_basis = Basis.looking_at(facing, Vector3.UP)
		for angle in [PI * 0.25, -PI * 0.25]:
			var stroke := Node3D.new(); fx.add_child(stroke)
			stroke.rotation = Vector3(0, 0, angle)
			for k in 2:
				var slash := Fx.mesh_node(stroke, mesh, mats[k])
				slash.rotation.x = PI * 0.5
				slash.scale = Vector3(2.8, 1, 2.8) * (1.0 if k == 0 else 0.92)
				slash.position = Vector3(0, -1.6, 0)
			var sheet := Fx.flame_sheet(stroke, 0.9, 4.6, fire)
			sheet.position = Vector3(0, -2.3, 0)
		Fx.light(fx, Color("#ff7a2a"), 4.0, 8.0)
		game.comic_impact("BLAZE!", centre + Vector3.UP * 1.2, Color("#ffb060"))
		_shake(0.25, 90)
	)
	_later(0.4, func() -> void: _phoenix_dive(target))

func _phoenix_dive(target: Vector3) -> void:
	var facing := _facing()
	var right := facing.cross(Vector3.UP)
	var start: Vector3 = target + facing * 24.0 + right * 20.0 + Vector3.UP * 17.0
	var bend: Vector3 = target + facing * 4.0 + right * 3.0 + Vector3.UP * 13.0
	var end: Vector3 = target + Vector3.UP * 0.6
	_sound("phoenix_cry", -3.0)
	var bird := _phoenix_model()
	add_child(bird)
	bird.global_position = start
	var trail := [0.0]
	var landed := [false]
	var duration := 0.9
	Fx.spawn(self, start, duration, func(_node: Node3D, age: float, dt: float) -> void:
		if not is_instance_valid(bird): return
		if age >= duration:
			if not landed[0]:
				landed[0] = true
				bird.queue_free()
				_phoenix_impact(target)
			return
		# A fast stoop: it comes in quick and keeps accelerating into the strike.
		var u := age / duration
		var t := minf(1.0, u * 0.55 + u * u * 0.45)
		var a := start.lerp(bend, t); var b := bend.lerp(end, t)
		var at := a.lerp(b, t)
		var ahead := (b - a).normalized()
		bird.global_position = at
		if ahead.length() > 0.1: bird.global_basis = Basis.looking_at(ahead, Vector3.UP if absf(ahead.y) < 0.98 else facing)
		var flap := sin(age * 15.0) * lerpf(0.55, 0.15, age / duration)
		for side in [0, 1]:
			var wing: Node3D = bird.get_child(side)
			wing.rotation.z = (flap + 0.12) * (1.0 if side == 0 else -1.0)
		trail[0] -= dt
		if trail[0] <= 0.0:
			trail[0] = 0.04
			game.burst(at - ahead * 2.0, Color("#ff9a3a"), 3)
	)

func _phoenix_model() -> Node3D:
	var root := Node3D.new(); root.name = "Phoenix"; root.scale = Vector3.ONE * 3.0
	var Seraph = load("res://scripts/seraph_angel.gd")
	var ember := Fx.glow_material(Color("#ff5a14"), 1.5)
	var gold := Fx.glow_material(Color("#ffc65a"), 1.3)
	var body_mat := Fx.solid_glow(Color("#ffb347"), 1.3)
	var flame := Fx.flame_material(Color("#ffd080"), Color("#ff4010"), 1.6, 3.2)
	# Wings first (children 0 and 1 are flapped): broad feathered wings swept back, red-orange
	# at the tips and gold toward the body.
	for side in [-1.0, 1.0]:
		var wing := Node3D.new(); root.add_child(wing)
		wing.position = Vector3(0.25 * side, 0.12, -0.25)
		var outer := Fx.mesh_node(wing, Seraph._wing_mesh(side, 3.6), ember)
		outer.rotation.x = -PI * 0.5
		var inner := Fx.mesh_node(wing, Seraph._wing_mesh(side, 2.4), gold)
		inner.rotation.x = -PI * 0.5; inner.position.y = 0.02
	var body := Fx.sphere(root, 0.36, body_mat, 14); body.scale = Vector3(0.9, 0.8, 2.1)
	var breast := Fx.sphere(root, 0.3, gold, 12); breast.scale = Vector3(1.1, 1.0, 1.6); breast.position = Vector3(0, -0.05, -0.35)
	var head := Fx.sphere(root, 0.24, body_mat, 12); head.position = Vector3(0, 0.22, -0.95)
	var beak := MeshInstance3D.new(); var cone := CylinderMesh.new(); cone.top_radius = 0.0; cone.bottom_radius = 0.08; cone.height = 0.36; cone.radial_segments = 6
	beak.mesh = cone; beak.material_override = Fx.solid_glow(Color("#fff0b0"), 1.3); beak.rotation.x = -PI * 0.5; beak.position = Vector3(0, 0.2, -1.28); root.add_child(beak)
	var crest := Fx.flame_sheet(root, 0.35, 0.9, flame); crest.position = Vector3(0, 0.32, -0.9); crest.rotation.x = 0.9
	# Tail: three long streaming plumes.
	for i in 3:
		var plume := Fx.flame_sheet(root, 0.5, 3.2, flame)
		plume.rotation = Vector3(PI * 0.5 + 0.08, 0, (float(i) - 1.0) * 0.3)
		plume.position = Vector3(0, 0, 0.6)
	var light := Fx.light(root, Color("#ff8a3a"), 5.0, 16.0)
	light.position.y = 0.5
	return root

func _phoenix_impact(target: Vector3) -> void:
	if game == null: return
	_sound("phoenix_impact", -2.0)
	_shake(0.75, 300)
	game.player.feel_hit_stop(0.08)
	_hurt_area(target, 6.5, 16, true, 5.0)
	game.comic_impact("PHOENIX!", target + Vector3.UP * 3.0, Color("#ffb060"))
	for i in 14:
		var a := TAU * float(i) / 14.0
		game.burst(target + Vector3(cos(a) * 2.5, 0.6, sin(a) * 2.5), Color("#ff7a2a") if i % 2 else Color("#ffd27a"), 4)
	var ring_mat := Fx.glow_material(Color("#ff7a2a"), 2.2)
	var ball_mat := Fx.glow_material(Color("#ff9a3a"), 0.9)
	var fire := Fx.flame_material(Color("#ffd080"), Color("#ff3a08"), 1.8, 3.4)
	var fx := Fx.spawn(self, target + Vector3.UP * 0.08, 1.6, func(node: Node3D, age: float, _dt: float) -> void:
		var t := age / 1.6
		var ring: Node3D = node.get_child(0); ring.scale = Vector3.ONE * lerpf(1.0, 9.0, sqrt(minf(1.0, age / 0.7)))
		Fx.fade(ring_mat, 1.0 - smoothstep(0.25, 0.75, t))
		var ball: Node3D = node.get_child(1); ball.scale = Vector3.ONE * lerpf(0.5, 2.8, sqrt(minf(1.0, age / 0.35)))
		Fx.fade(ball_mat, 1.0 - smoothstep(0.03, 0.3, t))
		var flames: Node3D = node.get_child(2); flames.scale = Vector3(1, lerpf(1.6, 0.0, smoothstep(0.2, 1.0, t)), 1)
		Fx.fade(fire, 1.8 * (1.0 - smoothstep(0.5, 1.0, t)))
		var lamp: OmniLight3D = node.get_child(3); lamp.light_energy = lerpf(9.0, 0.0, t)
	)
	Fx.mesh_node(fx, Fx.ring(0.7, 1.0), ring_mat)
	Fx.sphere(fx, 1.0, ball_mat, 20)
	var flames := Node3D.new(); fx.add_child(flames)
	for i in 10:
		var a := TAU * float(i) / 10.0
		var sheet := Fx.flame_sheet(flames, 1.4, 4.0 + float(i % 3), fire)
		sheet.position = Vector3(cos(a) * 3.0, 0, sin(a) * 3.0)
	var core := Fx.flame_sheet(flames, 2.6, 7.5, fire)
	core.position = Vector3.ZERO
	Fx.light(fx, Color("#ff8a3a"), 9.0, 18.0)

# --- Final Judgement ------------------------------------------------------------------

## A golden crescent of light cut from the sword, flying from `from` down onto `to`.
func _light_slash(from: Vector3, to: Vector3, travel: float) -> void:
	var dir := (to - from).normalized()
	var looks := [[Color("#ffb830"), 2.4], [Color("#fff6d0"), 3.0], [Color("#ffd75a"), 2.2]]
	var meshes := [Fx.crescent(150.0, 0.4), Fx.crescent(140.0, 0.14), Fx.arc_band(140.0, 1.4)]
	var mats := []
	for look in looks: mats.append(Fx.glow_material(look[0], look[1]))
	# The crescent stands across its line of flight, bowed upward and tilted like the cut
	# that made it, so from behind the hero it reads as a sweeping arc of light.
	var side := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.97 else _facing().cross(Vector3.UP).normalized()
	var upish := side.cross(dir).normalized()
	var basis := Basis(dir, 0.6) * Basis(side, dir, -upish)
	var trail := [0.0]
	var fx := Fx.spawn(self, from, travel + 0.12, func(node: Node3D, age: float, dt: float) -> void:
		var t := minf(1.0, age / travel)
		node.global_position = from.lerp(to, t * t * 0.3 + t * 0.7)
		var radius := lerpf(2.2, 4.2, t)
		for child in node.get_children():
			if child is MeshInstance3D: child.scale = Vector3(radius, 1.0, radius)
		var fade := 1.0 - smoothstep(0.85, 1.0, age / (travel + 0.12))
		for m in mats: Fx.fade(m, fade)
		trail[0] -= dt
		if trail[0] <= 0.0:
			trail[0] = 0.03
			game.burst(node.global_position, Color("#ffe27a"), 3)
	)
	fx.global_basis = basis
	for k in meshes.size(): Fx.mesh_node(fx, meshes[k], mats[k])
	Fx.light(fx, Color("#ffd75a"), 4.0, 9.0)

func _final_judgement() -> void:
	var p = game.player
	var target := aim_point(26.0)
	# Keep the pillar well out in front so it reads as one colossal column, not a wall
	# around the hero; its blast still reaches anything close.
	var out: Vector3 = target - p.global_position; out.y = 0.0
	if out.length() < 12.0:
		target = _ground(p.global_position + (out.normalized() if out.length() > 0.5 else _facing()) * 12.0)
	_busy = 4.2
	p.cancel_melee(); p.cancel_beam(); p.end_ability_aim(false)
	p.flight_effects()
	p.special_hover = 4.2
	p._flight_safe_fall = true
	_sound("judgement_choir", -4.0)
	game.comic_impact("JUDGEMENT", p.global_position + Vector3.UP * 3.2, Color("#ffe27a"))
	var struck := [false]
	var pulses := [0]
	var hit_clock := [0.0]
	var slashed := [false]
	var sigil_mat := Fx.glow_material(Color("#ffd75a"), 1.8)
	var warn_mat := Fx.glow_material(Color("#fff2b0"), 1.6)
	var shell_mat := Fx.glow_material(Color("#ffb830"), 1.0)
	var core_mat := Fx.glow_material(Color("#fff6d0"), 1.6)
	var white_mat := Fx.solid_glow(Color("#fffbea"), 1.6)
	var ring_mat := Fx.glow_material(Color("#ffe27a"), 2.0)
	var orbit_mat := Fx.glow_material(Color("#ffc84a"), 1.3)
	var fx := Fx.spawn(self, target, 5.0, func(node: Node3D, age: float, dt: float) -> void:
		if is_instance_valid(p):
			# Rise, hold in the air, then settle back down.
			var rise := 5.6 * (1.0 - smoothstep(0.0, 1.1, age)) if age < 1.1 else (sin(age * 3.0) * 0.25 if age < 3.6 else -2.6)
			p.special_velocity = Vector3(0, rise, 0)
			var look: Vector3 = target - p.global_position; look.y = 0
			if look.length() > 0.3: p.visual.rotation.y = lerp_angle(p.visual.rotation.y, atan2(-look.x, -look.z), minf(1.0, dt * 6.0))
		# High in the air he cuts down at the foe; the wave of light from the blade flies
		# out and calls the pillar down where it lands.
		if age >= 1.2 and not slashed[0] and is_instance_valid(p):
			slashed[0] = true
			p.visual_action("attack", 1.0, 2)
			_sound("arc_slash", -4.0, 0.8)
			_later(0.14, func() -> void:
				if is_instance_valid(p): _light_slash(p.global_position + Vector3.UP * 1.2 + _facing() * 0.6, target + Vector3.UP * 0.6, 0.55)
			)
		var sigil: Node3D = node.get_child(0)
		sigil.rotation.y += dt * 0.6
		sigil.scale = Vector3.ONE * lerpf(0.2, 9.5, smoothstep(0.9, 1.7, age))
		Fx.fade(sigil_mat, smoothstep(0.9, 1.3, age) * (1.0 - smoothstep(3.9, 4.8, age)))
		var warn: Node3D = node.get_child(1)
		warn.scale = Vector3(lerpf(0.05, 1.0, smoothstep(1.1, 1.85, age)), 1, lerpf(0.05, 1.0, smoothstep(1.1, 1.85, age)))
		Fx.fade(warn_mat, smoothstep(1.0, 1.4, age) * (1.0 - smoothstep(1.85, 2.0, age)))
		var pillar: Node3D = node.get_child(2)
		var drop := smoothstep(1.85, 2.0, age)
		pillar.visible = age >= 1.85
		for part in pillar.get_children():
			if part is MeshInstance3D:
				part.position.y = 120.0 - 60.0 * drop
				part.scale.y = maxf(0.001, drop)
		var widen := 1.0 + 0.12 * sin(age * 18.0) * (1.0 - smoothstep(2.0, 3.0, age))
		pillar.scale = Vector3(widen, 1, widen) * (1.0 - smoothstep(3.6, 4.6, age) * 0.9)
		var light_fade := 1.0 - smoothstep(3.5, 4.6, age)
		Fx.fade(shell_mat, light_fade * 0.16); Fx.fade(core_mat, light_fade * 0.5)
		var orbit: Node3D = node.get_child(3)
		orbit.visible = age >= 1.95
		orbit.rotation.y += dt * 2.2
		orbit.scale = Vector3.ONE * lerpf(0.6, 1.0, smoothstep(1.95, 2.4, age))
		Fx.fade(orbit_mat, light_fade * 0.6)
		var rings: Node3D = node.get_child(4)
		for i in rings.get_child_count():
			var wave := clampf((age - 1.95 - float(i) * 0.25) / 1.0, 0.0, 1.0)
			var r: Node3D = rings.get_child(i)
			r.visible = wave > 0.0 and wave < 1.0
			r.scale = Vector3.ONE * lerpf(2.0, 22.0, sqrt(wave))
		Fx.fade(ring_mat, 1.0 - smoothstep(3.0, 3.8, age))
		var climb: Node3D = node.get_child(6)
		climb.visible = age >= 1.95
		for i in climb.get_child_count():
			var band: Node3D = climb.get_child(i)
			band.position.y = fposmod(age * 9.0 + float(i) * 6.0, 36.0)
			band.rotation.y += dt * (1.5 if i % 2 == 0 else -1.5)
		var lamp: OmniLight3D = node.get_child(5)
		lamp.light_energy = (6.0 if age >= 1.95 else 2.0 * smoothstep(1.0, 1.9, age)) * light_fade
		if age >= 1.95 and not struck[0]:
			struck[0] = true
			_sound("judgement_strike", -1.0)
			_shake(1.0, 420)
			if is_instance_valid(p): p.feel_hit_stop(0.14)
			game.comic_impact("FINAL JUDGEMENT!", target + Vector3.UP * 5.0, Color("#fff2b0"))
			for i in 18:
				var a := TAU * float(i) / 18.0
				game.burst(target + Vector3(cos(a) * 5.0, 0.5, sin(a) * 5.0), Color("#ffe27a"), 4)
		if struck[0] and pulses[0] < 6:
			hit_clock[0] -= dt
			if hit_clock[0] <= 0.0:
				hit_clock[0] = 0.3; pulses[0] += 1
				_hurt_area(target, 13.5, 12, false, 3.0 if pulses[0] == 1 else 0.0, 6.0, {})
				game.burst(target + Vector3.UP * randf_range(0.5, 6.0), Color("#fff2b0"), 8)
	)
	# 0: ground sigil
	var sigil := Fx.mesh_node(fx, Fx.sigil(12), sigil_mat); sigil.position.y = 0.12
	# 1: thin warning beam from the sky
	var warn := Node3D.new(); fx.add_child(warn)
	var w := Fx.column(warn, 1.0, 120.0, warn_mat, 12); w.position.y = 60.0
	# 2: the pillar itself: soft outer shell, bright core, white heart
	var pillar := Node3D.new(); fx.add_child(pillar)
	Fx.column(pillar, 6.0, 120.0, shell_mat, 28)
	Fx.column(pillar, 3.2, 120.0, core_mat, 24)
	Fx.column(pillar, 1.4, 120.0, white_mat, 16)
	# 3: six beams of light wheeling round the pillar
	var orbit := Node3D.new(); fx.add_child(orbit)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var beam := Fx.column(orbit, 0.18, 60.0, orbit_mat, 8)
		beam.position = Vector3(cos(a) * 9.0, 30.0, sin(a) * 9.0)
	# 4: shock rings rolling out over the ground
	var rings := Node3D.new(); fx.add_child(rings)
	for i in 3:
		var r := Fx.mesh_node(rings, Fx.ring(0.82, 1.0, 64), ring_mat); r.position.y = 0.2 + float(i) * 0.05; r.visible = false
	# 5: light
	var lamp := Fx.light(fx, Color("#ffe27a"), 0.0, 34.0); lamp.position.y = 4.0
	# 6: sigil rings climbing the pillar
	var climb := Node3D.new(); fx.add_child(climb)
	for i in 6:
		var band := Fx.mesh_node(climb, Fx.sigil(8), orbit_mat); band.scale = Vector3.ONE * lerpf(7.0, 5.0, float(i) / 5.0)
	_later(4.2, func() -> void:
		if is_instance_valid(p):
			p.special_hover = 0.0
			p.special_velocity = Vector3.ZERO
			p._flight_safe_fall = true
	)
