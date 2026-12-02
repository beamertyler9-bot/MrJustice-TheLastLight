extends Node3D
## Spells carried by weapons. Holding the fire staff or the sunsteel orb replaces the
## grimoire's four slots with the weapon's own four:
##   Fire staff:   Fireball · Flamethrower · Plasma Beam · Meteor Shower
##   Sunsteel orb: Black Hole · Erase · Sun Bomb · Seraph Rift
## Recipes are ordinary spells (built from catalogue spells and run through the spellbook's
## validation); the ones with a `custom` id are delivered here instead of by the weave.
const Fx = preload("res://scripts/arsenal_fx.gd")

## custom id -> [mana cost, cooldown seconds]
const COSTS := {"flamethrower": [18.0, 2.5], "plasma_beam": [30.0, 5.0], "meteor_shower": [55.0, 12.0],
	"black_hole": [45.0, 9.0], "shadow_erase": [40.0, 10.0], "sun_bomb": [60.0, 14.0], "seraph_rift": [90.0, 60.0]}

const RECIPES := {
	"staff_fireball": ["fireball", {"name": "Fireball", "power": 4, "size": 0.36, "speed": 24.0, "charge": 0.0}],
	"staff_flamethrower": ["inferno_wave", {"name": "Flamethrower", "custom": "flamethrower", "range": 8.0}],
	"staff_plasma_beam": ["null_lance", {"name": "Plasma Beam", "custom": "plasma_beam", "element": "flame", "color": "#7fe0ff", "accent": "#ffffff", "core_color": "#ffffff", "rim_color": "#b070ff", "trail_color": "#7fe0ff", "charge": 1.4, "range": 40.0}],
	"staff_meteor_shower": ["meteor_fall", {"name": "Meteor Shower", "custom": "meteor_shower", "range": 40.0, "charge": 0.8}],
	"orb_black_hole": ["black_hole", {"name": "Black Hole", "custom": "black_hole", "range": 30.0}],
	"orb_shadow_erase": ["eclipse", {"name": "Erase", "custom": "shadow_erase", "range": 30.0}],
	"orb_spirit_bomb": ["sunburst", {"name": "Sun Bomb", "custom": "sun_bomb", "charge": 2.0, "range": 40.0, "color": "#ffd24a", "accent": "#fffbe0"}],
	"orb_seraph_rift": ["sunburst", {"name": "Seraph Rift", "custom": "seraph_rift", "charge": 1.0, "range": 60.0, "color": "#fff2b0", "accent": "#ffffff"}],
}
static var _cache := {}

static func recipe(id: String) -> Dictionary:
	if not RECIPES.has(id): return {}
	if not _cache.has(id):
		var base: Dictionary = load("res://scripts/spell_collection.gd").spell_by_id(RECIPES[id][0])
		if base.is_empty(): base = load("res://scripts/spellbook.gd").defaults(id)
		base = base.duplicate(true)
		base.erase("stages")
		for key in RECIPES[id][1]: base[key] = RECIPES[id][1][key]
		base["id"] = id
		base["stages"] = []
		_cache[id] = load("res://scripts/spellbook.gd").sanitize(base)
	return _cache[id].duplicate(true)

var game
var rift: Node3D

func setup(owner_game) -> void:
	game = owner_game
	name = "WeaponSpells"

func busy() -> bool:
	return is_instance_valid(rift)

func deliver(spell: Dictionary, origin: Vector3, target: Vector3) -> void:
	match str(spell.get("custom", "")):
		"flamethrower": _flamethrower(origin)
		"plasma_beam": _plasma_beam(origin, target)
		"meteor_shower": _meteor_shower(target)
		"black_hole": _black_hole(target)
		"shadow_erase": _shadow_erase(target)
		"sun_bomb": _sun_bomb(target)
		"seraph_rift": _seraph_rift()

# --- helpers ---------------------------------------------------------------------------

## Where the hero is aiming: the camera's line, kept close to level so breath and beams
## don't plough into the ground right in front of him.
func _aim() -> Vector3:
	var p = game.player
	var d: Vector3 = -p.camera.global_basis.z if is_instance_valid(p.camera) else -p.visual.global_basis.z
	d = d.normalized()
	d.y = clampf(d.y + 0.12, -0.2, 0.5)
	return d.normalized()

func _hand() -> Vector3:
	return game.magic._origin() if game.get("magic") != null else game.player.global_position + Vector3.UP

static func _basis_along(dir: Vector3) -> Basis:
	var up := dir.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	return Basis(side, up, side.cross(up))

func _hold_cast(direction: Vector3, seconds: float) -> void:
	var runtime = game.get("magic")
	if runtime == null: return
	runtime.beam_firing = maxf(float(runtime.beam_firing), seconds)
	runtime.beam_direction = direction
	runtime.beam_hold = maxf(float(runtime.beam_hold), seconds)
	runtime.beam_hold_point = _hand() + direction * 6.0

func _sound(id: String, gain := -6.0, pitch := 1.0) -> void:
	if game.audio != null and game.audio.has_method("sfx"): game.audio.sfx(id, gain, pitch)

func _shake(amount: float, ms := 120) -> void:
	game.player.camera_trauma = minf(1.0, game.player.camera_trauma + amount)
	game.player.feel_rumble(ms, clampf(amount, 0.2, 1.0))

func _ground(at: Vector3) -> Vector3:
	var y: float = game.world.surface_height_at(at.x, at.z) if game.world.has_method("surface_height_at") else at.y
	if absf(y - at.y) > 14.0: y = at.y
	return Vector3(at.x, y, at.z)

func _targets() -> Array:
	return game.player.combat_damage_targets()

static func is_boss(target: Node) -> bool:
	return target.get_meta("is_boss", false) or target.is_in_group("deep_boss") or target.is_in_group("boss")

static func max_hp(target: Node) -> int:
	if target.get("max_health") != null: return int(target.get("max_health"))
	var profile = target.get("profile")
	if profile is Dictionary and profile.has("hp"): return int(profile.hp)
	return int(target.get("health")) if target.get("health") != null else 10

func _area(center: Vector3, radius: float, amount: int, burn := false, push := 0.0) -> int:
	if game.get("specials") != null: return game.specials._hurt_area(center, radius, amount, burn, push, 4.0, {})
	return 0

func _storm_spell() -> Dictionary:
	var s: Dictionary = load("res://scripts/spellbook.gd").defaults("seraph_lightning")
	s.element = "storm"; s.color = "#bfe4ff"; s.accent = "#ffffff"; s.core_color = "#ffffff"
	return s

func _light_spell() -> Dictionary:
	var s: Dictionary = load("res://scripts/spellbook.gd").defaults("seraph_light")
	s.element = "light"; s.color = "#ffe9a0"; s.accent = "#ffffff"; s.core_color = "#ffffff"
	return s

# --- Fire staff ------------------------------------------------------------------------

func _flamethrower(_origin: Vector3) -> void:
	var duration := 3.1
	_sound("flamethrower", -5.0)
	_hold_cast(_aim(), duration)
	var fire := Fx.flame_material(Color("#ffd080"), Color("#ff3a08"), 1.5, 4.0)
	var inner := Fx.flame_material(Color("#fff0c0"), Color("#ff8a20"), 1.3, 5.0)
	var tick := [0.0]; var spark := [0.0]
	var fx := Fx.spawn(self, _hand(), duration, func(node: Node3D, age: float, dt: float) -> void:
		if not is_instance_valid(game.player) or not game.player.active: node.queue_free(); return
		var dir := _aim()
		_hold_cast(dir, 0.2)
		node.global_position = _hand() + dir * 0.25
		node.global_basis = _basis_along(dir)
		var swell := smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(duration - 0.35, duration, age))
		var jet: CPUParticles3D = node.get_node_or_null("Stream")
		if jet: jet.emitting = age < duration - 0.45
		node.scale = Vector3(1.0, maxf(0.05, swell), 1.0)
		node.rotation_degrees.y += 0.0
		Fx.fade(fire, 1.5 * swell); Fx.fade(inner, 1.3 * swell)
		spark[0] -= dt
		if spark[0] <= 0.0:
			spark[0] = 0.05
			game.burst(node.global_position + dir * randf_range(2.0, 7.0) + Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.6), randf_range(-0.6, 0.6)), Color("#ff8a2a") if randf() < 0.6 else Color("#ffd27a"), 2)
		tick[0] -= dt
		if tick[0] <= 0.0:
			tick[0] = 0.22
			var start: Vector3 = node.global_position
			for enemy in _targets():
				var offset: Vector3 = enemy.global_position + Vector3.UP * 0.8 - start
				var along := offset.dot(dir)
				if along < 0.0 or along > 8.5: continue
				if (offset - dir * along).length() < 0.6 + along * 0.32:
					enemy.take_damage(2)
					if game.get("specials") != null: game.specials.ignite(enemy, 3)
	)
	var stream := Fx.fire_stream(fx, 14.0, 10.0, 170, 0.6)
	stream.name = "Stream"
	for spec in [[0.7, 8.0, fire], [1.7, 6.6, fire], [0.5, 5.5, inner]]:
		var sheet := Fx.flame_sheet(fx, spec[0], spec[1], spec[2])
		sheet.rotation.y = randf() * TAU
	var glow := Fx.light(fx, Color("#ff8a3a"), 3.5, 9.0); glow.position.y = 3.0

func _plasma_beam(_origin: Vector3, target: Vector3) -> void:
	var hand := _hand()
	var dir := _aim()
	if target.is_finite() and target.distance_to(hand) > 1.5: dir = (target + Vector3.UP * 0.6 - hand).normalized()
	var start := hand + dir * 0.3
	var hit: Dictionary = game.player.ray(start, start + dir * 42.0, 1 | 8)
	var end: Vector3 = hit.position if not hit.is_empty() else start + dir * 42.0
	_hold_cast(dir, 1.1)
	_sound("plasma_beam", -4.0)
	_shake(0.35, 160)
	var spell := recipe("staff_plasma_beam")
	if game.get("magic") != null and game.magic.presentation != null:
		game.magic.presentation.beam(start, end, spell, 1.0, 0.12)
	var length := start.distance_to(end)
	var core_mat := Fx.solid_glow(Color("#ffffff"), 3.0)
	var glow_mat := Fx.glow_material(Color("#7fe0ff"), 2.0)
	var halo_mat := Fx.glow_material(Color("#b070ff"), 1.2)
	var ring_mat := Fx.glow_material(Color("#d8f8ff"), 2.0)
	var fx := Fx.spawn(self, start, 1.1, func(node: Node3D, age: float, _dt: float) -> void:
		var flicker := 0.85 + 0.15 * sin(age * 90.0)
		var fade := 1.0 - smoothstep(0.75, 1.1, age)
		var beam: Node3D = node.get_child(0)
		beam.scale = Vector3(flicker * fade + 0.02, 1, flicker * fade + 0.02)
		Fx.fade(glow_mat, fade); Fx.fade(halo_mat, fade * 0.6); Fx.fade(ring_mat, fade)
		var rings: Node3D = node.get_child(1)
		for i in rings.get_child_count():
			var r: Node3D = rings.get_child(i)
			r.position.y = fposmod(age * 34.0 + float(i) * length / 6.0, length)
			r.scale = Vector3.ONE * (0.35 + 0.15 * sin(age * 30.0 + float(i)))
		var flare: Node3D = node.get_child(2)
		flare.scale = Vector3.ONE * (1.2 + 0.4 * sin(age * 50.0)) * fade
	)
	fx.global_basis = _basis_along(dir)
	var beam := Node3D.new(); fx.add_child(beam)
	Fx.column(beam, 0.05, length, core_mat, 8).position.y = length * 0.5
	Fx.column(beam, 0.16, length, glow_mat, 10).position.y = length * 0.5
	Fx.column(beam, 0.42, length, halo_mat, 12).position.y = length * 0.5
	var rings := Node3D.new(); fx.add_child(rings)
	for i in 6: Fx.mesh_node(rings, Fx.ring(0.6, 1.0, 24), ring_mat)
	var flare := Fx.sphere(fx, 0.6, glow_mat, 12); flare.position.y = length
	Fx.light(fx, Color("#9fe8ff"), 4.0, 10.0).position.y = length
	for enemy in _targets():
		var c: Vector3 = enemy.global_position + Vector3.UP * 0.8
		var near := Geometry3D.get_closest_point_to_segment(c, start, end)
		if near.distance_to(c) < 1.1:
			enemy.take_damage(16)
			if game.get("specials") != null: game.specials.ignite(enemy, 3)
			game.burst(c, Color("#bff0ff"), 10)
	game.burst(end, Color("#ffffff"), 14)

func _meteor_shower(target: Vector3) -> void:
	var centre := _ground(target)
	_sound("meteor_call", -4.0)
	var sky_dir := Vector3(randf_range(-0.4, 0.4), 1.0, randf_range(-0.4, 0.4)).normalized()
	for i in 16:
		var delay := 0.15 + float(i) * 0.2 + randf_range(0.0, 0.12)
		var spot := centre + Vector3(randf_range(-7.0, 7.0), 0, randf_range(-7.0, 7.0))
		get_tree().create_timer(delay, false).timeout.connect(_meteor.bind(_ground(spot), sky_dir, 1.2 + randf() * 0.8))

func _meteor(land: Vector3, sky_dir: Vector3, size: float) -> void:
	var start := land + sky_dir * 34.0
	var fall := 0.62
	var core := Fx.solid_glow(Color("#ffb050"), 2.2)
	var glow := Fx.glow_material(Color("#ff5a1a"), 1.6)
	var fire := Fx.flame_material(Color("#ffd080"), Color("#ff3a08"), 1.8, 5.0)
	var landed := [false]
	var fx := Fx.spawn(self, start, fall, func(node: Node3D, age: float, _dt: float) -> void:
		node.global_position = start.lerp(land, minf(1.0, age / fall))
		if age >= fall and not landed[0]:
			landed[0] = true
			_meteor_impact(land, size)
	)
	fx.global_basis = _basis_along(sky_dir)
	fx.scale = Vector3.ONE * size
	Fx.sphere(fx, 0.55, core, 10)
	Fx.sphere(fx, 1.0, glow, 12)
	Fx.flame_sheet(fx, 1.4, 6.5, fire)
	Fx.light(fx, Color("#ff7a2a"), 3.0, 10.0)

func _meteor_impact(land: Vector3, size: float) -> void:
	_sound("meteor_impact", -6.0, randf_range(0.85, 1.15))
	_shake(0.2 * size, 80)
	_area(land, 3.0 * size, 7, true, 3.0)
	game.burst(land + Vector3.UP * 0.4, Color("#ff7a2a"), 10)
	var ring_mat := Fx.glow_material(Color("#ff8a2a"), 2.0)
	var ball_mat := Fx.glow_material(Color("#ff8a2a"), 1.2)
	Fx.spawn(self, land + Vector3.UP * 0.1, 0.7, func(node: Node3D, age: float, _dt: float) -> void:
		var t := age / 0.7
		node.get_child(0).scale = Vector3.ONE * lerpf(0.6, 4.0 * size, sqrt(t))
		node.get_child(1).scale = Vector3.ONE * lerpf(0.4, 2.2 * size, sqrt(minf(1.0, t * 2.0)))
		Fx.fade(ring_mat, 1.0 - t); Fx.fade(ball_mat, 1.0 - smoothstep(0.0, 0.6, t))
		(node.get_child(2) as OmniLight3D).light_energy = 6.0 * (1.0 - t)
	)
	var last := get_child(get_child_count() - 1)
	Fx.mesh_node(last, Fx.ring(0.6, 1.0), ring_mat)
	Fx.sphere(last, 1.0, ball_mat, 14)
	Fx.light(last, Color("#ff8a3a"), 6.0, 10.0)

# --- Sunsteel orb ----------------------------------------------------------------------

func _black_hole(target: Vector3) -> void:
	var centre := _ground(target) + Vector3.UP * 2.6
	var duration := 5.5
	_sound("black_hole", -3.0)
	var dark := StandardMaterial3D.new(); dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; dark.albedo_color = Color(0, 0, 0)
	var disk_hot := Fx.glow_material(Color("#ffc890"), 2.6)
	var disk_cool := Fx.glow_material(Color("#ff7a3a"), 1.4)
	var lens := Fx.glow_material(Color("#c8a8ff"), 2.0)
	var halo := Fx.glow_material(Color("#6a3cff"), 0.9)
	var tick := [0.0]; var pull := [0.0]; var ended := [false]
	Fx.spawn(self, centre, duration, func(node: Node3D, age: float, dt: float) -> void:
		var grow := smoothstep(0.0, 0.8, age)
		var collapse := smoothstep(duration - 0.5, duration - 0.1, age)
		var size := grow * (1.0 - collapse)
		node.get_child(0).scale = Vector3.ONE * maxf(0.01, 1.7 * size)
		var disks: Node3D = node.get_child(1)
		disks.scale = Vector3.ONE * maxf(0.01, size)
		disks.get_child(0).rotation.y += dt * 4.5
		disks.get_child(1).rotation.y -= dt * 3.0
		var facing_ring: Node3D = node.get_child(2)
		var cam_at: Vector3 = get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() != null else centre + Vector3.BACK
		facing_ring.global_basis = _basis_along((cam_at - centre).normalized()).scaled(Vector3.ONE * maxf(0.01, size * (1.0 + 0.04 * sin(age * 9.0))))
		pull[0] -= dt
		if pull[0] <= 0.0 and size > 0.3:
			pull[0] = 0.2
			for enemy in _targets():
				var offset: Vector3 = centre - enemy.global_position
				var d := offset.length()
				if d < 14.0 and d > 0.6 and enemy.has_method("receive_impulse"):
					enemy.receive_impulse(offset.normalized() * lerpf(7.0, 2.5, d / 14.0))
			for i in 3:
				var a := randf() * TAU
				game.burst(centre + Vector3(cos(a) * 6.0, randf_range(-1.0, 2.0), sin(a) * 6.0), Color("#9a6cff"), 2)
		tick[0] -= dt
		if tick[0] <= 0.0 and size > 0.5:
			tick[0] = 0.4
			_area(centre - Vector3.UP * 2.0, 4.0, 3)
		if collapse >= 1.0 and not ended[0]:
			ended[0] = true
			_sound("void_burst", -3.0)
			_shake(0.6, 240)
			_area(centre - Vector3.UP * 2.0, 7.0, 14, false, 8.0)
			game.burst(centre, Color("#d7a6ff"), 24)
			game.comic_impact("COLLAPSE!", centre + Vector3.UP * 2.0, Color("#d7a6ff"))
	)
	var fx := get_child(get_child_count() - 1)
	Fx.sphere(fx, 1.0, dark, 24)
	var disks := Node3D.new(); fx.add_child(disks)
	disks.rotation = Vector3(0.35, 0, 0.18)
	Fx.mesh_node(disks, Fx.ring(1.15, 2.6, 64), disk_hot)
	var outer := Fx.mesh_node(disks, Fx.ring(1.4, 4.2, 64), disk_cool); outer.rotation.z = 0.1
	var facing_ring := Node3D.new(); fx.add_child(facing_ring)
	Fx.mesh_node(facing_ring, Fx.ring(1.72, 2.05, 64), lens)
	Fx.mesh_node(facing_ring, Fx.ring(1.9, 3.6, 64), halo)
	Fx.light(fx, Color("#9a6cff"), 4.0, 14.0)

func _erase_target(target: Vector3) -> Node3D:
	var lock = game.player.get("lock_target")
	if is_instance_valid(lock) and lock.has_method("take_damage"): return lock
	var best: Node3D = null; var best_d := 6.0
	for enemy in _targets():
		var d: float = enemy.global_position.distance_to(target)
		if d < best_d: best_d = d; best = enemy
	if best != null: return best
	var aim := _aim(); var hand := _hand()
	var best_off := 2.5
	for enemy in _targets():
		var c: Vector3 = enemy.global_position + Vector3.UP * 0.8
		var along := (c - hand).dot(aim)
		if along < 0.0 or along > 32.0: continue
		var off := (c - hand - aim * along).length()
		if off < best_off: best_off = off; best = enemy
	return best

## Erase, after the Void: no light show. Mr. Justice slowly raises one open hand toward
## the target, and it is simply gone, leaving only its shadow burned flat onto the ground
## where it stood. Bosses are too strong to erase outright: their shadow flickers on the
## ground and they lose a third of their health.
func _shadow_erase(target: Vector3) -> void:
	var victim := _erase_target(target)
	if victim == null:
		game.toast("Erase needs a living target. Lock on, or aim right at one.", 2.5)
		return
	var p = game.player
	var boss := is_boss(victim)
	var toward: Vector3 = victim.global_position - p.global_position; toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.1 else -p.visual.global_basis.z
	_hold_cast(toward, 1.6)
	if p.visual.has_method("play_gesture"): p.visual.play_gesture("palm_out", 2.0)
	_sound("erase", -6.0)
	get_tree().create_timer(0.85, false).timeout.connect(func() -> void:
		if not is_instance_valid(victim) or not is_instance_valid(p): return
		var foot: Vector3 = _ground(victim.global_position)
		var away: Vector3 = victim.global_position - p.global_position; away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else toward
		var shade := _burn_shadow(victim, foot, away, 10.0 if not boss else 1.4)
		_shake(0.12, 60)
		if boss:
			victim.take_damage(maxi(1, ceili(float(max_hp(victim)) / 3.0)))
			game.comic_impact("ERASED -1/3", victim.global_position + Vector3.UP * 3.0, Color("#b9b2c8"))
			return
		var was_visible: bool = victim.visible
		victim.visible = false
		game.burst(foot + Vector3.UP * 0.9, Color("#0b0810"), 10)
		var hp = victim.get("health")
		victim.take_damage(int(hp) + 999 if hp != null else 9999)
		if is_instance_valid(victim) and victim.get("health") != null and int(victim.get("health")) > 0:
			# It could not be erased here (a scripted foe): it reappears and the shadow fades.
			victim.visible = was_visible
			if is_instance_valid(shade): shade.queue_free()
	)

## Copies the target's silhouette, laid flat on the ground and stretched away from Mr.
## Justice like a shadow burned there, then fades it out after `linger` seconds.
func _burn_shadow(victim: Node3D, foot: Vector3, away: Vector3, linger: float) -> Node3D:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.albedo_color = Color(0.015, 0.01, 0.02, 0.9)
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var figure := Node3D.new()
	var count := 0
	for mesh in victim.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null or count > 80: continue
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.material_override = ink
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		figure.add_child(copy)
		copy.transform = Transform3D(Basis.IDENTITY, -foot) * mesh.global_transform
		count += 1
	var holder := Fx.spawn(self, foot + Vector3.UP * 0.04, linger + 2.0, func(_node: Node3D, age: float, _dt: float) -> void:
		ink.albedo_color.a = 0.9 * (1.0 - smoothstep(linger, linger + 2.0, age))
	)
	holder.add_child(figure)
	# Lay the figure down along the ground, pointing away from the hero, and press it flat.
	var side := away.cross(Vector3.UP).normalized()
	var lay := Basis(side, -PI * 0.5)
	figure.basis = Basis.from_scale(Vector3(1.0, 0.015, 1.0)) * lay.scaled(Vector3(1.0, 1.0, 1.0)) * Basis.from_scale(Vector3(1.0, 1.25, 1.0))
	return holder

func _sun_bomb(target: Vector3) -> void:
	var p = game.player
	var aim_point := _ground(target)
	var lock = p.get("lock_target")
	if is_instance_valid(lock): aim_point = _ground(lock.global_position)
	var form_time := 2.2
	var flight := 1.0
	var above: Vector3 = p.global_position + Vector3.UP * 7.5
	_sound("sun_bomb_charge", -4.0)
	var ahead: Vector3 = aim_point - p.global_position; ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.5 else -p.visual.global_basis.z
	_hold_cast(ahead, form_time)
	if p.visual.has_method("play_gesture"): p.visual.play_gesture("hands_up", form_time + 0.55, form_time)
	var core := Fx.solid_glow(Color("#ffe9a8"), 1.25)
	var shell := Fx.glow_material(Color("#ffa820"), 1.1)
	var flare := Fx.glow_material(Color("#ff6a10"), 0.6)
	var corona := Fx.glow_material(Color("#ff9a2a"), 1.4)
	var mote_mat := Fx.glow_material(Color("#fff0a0"), 2.2)
	var launched := [false]; var boomed := [false]; var feed := [0.0]
	Fx.spawn(self, above, form_time + flight, func(node: Node3D, age: float, dt: float) -> void:
		var size: float = lerpf(0.3, 4.2, smoothstep(0.0, form_time, age))
		node.get_child(0).scale = Vector3.ONE * size * 0.72
		node.get_child(1).scale = Vector3.ONE * size * (1.0 + 0.04 * sin(age * 20.0))
		var rings: Node3D = node.get_child(2)
		rings.scale = Vector3.ONE * size * 1.35
		rings.get_child(0).rotation.y += dt * 2.0; rings.get_child(1).rotation.x += dt * 1.6; rings.get_child(2).rotation.z += dt * 2.4
		(node.get_child(3) as OmniLight3D).light_energy = 2.0 + size * 2.0
		node.get_child(4).scale = Vector3.ONE * size * (1.3 + 0.08 * sin(age * 13.0))
		if age < form_time:
			# Gathered between his raised hands, rising above his head as it grows.
			if is_instance_valid(p): node.global_position = p.global_position + ahead * (0.8 + size * 0.55) + Vector3.UP * (2.6 + size * 0.85)
			feed[0] -= dt
			if feed[0] <= 0.0:
				feed[0] = 0.05
				_mote(node.global_position, size, mote_mat)
		else:
			if not launched[0]:
				launched[0] = true
				above = node.global_position
				_sound("sun_bomb_throw", -4.0)
			var t := minf(1.0, (age - form_time) / flight)
			node.global_position = above.lerp(aim_point + Vector3.UP * size * 0.3, t * t)
			if t >= 1.0 and not boomed[0]:
				boomed[0] = true
				_sun_bomb_impact(aim_point)
				node.visible = false
	)
	var fx := get_child(get_child_count() - 1)
	Fx.sphere(fx, 1.0, core, 24)
	Fx.sphere(fx, 1.0, shell, 24)
	var rings := Node3D.new(); fx.add_child(rings)
	for axis in [Vector3(0.0, 0, 0.3), Vector3(PI * 0.5, 0, 0), Vector3(0.6, 0, PI * 0.5)]:
		var r := Fx.mesh_node(rings, Fx.ring(0.9, 1.0, 48), corona); r.rotation = axis
	Fx.light(fx, Color("#ffd24a"), 3.0, 24.0)
	Fx.sphere(fx, 1.0, flare, 20)

## A mote of light streaming into the forming sun from all around.
func _mote(centre: Vector3, size: float, material: Material) -> void:
	var from := centre + Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)).normalized() * randf_range(12.0, 22.0)
	var fx := Fx.spawn(self, from, 0.6, func(node: Node3D, age: float, _dt: float) -> void:
		node.global_position = from.lerp(centre, smoothstep(0.0, 0.6, age))
		node.scale = Vector3.ONE * (1.0 - age / 0.6 * 0.6)
	)
	Fx.sphere(fx, 0.18 + size * 0.02, material, 6)

func _sun_bomb_impact(at: Vector3) -> void:
	_sound("sun_bomb_impact", -1.0)
	_shake(1.0, 450)
	game.player.feel_hit_stop(0.12)
	_area(at, 11.0, 30, true, 9.0)
	game.comic_impact("SUN BOMB!", at + Vector3.UP * 6.0, Color("#fff2b0"))
	var flash := Fx.glow_material(Color("#fff6d0"), 2.4)
	var fire := Fx.glow_material(Color("#ff9a30"), 1.0)
	var ring_mat := Fx.glow_material(Color("#ffe27a"), 2.2)
	Fx.spawn(self, at, 2.4, func(node: Node3D, age: float, _dt: float) -> void:
		var t := age / 2.4
		node.get_child(0).scale = Vector3.ONE * lerpf(1.0, 8.5, sqrt(minf(1.0, age / 0.45)))
		Fx.fade(flash, 0.8 * (1.0 - smoothstep(0.02, 0.25, t)))
		node.get_child(1).scale = Vector3.ONE * lerpf(2.0, 8.0, sqrt(minf(1.0, age / 0.9)))
		Fx.fade(fire, 0.5 * (1.0 - smoothstep(0.1, 0.6, t)))
		var rings: Node3D = node.get_child(2)
		for i in rings.get_child_count():
			rings.get_child(i).scale = Vector3.ONE * lerpf(2.0, 30.0, sqrt(clampf((age - float(i) * 0.2) / 1.4, 0.0, 1.0)))
		Fx.fade(ring_mat, 1.0 - smoothstep(0.3, 0.8, t))
		var column: Node3D = node.get_child(3)
		column.scale = Vector3(1.0 - t, 1, 1.0 - t)
		(node.get_child(4) as OmniLight3D).light_energy = 20.0 * (1.0 - t)
	)
	var fx := get_child(get_child_count() - 1)
	Fx.sphere(fx, 1.0, flash, 24)
	Fx.sphere(fx, 1.0, fire, 24)
	var rings := Node3D.new(); fx.add_child(rings)
	for i in 3:
		var r := Fx.mesh_node(rings, Fx.ring(0.85, 1.0, 64), ring_mat); r.position.y = 0.2
	var column := Node3D.new(); fx.add_child(column)
	Fx.column(column, 3.0, 60.0, flash, 20).position.y = 30.0
	Fx.light(fx, Color("#ffe27a"), 20.0, 40.0)
	for i in 24:
		var a := TAU * float(i) / 24.0
		game.burst(at + Vector3(cos(a) * 6.0, 1.0, sin(a) * 6.0), Color("#ffe27a"), 3)

func _seraph_rift() -> void:
	if is_instance_valid(rift):
		game.toast("The rift is already open.", 2.0)
		return
	rift = load("res://scripts/seraph_rift.gd").new()
	add_child(rift)
	rift.begin(game, self)
