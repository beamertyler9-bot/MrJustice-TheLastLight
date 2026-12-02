extends Node3D
## Seraph Rift: the sunsteel orb's last spell, played as a short cinematic.
##   0.0  The clouds turn grey and rain starts to fall.
##   2.5  A crack of light appears in the sky and slowly grows.
##   6.2  It splits open into a blazing rift.
##   7.4  A beam of holy light comes down.
##   7.8  A biblically accurate angel descends slowly through the beam...
##  12.2  ...stops in mid-air, its eyes open, and it calls out.
##  14.0  Beams of light and lightning come down on every enemy (bosses too).
##  17.0  The angel rises back into the rift; it closes and the sky clears.
const Fx = preload("res://scripts/arsenal_fx.gd")
const LENGTH := 21.0
var game
var owner_spells
var age := 0.0
var cam: Camera3D
var player_cam: Camera3D
var rift_centre := Vector3.ZERO
var hover := Vector3.ZERO
var ground := Vector3.ZERO
var facing := Vector3.FORWARD
var crack: MeshInstance3D
var crack_mesh := ImmediateMesh.new()
var crack_points: Array = []
var branches: Array = []
var lens: Node3D
var beam: Node3D
var angel: Node3D
var rift_light: OmniLight3D
var bars: CanvasLayer
var _beam_mat: StandardMaterial3D
var _beam_core: StandardMaterial3D
var _crack_mat: StandardMaterial3D
var _lens_mats: Array = []
var tear: MeshInstance3D
var tear_mesh := ImmediateMesh.new()
var _tear_mat: StandardMaterial3D
var _tear_noise: Array = []
var _fired := {}
var _strike_queue: Array = []
var _strike_clock := 0.0
var _flash := 0.0
var _hud_was_visible := true
var storm: MeshInstance3D
var _storm_mat: StandardMaterial3D
## The rift's plane faces back toward where the hero stands.
var rift_basis := Basis.IDENTITY

func begin(owner_game, spells) -> void:
	game = owner_game; owner_spells = spells
	name = "SeraphRift"
	var p = game.player
	facing = -p.visual.global_basis.z; facing.y = 0; facing = facing.normalized() if facing.length() > 0.01 else Vector3.FORWARD
	ground = _ground(p.global_position + facing * 22.0)
	hover = ground + Vector3.UP * 13.0
	rift_centre = ground + Vector3.UP * 52.0
	rift_basis = Basis.looking_at((p.global_position + Vector3.UP * 2.0 - rift_centre).normalized() * -1.0, Vector3.UP)
	p.set("cinematic", LENGTH)
	player_cam = p.camera
	cam = Camera3D.new(); cam.fov = 62.0; cam.far = 4000.0
	add_child(cam)
	cam.global_transform = player_cam.global_transform
	cam.make_current()
	_letterbox(true)
	_build_storm()
	_build_crack()
	_build_lens()
	_tear_mat = Fx.glow_material(Color(1, 1, 1), 1.5)
	tear = MeshInstance3D.new(); tear.mesh = tear_mesh; tear.material_override = _tear_mat
	tear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tear)
	var rng := RandomNumberGenerator.new(); rng.seed = 4411
	for i in crack_points.size(): _tear_noise.append([rng.randf_range(0.7, 1.3), rng.randf_range(0.7, 1.3)])
	_build_beam()
	rift_light = Fx.light(self, Color("#fff0c0"), 0.0, 120.0)
	rift_light.global_position = rift_centre - Vector3.UP * 4.0
	_sound("storm_gather", -6.0)

func _ground(at: Vector3) -> Vector3:
	var y: float = game.world.surface_height_at(at.x, at.z) if game.world.has_method("surface_height_at") else at.y
	if absf(y - at.y) > 30.0: y = at.y
	return Vector3(at.x, y, at.z)

func _sound(id: String, gain := -6.0, pitch := 1.0) -> void:
	if game.audio != null and game.audio.has_method("sfx"): game.audio.sfx(id, gain, pitch)

func _once(key: String) -> bool:
	if _fired.has(key): return false
	_fired[key] = true
	return true

# --- build -----------------------------------------------------------------------------

## A grey storm veil drawn round the camera behind everything near: it greys the sky and
## the distance as the clouds roll in.
func _build_storm() -> void:
	var dome := SphereMesh.new(); dome.radius = 700.0; dome.height = 1400.0; dome.radial_segments = 24; dome.rings = 12
	_storm_mat = StandardMaterial3D.new()
	_storm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_storm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_storm_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	_storm_mat.albedo_color = Color(0.36, 0.38, 0.42, 0.0)
	_storm_mat.disable_fog = true
	_storm_mat.render_priority = -100
	_storm_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	storm = MeshInstance3D.new(); storm.mesh = dome; storm.material_override = _storm_mat
	storm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(storm)

## The crack: a jagged line across the sky (facing the hero), with forks.
func _build_crack() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 9073
	var right: Vector3 = rift_basis.x
	var upward: Vector3 = rift_basis.y
	crack_points = []
	var n := 34
	for i in n + 1:
		var f := float(i) / float(n) * 2.0 - 1.0
		var jag := upward * rng.randf_range(-1.6, 1.6) * (1.0 - absf(f) * 0.5)
		crack_points.append(rift_centre + right * f * 30.0 + jag)
	for k in 7:
		var from_index := rng.randi_range(4, n - 4)
		var origin: Vector3 = crack_points[from_index]
		var dir := (upward if rng.randf() < 0.5 else -upward) * rng.randf_range(0.6, 1.0) + right * rng.randf_range(-0.8, 0.8)
		var pts := [origin]
		for j in 5:
			pts.append(pts[-1] + dir.normalized() * rng.randf_range(1.6, 2.8) + right * rng.randf_range(-0.6, 0.6) + upward * rng.randf_range(-0.6, 0.6))
		branches.append({"at": absf(float(from_index) / float(n) * 2.0 - 1.0), "points": pts})
	_crack_mat = Fx.glow_material(Color("#fff2c8"), 2.6)
	crack = MeshInstance3D.new(); crack.mesh = crack_mesh; crack.material_override = _crack_mat
	crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crack)

func _draw_crack(reveal: float, width: float) -> void:
	crack_mesh.clear_surfaces()
	var n := crack_points.size() - 1
	if reveal * float(n) * 0.5 < 0.6: return
	var to_cam: Vector3 = (cam.global_position - rift_centre).normalized()
	crack_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var f := absf((float(i) + 0.5) / float(n) * 2.0 - 1.0)
		if f > reveal: continue
		var w := width * (1.0 - f / maxf(reveal, 0.01) * 0.85)
		_ribbon(crack_points[i], crack_points[i + 1], w, to_cam)
	for b in branches:
		if float(b.at) > reveal * 0.95: continue
		var grow := clampf((reveal - float(b.at)) * 3.0, 0.0, 1.0)
		var pts: Array = b.points
		var count := int(grow * float(pts.size() - 1))
		for j in count:
			_ribbon(pts[j], pts[j + 1], width * 0.45 * (1.0 - float(j) / 5.0), to_cam)
	crack_mesh.surface_end()

func _ribbon(a: Vector3, b: Vector3, w: float, to_cam: Vector3) -> void:
	var side := (b - a).cross(to_cam).normalized() * w
	for v in [[a - side, 0.0], [a, 1.0], [b, 1.0], [a - side, 0.0], [b, 1.0], [b - side, 0.0], [a, 1.0], [a + side, 0.0], [b + side, 0.0], [a, 1.0], [b + side, 0.0], [b, 1.0]]:
		crack_mesh.surface_set_color(Color(1, 1, 1, v[1]))
		crack_mesh.surface_add_vertex(v[0])

## The opened rift: nested lens shapes of light, hot gold at the rim, white at the heart.
func _build_lens() -> void:
	lens = Node3D.new(); add_child(lens)
	lens.global_position = rift_centre
	lens.global_basis = rift_basis
	for spec in [[1.0, Color("#ff9a2a"), 1.1], [0.8, Color("#ffd27a"), 1.2], [0.5, Color("#fff6dc"), 1.4]]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segments := 48
		for i in segments:
			var a0 := float(i) / float(segments) * TAU; var a1 := float(i + 1) / float(segments) * TAU
			var p0 := Vector3(cos(a0) * 30.0 * spec[0], sin(a0) * 9.0 * spec[0] * absf(sin(a0)) ** 0.35, 0)
			var p1 := Vector3(cos(a1) * 30.0 * spec[0], sin(a1) * 9.0 * spec[0] * absf(sin(a1)) ** 0.35, 0)
			st.set_color(Color(1, 1, 1, 1)); st.add_vertex(Vector3.ZERO)
			st.set_color(Color(1, 1, 1, 0.55)); st.add_vertex(p0); st.add_vertex(p1)
		var m := Fx.glow_material(spec[1], spec[2])
		_lens_mats.append(m)
		Fx.mesh_node(lens, st.commit(), m)
	var swirl := Fx.mesh_node(lens, Fx.ring(0.5, 1.0, 64), Fx.glow_material(Color("#fff2c8"), 1.6))
	swirl.name = "Swirl"; swirl.rotation.x = PI * 0.5; swirl.scale = Vector3(14, 1, 5)
	lens.scale = Vector3(1, 0.001, 1)
	lens.visible = false

func _build_beam() -> void:
	beam = Node3D.new(); add_child(beam)
	var height := rift_centre.y - ground.y
	beam.global_position = ground
	_beam_mat = Fx.glow_material(Color("#ffd98a"), 0.8)
	_beam_core = Fx.glow_material(Color("#fff3c8"), 1.1)
	var shell := Fx.column(beam, 7.0, height, _beam_mat, 28, 9.0); shell.position.y = height * 0.5
	var core := Fx.column(beam, 2.6, height, _beam_core, 20, 3.4); core.position.y = height * 0.5
	var pool := Fx.mesh_node(beam, Fx.sigil(12), _beam_core); pool.scale = Vector3.ONE * 8.0; pool.position.y = 0.15
	beam.visible = false

# --- run -------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if game == null or not is_instance_valid(game.player): queue_free(); return
	age += dt
	var p = game.player
	p.set("cinematic", maxf(0.0, LENGTH - age))
	# Weather: grey skies and rain, cleared again at the end.
	game.weather_override = smoothstep(0.0, 2.5, age) * (1.0 - smoothstep(17.5, 20.5, age))
	storm.global_position = cam.global_position
	_storm_mat.albedo_color.a = 0.78 * game.weather_override
	# Crack and opening.
	var reveal := smoothstep(2.5, 6.0, age)
	var crack_width := lerpf(0.25, 0.7, smoothstep(4.5, 6.2, age)) * (1.0 - smoothstep(6.6, 7.4, age) * 0.5) * (1.0 - smoothstep(18.0, 19.5, age))
	_draw_crack(reveal, crack_width)
	if age >= 2.5 and _once("crack"): _sound("rift_crack", -3.0)
	var open := smoothstep(6.2, 7.4, age) * (1.0 - smoothstep(18.2, 19.6, age))
	lens.visible = open > 0.001
	lens.scale = Vector3(lerpf(0.5, 0.85, open), maxf(0.001, open * 0.55), 1)
	var swirl: Node3D = lens.get_node("Swirl"); swirl.rotation.y += dt * 1.2
	for m in _lens_mats: Fx.fade(m, open * 0.35)
	_draw_tear(open)
	if age >= 6.2 and _once("open"): _sound("rift_open", -2.0); _flash = 1.0
	# Distant lightning while the crack grows.
	if age > 2.8 and age < 7.0 and _once("bolt_%d" % int(age * 1.6)):
		_lightning(_crack_point(randf_range(-0.8, 0.8)), _ground(ground + Vector3(randf_range(-40, 40), 0, randf_range(-40, 40))), 0.35)
		_flash = maxf(_flash, 0.5)
		_sound("thunder", -8.0, randf_range(0.85, 1.1))
	# The holy beam.
	var shine := smoothstep(7.4, 8.0, age) * (1.0 - smoothstep(18.0, 19.0, age))
	beam.visible = shine > 0.001
	beam.scale = Vector3(lerpf(0.2, 1.0, shine), 1, lerpf(0.2, 1.0, shine))
	Fx.fade(_beam_mat, shine * 0.22); Fx.fade(_beam_core, shine * 0.42)
	if age >= 7.4 and _once("beam"): _sound("holy_beam", -3.0)
	# The angel.
	if age >= 7.8 and not is_instance_valid(angel) and age < 19.5:
		angel = load("res://scripts/seraph_angel.gd").new()
		add_child(angel)
		angel.scale = Vector3.ONE * 1.8
		angel.global_position = rift_centre
	if is_instance_valid(angel):
		var descend := smoothstep(7.8, 12.2, age)
		var rise := smoothstep(17.0, 19.4, age)
		angel.global_position = rift_centre.lerp(hover, descend).lerp(rift_centre, rise) + Vector3.UP * sin(age * 1.3) * 0.4
		angel.awake = smoothstep(12.2, 12.8, age) * (1.0 - rise)
		angel.spin = 1.0 + 3.0 * smoothstep(12.2, 13.0, age) * (1.0 - smoothstep(16.5, 17.5, age))
		if age >= 12.3 and _once("call"):
			_sound("seraph_call", 0.0)
			_flash = 0.8
			game.player.camera_trauma = minf(1.0, game.player.camera_trauma + 0.35)
		if rise >= 1.0: angel.queue_free()
	# Judgement.
	if age >= 14.0 and _once("judge"): _begin_judgement()
	_tick_strikes(dt)
	# Light and flash.
	_flash = maxf(0.0, _flash - dt * 2.5)
	rift_light.light_energy = 6.0 * open + 10.0 * _flash
	_camera(dt)
	if age >= LENGTH: _finish()

## The opened rift: the crack itself torn apart, ragged along both lips, molten gold at
## the edges and white-hot at the heart.
func _draw_tear(open: float) -> void:
	tear_mesh.clear_surfaces()
	if open <= 0.002: return
	var up: Vector3 = rift_basis.y
	var n := crack_points.size()
	var gold := Color(1.0, 0.62, 0.2, 0.9); var hot := Color(1.0, 0.97, 0.88, 1.0); var edge := Color(1.0, 0.45, 0.1, 0.0)
	tear_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n - 1:
		var rows := []
		for j in [i, i + 1]:
			var f := absf(float(j) / float(n - 1) * 2.0 - 1.0)
			var h: float = open * 10.0 * pow(maxf(0.0, 1.0 - f * f), 0.9)
			var p: Vector3 = crack_points[j]
			var top: Vector3 = p + up * h * float(_tear_noise[j][0]); var bottom: Vector3 = p - up * h * float(_tear_noise[j][1])
			rows.append([top + up * 0.9, top, p, bottom, bottom - up * 0.9])
		var colors := [edge, gold, hot, gold, edge]
		for k in 4:
			var a0: Vector3 = rows[0][k]; var a1: Vector3 = rows[0][k + 1]; var b0: Vector3 = rows[1][k]; var b1: Vector3 = rows[1][k + 1]
			tear_mesh.surface_set_color(colors[k]); tear_mesh.surface_add_vertex(a0)
			tear_mesh.surface_set_color(colors[k + 1]); tear_mesh.surface_add_vertex(a1)
			tear_mesh.surface_set_color(colors[k + 1]); tear_mesh.surface_add_vertex(b1)
			tear_mesh.surface_set_color(colors[k]); tear_mesh.surface_add_vertex(a0)
			tear_mesh.surface_set_color(colors[k + 1]); tear_mesh.surface_add_vertex(b1)
			tear_mesh.surface_set_color(colors[k]); tear_mesh.surface_add_vertex(b0)
	tear_mesh.surface_end()

func _crack_point(f: float) -> Vector3:
	var n := crack_points.size() - 1
	var index := clampi(int((f * 0.5 + 0.5) * float(n)), 0, n)
	return crack_points[index]

func _lightning(top: Vector3, to: Vector3, life: float) -> void:
	if game.get("magic") == null or game.magic.presentation == null: return
	game.magic.presentation.sky_strike(top, to, owner_spells._storm_spell(), life, 1.6)

func _light_pillar(top: Vector3, to: Vector3, life: float) -> void:
	if game.get("magic") == null or game.magic.presentation == null: return
	game.magic.presentation.sky_strike(top, to, owner_spells._light_spell(), life, 2.0)

func _begin_judgement() -> void:
	_sound("judgement_rain", -2.0)
	var p = game.player
	var foes: Array = []
	for enemy in p.combat_damage_targets():
		if enemy.global_position.distance_to(p.global_position) < 90.0: foes.append(enemy)
	foes.sort_custom(func(a, b) -> bool: return a.global_position.distance_to(hover) < b.global_position.distance_to(hover))
	for enemy in foes: _strike_queue.append(weakref(enemy))
	for i in 14:
		var a := randf() * TAU; var r := randf_range(6.0, 34.0)
		_strike_queue.append(_ground(hover + Vector3(cos(a) * r, 0, sin(a) * r)))
	_strike_queue.shuffle()

func _tick_strikes(dt: float) -> void:
	if _strike_queue.is_empty(): return
	_strike_clock -= dt
	if _strike_clock > 0.0: return
	_strike_clock = 0.09
	var item = _strike_queue.pop_front()
	var at: Vector3
	var victim: Node3D = null
	if item is WeakRef:
		victim = item.get_ref()
		if not is_instance_valid(victim): return
		at = victim.global_position
	else:
		at = item
	var top := hover + Vector3(randf_range(-3, 3), 2.0, randf_range(-3, 3))
	if randf() < 0.5: _lightning(top, at, 0.5)
	else: _light_pillar(at + Vector3.UP * 40.0, at, 0.6)
	if randf() < 0.5: _lightning(rift_centre + Vector3(randf_range(-12, 12), 0, 0), at, 0.4)
	game.burst(at + Vector3.UP * 0.6, Color("#fff2b0"), 10)
	_sound("smite", -7.0, randf_range(0.85, 1.2))
	_flash = maxf(_flash, 0.35)
	game.player.camera_trauma = minf(1.0, game.player.camera_trauma + 0.12)
	if is_instance_valid(victim):
		var hp = victim.get("health")
		var amount := 99999 if hp == null else int(hp) + 99999
		victim.take_damage(amount)
		game.comic_impact("SMITE!", at + Vector3.UP * 2.4, Color("#fff2b0"))

# --- camera ----------------------------------------------------------------------------

func _shot(position: Vector3, look: Vector3) -> Transform3D:
	var t := Transform3D(Basis.IDENTITY, position)
	return t.looking_at(look, Vector3.UP) if position.distance_to(look) > 0.1 else t

func _camera(dt: float) -> void:
	var p = game.player
	var hero: Vector3 = p.global_position + Vector3.UP * 1.2
	var back := -facing
	var right := facing.cross(Vector3.UP).normalized()
	var angel_at: Vector3 = angel.global_position if is_instance_valid(angel) else hover
	var low := _shot(hero + back * 7.0 + right * 2.0 + Vector3.UP * 0.6, rift_centre.lerp(hero, 0.15))
	var wanted: Transform3D
	if age < 2.5:
		wanted = player_cam.global_transform.interpolate_with(low, smoothstep(0.0, 2.5, age))
	elif age < 7.4:
		var push := smoothstep(2.5, 7.4, age)
		wanted = _shot(hero + back * lerpf(7.0, 5.0, push) + right * 2.0 + Vector3.UP * lerpf(0.6, 0.2, push), rift_centre)
	elif age < 12.2:
		var orbit := smoothstep(7.4, 12.2, age)
		wanted = _shot(hero + back * 6.0 + right * lerpf(2.0, -4.0, orbit) + Vector3.UP * 0.8, angel_at)
	elif age < 14.0:
		var close := smoothstep(12.2, 13.2, age)
		var near_pos := angel_at + (hero - angel_at).normalized() * lerpf(26.0, 17.0, close) + Vector3.UP * -2.0
		wanted = _shot(near_pos, angel_at)
	elif age < 17.0:
		var wide := hero + back * 14.0 + right * 5.0 + Vector3.UP * 15.0
		wanted = _shot(wide, ground.lerp(hero, 0.3) + Vector3.UP * 4.0)
	elif age < 19.0:
		wanted = _shot(hero + back * 8.0 + Vector3.UP * 1.0, angel_at.lerp(rift_centre, 0.5))
	else:
		wanted = player_cam.global_transform
	var rate := 1.0 - exp(-dt * (2.2 if age < 19.0 else 4.0))
	var shake: float = float(p.camera_trauma) * 0.25
	cam.global_transform = cam.global_transform.interpolate_with(wanted, rate)
	if shake > 0.01: cam.global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake

func _letterbox(show: bool) -> void:
	if game.get("hud") != null and game.hud is CanvasItem:
		if show: _hud_was_visible = game.hud.visible
		game.hud.visible = (not show) and _hud_was_visible
	if show:
		bars = CanvasLayer.new(); bars.layer = 50; add_child(bars)
		for top in [true, false]:
			var bar := ColorRect.new(); bar.color = Color(0, 0, 0, 1)
			bar.anchor_left = 0; bar.anchor_right = 1
			bar.anchor_top = 0.0 if top else 0.88; bar.anchor_bottom = 0.12 if top else 1.0
			bars.add_child(bar)
	elif is_instance_valid(bars):
		bars.queue_free()

func _finish() -> void:
	game.weather_override = 0.0
	if is_instance_valid(game.player):
		game.player.set("cinematic", 0.0)
		if is_instance_valid(player_cam): player_cam.make_current()
	_letterbox(false)
	queue_free()

func _exit_tree() -> void:
	if game != null:
		game.weather_override = 0.0
		if is_instance_valid(game.player): game.player.set("cinematic", 0.0)
		if is_instance_valid(player_cam) and player_cam.is_inside_tree(): player_cam.make_current()
		if game.get("hud") != null and game.hud is CanvasItem: game.hud.visible = true
