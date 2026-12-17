extends RefCounted
## Elemental magic for themed enemies (the kinds an enemy can choose are listed in
## enemy_attack_choreo.gd VARIANTS). Every spell is telegraphed and can be avoided:
##   bolt    one projectile at Mr. Justice's chest, fired along the wind-up's aim;
##   volley  three in a fan;
##   strike  a glowing circle follows him through most of the wind-up, then locks; the
##           blow (lightning from the sky, roots, spikes or a pillar) lands on that spot;
##   nova    a ring bursts out around the caster (its telegraph ring swells to the radius).
## Bolts travel in the enemy's own projectile list, so the existing dodge, freeze and
## clean-up rules apply to them too.

const B = preload("res://scripts/build.gd")
const FX = preload("res://scripts/enemy_magic_fx.gd")
const Host = preload("res://scripts/enemy_spell_host.gd")
const Spells = preload("res://scripts/spell_collection.gd")

## Which of Mr. Justice's spells lends each element its look (enemy_spell_host.gd draws them
## with his own effects): bolt (and volley), strike and nova, whether the strike falls from
## the sky, and a tint for elements he has no exact match for.
const SPELLS := {
	"fire": {"bolt": "fireball", "strike": "meteor_fall", "nova": "ring_of_fire", "sky": true},
	"ice": {"bolt": "ice_shard", "strike": "glacier_spike", "nova": "frost_nova"},
	"lightning": {"bolt": "spark_jolt", "strike": "skybolt", "nova": "thunderclap", "sky": true},
	"nature": {"bolt": "thorn_shot", "strike": "vine_snare", "nova": "overgrowth"},
	"shadow": {"bolt": "shade_bolt", "strike": "umbral_trap", "nova": "eclipse"},
	"crystal": {"bolt": "prism_fan", "strike": "glacier_spike", "nova": "sunburst", "tint": ["#ff7ad8", "#fff2ff"]},
	"light": {"bolt": "glimmer", "strike": "judgement_pillar", "nova": "sunburst", "sky": true},
	"sand": {"bolt": "pebble_spray", "strike": "earthquake", "nova": "earthquake", "tint": ["#d9a85a", "#fff1cf"]},
	"wind": {"bolt": "cyclone_blades", "strike": "tornado", "nova": "gale_ring"},
	"earth": {"bolt": "rock_throw", "strike": "landslide", "nova": "earthquake"},
	"sound": {"bolt": "void_orb", "strike": "event_horizon", "nova": "event_horizon", "tint": ["#8fb0ff", "#f2f7ff"]},
	"fizz": {"bolt": "water_bolt", "strike": "geyser", "nova": "geyser", "tint": ["#8a3a14", "#fff4dc"]},
	"sugar": {"bolt": "prism_fan", "strike": "judgement_pillar", "nova": "sunburst", "tint": ["#ff8ad0", "#ffffff"]},
}
static var _spell_cache := {}

## The hero spell an element's attack borrows, tinted where needed.
static func spell_for(element: String, kind: String) -> Dictionary:
	var key := element + ":" + kind
	if _spell_cache.has(key): return _spell_cache[key]
	var row: Dictionary = SPELLS.get(element, SPELLS.light)
	var id: String = row.get("nova" if kind == "nova" else "strike" if kind == "strike" else "bolt")
	var spell: Dictionary = Spells.spell_by_id(id)
	if spell.is_empty(): spell = Spells.spell_by_id("glimmer")
	if row.has("tint"):
		spell.color = row.tint[0]; spell.accent = row.tint[1]
		spell.core_color = row.tint[1]; spell.trail_color = row.tint[0]
		spell.erase("rim_color")
	_spell_cache[key] = spell
	return spell

static func _host(actor) -> Node3D:
	return Host.of(actor.game) if actor.game != null else null
const STRIKE_RADIUS := 1.35
const NOVA_RADIUS := 3.3

## [bright core, outer colour, glow] per element.
const LOOK := {
	"fire": ["#ffe09a", "#ff6a2a", 0.9],
	"ice": ["#f2fdff", "#7fd4ff", 0.7],
	"lightning": ["#fffde8", "#ffe14a", 1.0],
	"nature": ["#e4ffb0", "#4fa83a", 0.55],
	"shadow": ["#e2c8ff", "#5a2a8a", 0.75],
	"crystal": ["#fff2ff", "#ff7ad8", 0.85],
	"light": ["#fffdf0", "#ffd35a", 1.0],
	"sand": ["#fff1cf", "#d9a85a", 0.45],
	"wind": ["#f6fffc", "#9fe3d0", 0.6],
	"earth": ["#ead6ae", "#8a6a44", 0.2],
	"sound": ["#f2f7ff", "#8fb0ff", 0.8],
	"fizz": ["#fff4dc", "#8a3a14", 0.35],
	"sugar": ["#ffffff", "#ff8ad0", 0.7],
}

static func is_magic(kind: String) -> bool:
	return kind in ["bolt", "volley", "strike", "nova"]

static func _look(element: String) -> Array:
	return LOOK.get(element, LOOK.light)

static func _mats(element: String) -> Array:
	var look := _look(element)
	return [B.mat(look[0], 0, float(look[2])), B.mat(look[1], 0, float(look[2]) * 0.7)]

static func _fx(parent: Node, at: Vector3, life: float, mode: String) -> Node3D:
	var node := Node3D.new()
	node.set_script(FX)
	node.life = life
	node.mode = mode
	parent.add_child(node)
	node.top_level = true
	node.global_position = at
	node.scale = Vector3.ONE * 0.01
	return node

static func _world(actor) -> Node:
	return actor.get_parent() if actor.get_parent() != null else actor

## Called when the wind-up starts: a sigil follows Mr. Justice for a strike, a circle gathers
## at the caster's feet for a nova, and the spell gathers at its mouth or hands for a bolt.
static func begin(actor) -> void:
	clear(actor)
	var host := _host(actor)
	var kind: String = actor.attack_mode
	var spell := spell_for(actor.magic_element, kind)
	var hold: float = actor.windup_total + 0.25
	if host != null:
		match kind:
			"strike":
				actor.magic_marker = host.glyph(actor.game.player.global_position + Vector3.UP * 0.05, spell, "anticipation", hold, STRIKE_RADIUS * 0.62)
			"nova":
				actor.set_meta("cast_glyph", host.glyph(actor.global_position + Vector3.UP * 0.05, spell, "cast", hold, 0.9))
			_:
				actor.set_meta("cast_glyph", host.glyph(_source(actor), spell, "cast", hold, 0.32))
		if kind != "strike" or actor.magic_marker != null: return
	if kind != "strike" or actor.game == null: return
	var mats := _mats(actor.magic_element)
	var marker := _fx(_world(actor), actor.game.player.global_position, 999.0, "spin")
	marker.name = "SpellMarker"
	B.ring(marker, Vector3(0, 0.06, 0), STRIKE_RADIUS, 0.05, mats[1]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.ring(marker, Vector3(0, 0.07, 0), STRIKE_RADIUS * 0.55, 0.035, mats[0]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.scale = Vector3.ONE
	actor.magic_marker = marker

## Every physics frame: the strike circle tracks him, then locks; the nova ring swells.
static func tick(actor, dt: float) -> void:
	var marker: Node3D = actor.magic_marker
	if actor.windup <= 0.0 and actor.has_meta("cast_glyph"): clear(actor)
	if is_instance_valid(marker):
		if actor.windup <= 0.0 or actor.attack_mode != "strike":
			clear(actor)
		else:
			var progress: float = 1.0 - actor.windup / maxf(0.01, actor.windup_total)
			if progress < 0.68 and actor.game != null:
				var target: Vector3 = actor.game.player.global_position
				marker.global_position = marker.global_position.lerp(target, 1.0 - exp(-dt * 7.0))
			if marker.name == "SpellMarker":
				var pulse: float = 1.0 + sin(actor.clock * (9.0 + progress * 14.0)) * 0.05
				marker.scale = Vector3(pulse, 1.0, pulse) * lerpf(1.25, 1.0, smoothstep(0.0, 0.3, progress))
	if actor.attack_mode == "nova" and actor.windup > 0.0 and actor.telegraph != null:
		var progress: float = 1.0 - actor.windup / maxf(0.01, actor.windup_total)
		actor.telegraph.scale = Vector3.ONE * (NOVA_RADIUS / 0.65) * lerpf(0.35, 1.0, smoothstep(0.0, 0.85, progress))

static func clear(actor) -> void:
	if is_instance_valid(actor.magic_marker): actor.magic_marker.queue_free()
	actor.magic_marker = null
	if actor.has_meta("cast_glyph"):
		var glow: Variant = actor.get_meta("cast_glyph")
		if is_instance_valid(glow): glow.queue_free()
		actor.remove_meta("cast_glyph")

## The moment the wind-up completes.
static func release(actor) -> void:
	if actor.has_meta("cast_glyph"):
		var glow: Variant = actor.get_meta("cast_glyph")
		if is_instance_valid(glow): glow.queue_free()
		actor.remove_meta("cast_glyph")
	match actor.attack_mode:
		"bolt": _bolt(actor, 0.0)
		"volley":
			for spread in [-0.28, 0.0, 0.28]: _bolt(actor, spread)
		"strike": _strike(actor)
		"nova": _nova(actor)
	actor.magic_cooldown = randf_range(6.0, 9.0)

static func _hurt_player(actor) -> void:
	if actor.game == null or not is_instance_valid(actor.game.player): return
	actor.game.player.take_damage(int(actor.profile.damage))

# ---- Bolts -----------------------------------------------------------------------------

static func _source(actor) -> Vector3:
	var launch := actor.model.find_child("LaunchPoint", true, false) as Node3D
	if launch != null: return launch.global_position
	if actor.head != null: return actor.head.global_position + actor.model.global_basis.z * -0.15
	return actor.global_position + Vector3.UP * float(actor.profile.height) * 0.55

static func _bolt(actor, spread: float) -> void:
	var element: String = actor.magic_element
	var spell := spell_for(element, "bolt")
	var host := _host(actor)
	var bolt: Node3D = host.bolt(spell, _source(actor)) if host != null else null
	var drawn_by_host := bolt != null
	if not drawn_by_host:
		bolt = _fx(actor, _source(actor), 999.0, "spin")
		bolt.name = "SpellBolt"
		bolt.scale = Vector3.ONE * 1.6
		_bolt_body(bolt, element)
	var direction := Vector3(actor.attack_direction.x, 0, actor.attack_direction.z).normalized()
	if actor.game != null and is_instance_valid(actor.game.player):
		var target: Vector3 = actor.game.player.global_position + Vector3.UP * 0.95
		var flat := Vector3(target.x - bolt.global_position.x, 0, target.z - bolt.global_position.z)
		if flat.length() > 0.5: direction = flat.normalized()
		direction = direction.rotated(Vector3.UP, spread)
		var across := flat.length()
		if across > 0.5: direction = (direction + Vector3.UP * clampf((target.y - bolt.global_position.y) / across, -0.6, 0.6)).normalized()
	if not drawn_by_host:
		bolt.look_at(bolt.global_position + direction, Vector3.UP)
		if element in ["ice", "crystal", "wind", "sugar"]: bolt.spin_rate = 9.0
	actor.projectiles.append({"node": bolt, "direction": direction, "life": 2.2, "speed": 10.5, "spell": spell})

## A spell bolt ended: hit him, hit the world or ran out. Burst where it stopped.
static func bolt_end(actor, bolt: Dictionary, at: Vector3, struck: bool) -> void:
	var host := _host(actor)
	if host == null or not bolt.has("spell"): return
	host.glyph(at, bolt.spell, "impact", 0.5 if struck else 0.35, 0.55 if struck else 0.38)

static func _bolt_body(node: Node3D, element: String) -> void:
	var mats := _mats(element)
	var core: Material = mats[0]
	var outer: Material = mats[1]
	match element:
		"ice", "crystal", "sugar":
			B.facet(node, Vector3(0, 0, -0.1), Vector3(0.13, 0.13, 0.62), core)
			for k in 3:
				var a := float(k) * TAU / 3.0
				B.facet(node, Vector3(cos(a) * 0.09, sin(a) * 0.09, 0.08), Vector3(0.07, 0.07, 0.36), outer)
		"nature":
			B.facet(node, Vector3(0, 0, -0.12), Vector3(0.07, 0.07, 0.75), core)
			B.facet(node, Vector3(0, 0, 0.18), Vector3(0.12, 0.12, 0.3), outer)
		"lightning":
			for k in 3:
				B.facet(node, Vector3((0.07 if k % 2 == 0 else -0.07), 0, -0.3 + k * 0.28), Vector3(0.06, 0.06, 0.34), core)
			B.facet(node, Vector3.ZERO, Vector3(0.2, 0.2, 0.25), outer)
		"shadow", "sound":
			B.facet(node, Vector3.ZERO, Vector3(0.34, 0.34, 0.34), outer)
			B.facet(node, Vector3.ZERO, Vector3(0.17, 0.17, 0.17), core)
			for k in 3:
				var a := float(k) * TAU / 3.0
				B.facet(node, Vector3(cos(a) * 0.26, sin(a) * 0.26, 0.12), Vector3(0.07, 0.07, 0.07), core)
		"wind":
			B.facet(node, Vector3.ZERO, Vector3(0.55, 0.05, 0.2), core)
			B.facet(node, Vector3(0, 0, 0.12), Vector3(0.4, 0.04, 0.16), outer)
		"earth", "sand":
			B.facet(node, Vector3.ZERO, Vector3(0.3, 0.26, 0.34), outer)
			B.facet(node, Vector3(0.08, 0.06, 0.12), Vector3(0.16, 0.14, 0.18), core)
		_:
			B.facet(node, Vector3(0, 0, -0.04), Vector3(0.22, 0.22, 0.34), core)
			B.facet(node, Vector3(0, 0, 0.1), Vector3(0.32, 0.32, 0.46), outer)
			for k in 2: B.facet(node, Vector3(0, 0, 0.36 + k * 0.2), Vector3(0.14 - k * 0.05, 0.14 - k * 0.05, 0.18), outer)
	for child in node.get_children():
		if child is GeometryInstance3D: child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ---- Strikes and novas -----------------------------------------------------------------

static func _ground(actor, at: Vector3) -> Vector3:
	if actor.game != null and actor.game.world != null and actor.game.world.has_method("height_at"):
		at.y = actor.game.world.height_at(at.x, at.z)
	return at

static func _strike(actor) -> void:
	var marker: Node3D = actor.magic_marker
	var at: Vector3 = marker.global_position if is_instance_valid(marker) else (actor.game.player.global_position if actor.game != null else actor.global_position)
	clear(actor)
	at = _ground(actor, at)
	var host := _host(actor)
	if host != null:
		var spell := spell_for(actor.magic_element, "strike")
		if bool(SPELLS.get(actor.magic_element, {}).get("sky", false)): host.sky_strike(at, spell, 0.6)
		host.glyph(at + Vector3.UP * 0.05, spell, "burst", 0.8, STRIKE_RADIUS * 0.75)
	else:
		_strike_fx(_world(actor), at, actor.magic_element)
	if actor.game != null and is_instance_valid(actor.game.player):
		var p: Vector3 = actor.game.player.global_position
		if Vector2(p.x - at.x, p.z - at.z).length() < STRIKE_RADIUS + 0.25 and absf(p.y - at.y) < 2.5: _hurt_player(actor)

static func _nova(actor) -> void:
	var at: Vector3 = _ground(actor, actor.global_position)
	var host := _host(actor)
	if host != null:
		var spell := spell_for(actor.magic_element, "nova")
		host.glyph(at + Vector3.UP * 0.05, spell, "burst", 0.85, NOVA_RADIUS * 0.62)
		host.glyph(at + Vector3.UP * 0.6, spell, "impact", 0.5, 0.9)
	else:
		_nova_fx(_world(actor), at, actor.magic_element)
	if actor.telegraph != null: actor.telegraph.scale = Vector3.ONE
	if actor.game != null and is_instance_valid(actor.game.player):
		var p: Vector3 = actor.game.player.global_position
		if Vector2(p.x - at.x, p.z - at.z).length() < NOVA_RADIUS and absf(p.y - at.y) < 2.2: _hurt_player(actor)

static func _strike_fx(parent: Node, at: Vector3, element: String) -> void:
	var mats := _mats(element)
	var flash := _fx(parent, at, 0.5, "expand")
	B.ring(flash, Vector3(0, 0.08, 0), STRIKE_RADIUS, 0.09, mats[0])
	match element:
		"lightning":
			var bolt := _fx(parent, at, 0.6, "pop")
			bolt.grow = 0.03
			bolt.flicker = true
			var x := 0.0
			for k in 6:
				var nx := (0.35 if k % 2 == 0 else -0.35) * (1.0 - k * 0.12)
				var y0 := 9.0 - k * 1.5
				var seg := B.facet(bolt, Vector3((x + nx) * 0.5, y0 - 0.75, 0), Vector3(0.12, 1.65, 0.12), mats[0])
				seg.rotation.z = atan2(nx - x, 1.5)
				x = nx
			B.facet(bolt, Vector3(0, 0.3, 0), Vector3(0.9, 0.5, 0.9), mats[1])
		"nature", "earth", "crystal", "ice":
			var spikes := _fx(parent, at, 0.85, "rise")
			spikes.grow = 0.09
			for k in 7:
				var a := float(k) * TAU / 7.0 + 0.3
				var r := 0.0 if k == 0 else STRIKE_RADIUS * 0.55
				var spike := B.facet(spikes, Vector3(cos(a) * r, 0.7 if k == 0 else 0.5, sin(a) * r), Vector3(0.28, 1.5 if k == 0 else 1.0, 0.28), mats[1] if k % 2 else mats[0])
				spike.rotation = Vector3(sin(a) * 0.35 if k else 0.0, 0, -cos(a) * 0.35 if k else 0.0)
		_:
			# A funnel of the element erupting from the circle: a bright core beam, a tapering
			# sheath, rings climbing it, and shards thrown out around the base.
			var column := _fx(parent, at, 0.75, "rise")
			column.grow = 0.08
			B.cyl(column, Vector3(0, 2.6, 0), 0.16, 5.2, mats[0], false, 0.04)
			B.cyl(column, Vector3(0, 1.1, 0), STRIKE_RADIUS * 0.62, 2.2, mats[1], false, STRIKE_RADIUS * 0.18)
			for k in 3:
				B.ring(column, Vector3(0, 0.45 + k * 0.75, 0), STRIKE_RADIUS * (0.75 - k * 0.18), 0.05, mats[0])
			for k in 6:
				var a := float(k) * TAU / 6.0
				var shard := B.facet(column, Vector3(cos(a) * STRIKE_RADIUS * 0.8, 0.35, sin(a) * STRIKE_RADIUS * 0.8), Vector3(0.16, 0.7, 0.16), mats[k % 2])
				shard.rotation = Vector3(sin(a) * 0.6, 0, -cos(a) * 0.6)
	for node in [flash] + flash.get_parent().get_children().slice(-3):
		_no_shadow(node)

static func _nova_fx(parent: Node, at: Vector3, element: String) -> void:
	var mats := _mats(element)
	var ring := _fx(parent, at, 0.6, "expand")
	B.ring(ring, Vector3(0, 0.15, 0), NOVA_RADIUS, 0.14, mats[0])
	B.ring(ring, Vector3(0, 0.1, 0), NOVA_RADIUS * 0.82, 0.08, mats[1])
	for k in 16:
		var a := float(k) * TAU / 16.0
		var tall := 1.15 if k % 2 == 0 else 0.7
		var shard := B.facet(ring, Vector3(cos(a), tall * 0.5, sin(a)) * Vector3(NOVA_RADIUS * 0.94, 1, NOVA_RADIUS * 0.94), Vector3(0.24, tall, 0.24), mats[k % 2])
		shard.rotation = Vector3(sin(a) * 0.45, 0, -cos(a) * 0.45)
	# A low inner burst at the caster's feet so the blast reads as coming from it.
	for k in 6:
		var a := float(k) * TAU / 6.0 + 0.3
		var spray := B.facet(ring, Vector3(cos(a) * 0.9, 0.3, sin(a) * 0.9), Vector3(0.2, 0.6, 0.2), mats[0])
		spray.rotation = Vector3(sin(a) * 0.8, 0, -cos(a) * 0.8)
	if element == "lightning": ring.flicker = true
	_no_shadow(ring)

static func _no_shadow(node: Node) -> void:
	if not (node is Node3D): return
	for child in node.find_children("*", "GeometryInstance3D", true, false):
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
