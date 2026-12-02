extends RefCounted
## Every tool and weapon, modelled from code: lofted blades with real cross sections
## (diamond, fullered, single edged), lathed grips, pommels and hafts, tapered axe and pick
## heads, langets, guards and wraps. Low poly and flat shaded, with realistic proportions
## for a four-foot hero (a real weapon's length x 0.7, in model units of 0.4615 m).
##
## Frame (shared with the hand mount): the grip is at the origin and the weapon runs up +Y.
## Blades spread their edges along X with the flat facing Z; axe bits face -Z; pick heads
## run along Z.

const Arsenal = preload("res://scripts/arsenal.gd")
const FLAME_SHADER = preload("res://shaders/weapon_flame.gdshader")

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}

# ---------------------------------------------------------------- materials

const LOOK := {
	"wood": ["#7a5232", 0.0, 0.85], "darkwood": ["#4a2f1d", 0.0, 0.8], "leather": ["#5a3826", 0.0, 0.75], "cord": ["#c7a36a", 0.0, 0.9],
	"stone": ["#8d918d", 0.0, 0.95], "flint": ["#5b6064", 0.05, 0.6], "iron": ["#6f757a", 0.6, 0.5], "iron_dark": ["#4d5257", 0.6, 0.55],
	"steel": ["#cdd5dc", 0.85, 0.26], "steel_dark": ["#8e98a1", 0.8, 0.35], "brass": ["#b98a3c", 0.8, 0.35], "gold": ["#d9aa42", 0.9, 0.25],
	"mythril": ["#b4ddff", 0.75, 0.2], "mythril_deep": ["#5f8fc4", 0.7, 0.3], "ember": ["#2b1614", 0.5, 0.45], "ember_red": ["#7a2016", 0.4, 0.5],
	"sunsteel": ["#ffd977", 0.85, 0.22], "sun_white": ["#fff4cf", 0.6, 0.2], "obsidian": ["#1c1424", 0.3, 0.08], "prism": ["#c9a8ff", 0.2, 0.05],
	"dawn": ["#f3f6ff", 0.7, 0.18], "wrap_red": ["#8e2c25", 0.0, 0.8], "wrap_black": ["#1d1a1c", 0.0, 0.85], "wrap_blue": ["#2f4f86", 0.0, 0.8],
	"wrap_white": ["#e9e1cf", 0.0, 0.85], "bone": ["#d9ccad", 0.0, 0.7], "gem_blue": ["#4fb7ff", 0.1, 0.1], "gem_sun": ["#fff0a0", 0.1, 0.1], "gem_fire": ["#ff8a2a", 0.1, 0.1],
}
const GLOW := {"gold_inlay": ["#ffb02a", 1.4], "mythril_rune": ["#6fd0ff", 2.2], "ember_glow": ["#ff5a14", 2.2], "sun_glow": ["#fff0a6", 2.6], "gem_blue": ["#4fb7ff", 1.6],
	"gem_sun": ["#fff0a0", 2.4], "gem_fire": ["#ff8a2a", 2.6], "prism_glow": ["#d8b8ff", 1.2], "dawn_glow": ["#ffffff", 1.0], "obsidian_sheen": ["#6b3fa8", 0.5]}

static func material(key: String) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	if LOOK.has(key):
		m.albedo_color = Color(LOOK[key][0]); m.metallic = float(LOOK[key][1]); m.roughness = float(LOOK[key][2])
	if GLOW.has(key):
		if not LOOK.has(key): m.albedo_color = Color(GLOW[key][0]); m.roughness = 0.3
		m.emission_enabled = true; m.emission = Color(GLOW[key][0]); m.emission_energy_multiplier = float(GLOW[key][1])
	if key == "orb_core":
		m.albedo_color = Color("#fff3c0"); m.emission_enabled = true; m.emission = Color("#ffb43a"); m.emission_energy_multiplier = 1.3
	if key == "orb_glass":
		m.albedo_color = Color(1.0, 0.86, 0.5, 0.32); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.metallic = 0.2; m.roughness = 0.05
		m.emission_enabled = true; m.emission = Color("#ffb84a"); m.emission_energy_multiplier = 0.35; m.rim_enabled = true; m.rim = 0.8
	if key == "prism":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color.a = 0.78
		m.emission_enabled = true; m.emission = Color("#b48cff"); m.emission_energy_multiplier = 0.6
	if key == "obsidian":
		m.emission_enabled = true; m.emission = Color("#3a1f5c"); m.emission_energy_multiplier = 0.25
	if key == "dawn":
		m.emission_enabled = true; m.emission = Color("#fff6da"); m.emission_energy_multiplier = 0.45
	if key == "sunsteel":
		m.emission_enabled = true; m.emission = Color("#ffcc55"); m.emission_energy_multiplier = 0.35
	if key == "mythril":
		m.emission_enabled = true; m.emission = Color("#7cc6ff"); m.emission_energy_multiplier = 0.18
	_mats[key] = m
	return m

# ---------------------------------------------------------------- mesh kit

## A mesh being built, one SurfaceTool per material, flat shaded.
class Kit:
	var parts := {}
	func tri(key: String, a: Vector3, b: Vector3, c: Vector3) -> void:
		if not parts.has(key):
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); parts[key] = st
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1.0e-12: return
		n = n.normalized()
		var st: SurfaceTool = parts[key]
		for p in [a, b, c]:
			st.set_normal(n); st.add_vertex(p)
	func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		tri(key, a, b, c); tri(key, a, c, d)
	## Triangles turned so their face points along `toward`.
	func face(key: String, a: Vector3, b: Vector3, c: Vector3, toward: Vector3) -> void:
		if (b - a).cross(c - a).dot(toward) < 0.0: tri(key, a, c, b)
		else: tri(key, a, b, c)
	func face4(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, toward: Vector3) -> void:
		face(key, a, b, c, toward); face(key, a, c, d, toward)
	func mesh() -> ArrayMesh:
		var out := ArrayMesh.new()
		for key in parts:
			var st: SurfaceTool = parts[key]
			st.commit(out)
			out.surface_set_material(out.get_surface_count() - 1, WeaponModelsMaterial.get_for(key))
		return out

	## Loft a closed cross section along stations. Each station: {y, w, t, x (centre shift),
	## z}. section: loop of (x_frac, z_frac). Ends are capped (a point if w and t are 0).
	func loft(key: String, section: Array, stations: Array, xform := Transform3D.IDENTITY) -> void:
		var rings := []
		for s in stations:
			var ring := []
			for q in section:
				ring.append(xform * Vector3(float(s.get("x", 0.0)) + q.x * float(s.w), float(s.y), float(s.get("z", 0.0)) + q.y * float(s.t)))
			rings.append(ring)
		var n: int = section.size()
		var centres := []
		for i in stations.size():
			centres.append(xform * Vector3(float(stations[i].get("x", 0.0)), float(stations[i].y), float(stations[i].get("z", 0.0))))
		for i in range(rings.size() - 1):
			var axis_mid: Vector3 = (centres[i] + centres[i + 1]) * 0.5
			for k in n:
				var a: Vector3 = rings[i][k]; var b: Vector3 = rings[i][(k + 1) % n]
				var c: Vector3 = rings[i + 1][(k + 1) % n]; var d: Vector3 = rings[i + 1][k]
				face4(key, a, b, c, d, (a + b + c + d) * 0.25 - axis_mid)
		var last := rings.size() - 1
		_cap(key, rings[0], centres[0] - centres[1])
		_cap(key, rings[last], centres[last] - centres[last - 1])

	func _cap(key: String, ring: Array, toward: Vector3) -> void:
		var c := Vector3.ZERO
		for p in ring: c += p
		c /= float(ring.size())
		var spread := 0.0
		for p in ring: spread = maxf(spread, p.distance_to(c))
		if spread < 1.0e-5: return
		for k in ring.size():
			face(key, c, ring[k], ring[(k + 1) % ring.size()], toward)

	## Lathe: profile of (radius, y) turned about Y with `sides` facets.
	func lathe(key: String, profile: Array, sides: int = 8, xform := Transform3D.IDENTITY, twist := 0.0) -> void:
		var section := []
		for k in sides:
			var a := TAU * float(k) / float(sides) + twist
			section.append(Vector2(cos(a), sin(a)))
		var stations := []
		for p in profile: stations.append({"y": p.y, "w": p.x, "t": p.x})
		loft(key, section, stations, xform)

	## A flat plate cut from a 2-D outline (in the plane given by `u` and `v`), thick along
	## `n`, thinning toward vertices whose thickness factor is low (bevelled edges).
	func plate(key: String, outline: Array, thickness: Array, u: Vector3, v: Vector3, n: Vector3, origin := Vector3.ZERO) -> void:
		var front := []; var back := []
		for i in outline.size():
			var p: Vector2 = outline[i]
			var t: float = float(thickness[i]) if i < thickness.size() else float(thickness[0])
			front.append(origin + u * p.x + v * p.y + n * t)
			back.append(origin + u * p.x + v * p.y - n * t)
		var flat := PackedVector2Array(outline)
		var order := Geometry2D.triangulate_polygon(flat)
		if order.is_empty():
			order = Geometry2D.triangulate_polygon(PackedVector2Array(Array(flat).duplicate()))
		for i in range(0, order.size(), 3):
			var a: int = order[i]; var b: int = order[i + 1]; var c: int = order[i + 2]
			face(key, front[a], front[b], front[c], n); face(key, back[a], back[b], back[c], -n)
		var mid := Vector3.ZERO
		for p in front + back: mid += p
		mid /= float(front.size() * 2)
		for i in outline.size():
			var j := (i + 1) % outline.size()
			face4(key, front[i], back[i], back[j], front[j], (front[i] + front[j] + back[i] + back[j]) * 0.25 - mid)

	func box(key: String, center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
		var h := size * 0.5
		var c := []
		for k in 8: c.append(center + basis * Vector3(h.x * (1 if k & 1 else -1), h.y * (1 if k & 2 else -1), h.z * (1 if k & 4 else -1)))
		for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			var mid: Vector3 = (c[f[0]] + c[f[1]] + c[f[2]] + c[f[3]]) * 0.25
			face4(key, c[f[0]], c[f[1]], c[f[2]], c[f[3]], mid - center)

class WeaponModelsMaterial:
	static func get_for(key: String) -> Material:
		return load("res://scripts/weapon_models.gd").material(key)

# ---------------------------------------------------------------- shared parts

const DIAMOND := [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
## A fullered blade: edges, then the shoulders of the fuller, dipping to its groove.
const FULLERED := [Vector2(1, 0), Vector2(0.45, 0.85), Vector2(0.18, 0.55), Vector2(-0.18, 0.55), Vector2(-0.45, 0.85),
	Vector2(-1, 0), Vector2(-0.45, -0.85), Vector2(-0.18, -0.55), Vector2(0.18, -0.55), Vector2(0.45, -0.85)]
## Hexagonal (flattened diamond) for heavier blades.
const HEX := [Vector2(1, 0), Vector2(0.55, 1), Vector2(-0.55, 1), Vector2(-1, 0), Vector2(-0.55, -1), Vector2(0.55, -1)]
## Single edge (katana): sharp edge at +x, a ridge line (shinogi) and a thick spine at -x.
const KATANA := [Vector2(1, 0), Vector2(0.25, 0.75), Vector2(-0.75, 1), Vector2(-1, 0.55), Vector2(-1, -0.55), Vector2(-0.75, -1), Vector2(0.25, -0.75)]

static func _blade(kit: Kit, key: String, section: Array, base_y: float, length: float, base_w: float, thick: float, shape: Callable, stations := 9, curve := 0.0) -> void:
	var rows := []
	for i in stations + 1:
		var f := float(i) / float(stations)
		var w: float = base_w * float(shape.call(f))
		var t: float = thick * lerpf(1.0, 0.35, f) * (1.0 if f < 0.999 else 0.0)
		rows.append({"y": base_y + length * f, "w": w, "t": t, "x": -curve * f * f})
	kit.loft(key, section, rows)

## Grip: a slightly waisted cylinder with raised wrap rings.
static func _grip(kit: Kit, key: String, y0: float, y1: float, r: float, rings := 0, ring_key := "") -> void:
	kit.lathe(key, [Vector2(r * 0.9, y0), Vector2(r, lerpf(y0, y1, 0.3)), Vector2(r, lerpf(y0, y1, 0.7)), Vector2(r * 0.9, y1)], 6)
	for i in rings:
		var y := lerpf(y0, y1, (float(i) + 0.5) / float(rings))
		kit.lathe(ring_key if ring_key != "" else key, [Vector2(r * 1.12, y - 0.012), Vector2(r * 1.12, y + 0.012)], 6)

static func _pommel(kit: Kit, key: String, y: float, r: float, style := "ball") -> void:
	match style:
		"wheel":
			var x := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0))
			kit.lathe(key, [Vector2(r * 0.6, -r * 0.45), Vector2(r, -r * 0.3), Vector2(r, r * 0.3), Vector2(r * 0.6, r * 0.45)], 8, x)
		"pear":
			kit.lathe(key, [Vector2(0.001, y - r * 1.4), Vector2(r * 0.8, y - r), Vector2(r, y - r * 0.3), Vector2(r * 0.55, y + r * 0.3)], 6)
		"cap":
			kit.lathe(key, [Vector2(r * 0.7, y - r * 0.5), Vector2(r, y - r * 0.2), Vector2(r * 0.8, y + r * 0.3)], 6)
		_:
			kit.lathe(key, [Vector2(0.001, y - r), Vector2(r * 0.8, y - r * 0.6), Vector2(r, y), Vector2(r * 0.8, y + r * 0.6), Vector2(0.001, y + r)], 6)

static func _cross(kit: Kit, key: String, y: float, half: float, h: float, d: float, swept := 0.0) -> void:
	# Quillons: tapered bars out to each side, optionally swept toward the blade.
	for side in [-1.0, 1.0]:
		var rows := [{"y": 0.0, "w": h, "t": d}, {"y": half * 0.6, "w": h * 0.8, "t": d * 0.85, "x": -side * swept * 0.3}, {"y": half, "w": h * 0.55, "t": d * 0.6, "x": -side * swept}]
		var basis := Basis(Vector3.BACK, -side * PI * 0.5)
		kit.loft(key, HEX, rows, Transform3D(basis, Vector3(0, y, 0)))
	kit.box(key, Vector3(0, y, 0), Vector3(h * 2.2, h * 1.6, d * 2.1))

static func _haft(kit: Kit, key: String, y0: float, y1: float, r0: float, r1: float, sides := 6) -> void:
	kit.lathe(key, [Vector2(r0 * 0.8, y0 - 0.01), Vector2(r0, y0), Vector2(lerpf(r0, r1, 0.5), lerpf(y0, y1, 0.5)), Vector2(r1, y1), Vector2(r1 * 0.85, y1 + 0.01)], sides)

static func _wrap(kit: Kit, key: String, y0: float, y1: float, r: float, turns := 5) -> void:
	for i in turns:
		var y := lerpf(y0, y1, (float(i) + 0.5) / float(turns))
		kit.lathe(key, [Vector2(r, y - 0.018), Vector2(r * 1.08, y), Vector2(r, y + 0.018)], 6, Transform3D.IDENTITY, 0.3 * i)

# ---------------------------------------------------------------- tier styling

static func _tier_keys(tier: String) -> Dictionary:
	match tier:
		"stone": return {"blade": "flint", "fit": "cord", "grip": "wood", "wrap": "cord", "trim": "stone", "glow": ""}
		"iron": return {"blade": "iron", "fit": "iron_dark", "grip": "leather", "wrap": "leather", "trim": "iron_dark", "glow": ""}
		"steel": return {"blade": "steel", "fit": "steel_dark", "grip": "leather", "wrap": "wrap_black", "trim": "brass", "glow": ""}
		"mythril": return {"blade": "mythril", "fit": "mythril_deep", "grip": "wrap_blue", "wrap": "wrap_blue", "trim": "steel", "glow": "mythril_rune", "gem": "gem_blue"}
		"ember": return {"blade": "ember", "fit": "ember_red", "grip": "wrap_red", "wrap": "wrap_black", "trim": "ember_red", "glow": "ember_glow", "gem": "gem_fire"}
		"sunsteel": return {"blade": "sunsteel", "fit": "gold", "grip": "wrap_white", "wrap": "wrap_white", "trim": "gold", "glow": "sun_glow", "gem": "gem_sun"}
	return {"blade": "iron", "fit": "iron_dark", "grip": "leather", "wrap": "leather", "trim": "iron_dark", "glow": ""}

# ---------------------------------------------------------------- weapons

static func _sword(kit: Kit, tier: String) -> void:
	var k := _tier_keys(tier)
	match tier:
		"stone":
			# A knapped stone blade bound into a wooden hilt: thick, slightly irregular.
			_blade(kit, "flint", HEX, 0.06, 0.92, 0.075, 0.032, func(f): return (1.0 - 0.15 * f + 0.06 * sin(f * 23.0)) * (1.0 if f < 0.72 else smoothstep(1.0, 0.72, f)), 8)
			kit.box("wood", Vector3(0, 0.06, 0), Vector3(0.2, 0.05, 0.06))
			_grip(kit, "wood", -0.2, 0.04, 0.03)
			_wrap(kit, "cord", -0.17, 0.02, 0.032, 5)
			_wrap(kit, "cord", 0.07, 0.17, 0.05, 3)
			_pommel(kit, "wood", -0.23, 0.04, "cap")
		"mythril":
			_blade(kit, "mythril", FULLERED, 0.09, 1.08, 0.058, 0.02, func(f): return (1.0 + 0.18 * sin(f * PI) - 0.1 * f) * (1.0 if f < 0.8 else smoothstep(1.0, 0.8, f)), 12)
			_blade(kit, "mythril_rune", DIAMOND, 0.14, 0.78, 0.008, 0.0225, func(f): return 1.0 - f * 0.6, 4)
			_cross(kit, "mythril_deep", 0.07, 0.2, 0.026, 0.03, 0.07)
			kit.lathe("gem_blue", [Vector2(0.001, -0.036), Vector2(0.03, 0.0), Vector2(0.001, 0.036)], 6, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.07, 0)))
			_grip(kit, "wrap_blue", -0.2, 0.05, 0.028, 4, "steel")
			_pommel(kit, "mythril_deep", -0.23, 0.04, "pear")
			kit.lathe("gem_blue", [Vector2(0.001, -0.3), Vector2(0.022, -0.27), Vector2(0.001, -0.24)], 6)
		"ember":
			# A broad, wicked blade, black as cooled lava, its edges still glowing.
			_blade(kit, "ember", HEX, 0.09, 1.04, 0.07, 0.03, func(f): return (1.0 + 0.08 * f - 0.05 * sin(f * 19.0)) * (1.0 if f < 0.74 else smoothstep(1.0, 0.74, f)), 11)
			# Glowing cutting edges: two thin strips of molten metal along both edges.
			for side in [-1.0, 1.0]:
				var strip := []
				for i in 12:
					var f := float(i) / 11.0
					var half: float = 0.07 * (1.0 + 0.08 * f - 0.05 * sin(f * 19.0)) * (1.0 if f < 0.74 else smoothstep(1.0, 0.74, f))
					strip.append({"y": 0.09 + 1.04 * f, "w": 0.008 * (1.0 - f * 0.6), "t": 0.009 * (1.0 - f * 0.5), "x": side * maxf(0.0, half - 0.004)})
				kit.loft("ember_glow", DIAMOND, strip)
			for side in [-1.0, 1.0]:
				kit.loft("ember_red", HEX, [{"y": 0.0, "w": 0.03, "t": 0.03}, {"y": 0.13, "w": 0.022, "t": 0.022, "x": 0.05}, {"y": 0.2, "w": 0.0, "t": 0.0, "x": 0.12}],
					Transform3D(Basis(Vector3.BACK, -side * 1.1), Vector3(side * 0.02, 0.07, 0)))
			kit.box("ember_red", Vector3(0, 0.07, 0), Vector3(0.09, 0.05, 0.065))
			_grip(kit, "wrap_red", -0.2, 0.045, 0.028, 4, "wrap_black")
			_pommel(kit, "ember_red", -0.23, 0.038, "ball")
			kit.lathe("gem_fire", [Vector2(0.001, -0.037), Vector2(0.022, 0.0), Vector2(0.001, 0.037)], 6, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.07, 0)))
		"sunsteel":
			_blade(kit, "sunsteel", FULLERED, 0.11, 1.12, 0.062, 0.021, func(f): return (1.05 - 0.15 * f) * (1.0 if f < 0.8 else smoothstep(1.0, 0.8, f)), 12)
			_blade(kit, "sun_glow", DIAMOND, 0.14, 0.95, 0.01, 0.0235, func(f): return 1.0 - f * 0.5, 5)
			# A sun disc for a guard, with rays.
			kit.lathe("gold", [Vector2(0.055, -0.014), Vector2(0.078, -0.008), Vector2(0.078, 0.008), Vector2(0.055, 0.014)], 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.085, 0)))
			for i in 8:
				var a := TAU * float(i) / 8.0 + PI / 8.0
				var dir := Vector3(cos(a), sin(a), 0)
				kit.loft("gold", DIAMOND, [{"y": 0.0, "w": 0.018, "t": 0.012}, {"y": 0.12 if i % 2 == 0 else 0.08, "w": 0.0, "t": 0.0}],
					Transform3D(Basis(Vector3.BACK, -atan2(dir.x, dir.y)), Vector3(0, 0.085, 0) + dir * 0.07))
			kit.lathe("gem_sun", [Vector2(0.001, -0.03), Vector2(0.04, 0.0), Vector2(0.001, 0.03)], 8, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.085, 0)))
			_grip(kit, "wrap_white", -0.2, 0.04, 0.028, 4, "gold")
			_pommel(kit, "gold", -0.23, 0.042, "wheel")
		"iron":
			# Viking-age sword: broad, nearly parallel blade with a wide fuller, a short heavy
			# guard and a lobed pommel.
			_blade(kit, "iron", FULLERED, 0.09, 0.96, 0.07, 0.02, func(f): return (1.0 - 0.12 * f) * (1.0 if f < 0.86 else smoothstep(1.0, 0.86, f)), 10)
			kit.box("iron_dark", Vector3(0, 0.068, 0), Vector3(0.21, 0.04, 0.06))
			_grip(kit, "leather", -0.19, 0.05, 0.028, 4, "leather")
			kit.box("iron_dark", Vector3(0, -0.205, 0), Vector3(0.12, 0.03, 0.055))
			for x in [-0.04, 0.0, 0.04]:
				kit.lathe("iron_dark", [Vector2(0.024, -0.22), Vector2(0.026, -0.245), Vector2(0.001, -0.26)], 6, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
		_:
			var blade_key: String = k.blade
			var section := FULLERED if tier == "steel" else HEX
			_blade(kit, blade_key, section, 0.09, 1.03 if tier == "steel" else 0.98, 0.058 if tier == "steel" else 0.06, 0.019 if tier == "steel" else 0.022,
				func(f): return (1.0 - 0.18 * f) * (1.0 if f < 0.82 else smoothstep(1.0, 0.82, f)), 10)
			_cross(kit, k.trim if tier == "steel" else k.fit, 0.07, 0.17 if tier == "steel" else 0.15, 0.024, 0.028, 0.03 if tier == "steel" else 0.0)
			_grip(kit, k.grip, -0.2, 0.05, 0.028, 4, k.wrap)
			_pommel(kit, k.trim if tier == "steel" else k.fit, -0.23, 0.04, "wheel" if tier == "steel" else "ball")

static func _legacy_blade(kit: Kit, look: String) -> void:
	match look:
		"obsidian":
			# Knapped volcanic glass: a faceted, slightly curved blade with a dark iron hilt.
			_blade(kit, "obsidian", DIAMOND, 0.09, 1.02, 0.065, 0.028, func(f): return (1.0 - 0.25 * f + 0.07 * sin(f * 31.0)) * (1.0 if f < 0.75 else smoothstep(1.0, 0.75, f)), 12, 0.06)
			_cross(kit, "iron_dark", 0.07, 0.13, 0.024, 0.028)
			_grip(kit, "wrap_black", -0.2, 0.05, 0.028, 4, "iron_dark")
			_pommel(kit, "iron_dark", -0.23, 0.038, "ball")
		"prism":
			# A crystal saber, curved, cut from singing rock.
			_blade(kit, "prism", DIAMOND, 0.09, 1.1, 0.055, 0.02, func(f): return (1.0 + 0.1 * sin(f * PI)) * (1.0 if f < 0.85 else smoothstep(1.0, 0.85, f)), 12, 0.16)
			_blade(kit, "prism_glow", DIAMOND, 0.12, 0.9, 0.01, 0.021, func(f): return 1.0 - f * 0.5, 5, 0.12)
			_cross(kit, "steel", 0.07, 0.15, 0.022, 0.026, 0.05)
			_grip(kit, "wrap_blue", -0.2, 0.05, 0.027, 4, "steel")
			_pommel(kit, "steel", -0.23, 0.036, "pear")
		"dawn":
			# The Bellkeeper's leaf blade, white gold and faintly shining.
			_blade(kit, "dawn", FULLERED, 0.09, 1.14, 0.06, 0.02, func(f): return (1.0 + 0.28 * sin(f * PI * 0.95)) * (1.0 if f < 0.86 else smoothstep(1.0, 0.86, f)), 14)
			_blade(kit, "dawn_glow", DIAMOND, 0.12, 0.95, 0.008, 0.021, func(f): return 1.0 - f * 0.5, 5)
			_cross(kit, "gold", 0.07, 0.19, 0.024, 0.028, 0.09)
			_grip(kit, "wrap_white", -0.2, 0.05, 0.028, 4, "gold")
			_pommel(kit, "gold", -0.23, 0.042, "pear")

## An axe or pick handle: a little belly bowed toward the bit, a swell and a knob at the end
## so the hand can't slide off.
static func _handle(kit: Kit, key: String, top: float, r: float, bow := 0.02, knob_key := "") -> void:
	var rows := []
	for i in 8:
		var f := float(i) / 7.0
		var y := lerpf(-0.24, top, f)
		var rr := r * (1.0 + 0.18 * smoothstep(0.25, 0.0, f) + 0.1 * smoothstep(0.75, 1.0, f))
		rows.append({"y": y, "w": rr, "t": rr * 0.82, "z": -bow * sin(f * PI)})
	kit.loft(key, [Vector2(1, 0), Vector2(0.5, 0.9), Vector2(-0.5, 0.9), Vector2(-1, 0), Vector2(-0.5, -0.9), Vector2(0.5, -0.9)], rows)
	kit.lathe(knob_key if knob_key != "" else key, [Vector2(r * 1.05, -0.24), Vector2(r * 1.45, -0.27), Vector2(r * 1.2, -0.3), Vector2(r * 0.4, -0.31)], 6)

## A head cut from an outline in the plane of the haft (u: -Z toward the bit is negative
## x; v: up), thick at the eye and ground thin at the edge.
static func _head(kit: Kit, key: String, outline: Array, y: float, eye := 0.05, edge_at := -0.3, edge := 0.006) -> void:
	var thick := []
	for p in outline:
		var reach := absf(p.x) / maxf(0.01, absf(edge_at))
		thick.append(lerpf(eye, edge, smoothstep(0.25, 1.0, reach)))
	kit.plate(key, outline, thick, Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3(0, y, 0))

static func _mirror_x(points: Array) -> Array:
	var out := []
	for i in range(points.size() - 1, -1, -1): out.append(Vector2(-points[i].x, points[i].y))
	return out

## Thin glowing inlay laid on both cheeks of a head.
static func _inlay(kit: Kit, key: String, outline: Array, y: float, depth: float) -> void:
	kit.plate(key, outline, [0.0015], Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3(depth, y, 0))
	kit.plate(key, outline, [0.0015], Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3(-depth, y, 0))

static func _axe(kit: Kit, tier: String) -> void:
	var y := 0.66
	match tier:
		"stone":
			# Neolithic hafted celt: a polished stone wedge pushed through a hole in a thick
			# club-like haft, lashed so it can't work loose.
			var rows := []
			for i in 7:
				var f := float(i) / 6.0
				rows.append({"y": lerpf(-0.26, 0.84, f), "w": lerpf(0.034, 0.058, smoothstep(0.4, 0.85, f)), "t": lerpf(0.032, 0.05, smoothstep(0.4, 0.85, f)), "z": -0.015 * sin(f * PI)})
			kit.loft("wood", HEX, rows)
			kit.loft("stone", HEX, [{"y": -0.08, "w": 0.026, "t": 0.03}, {"y": 0.05, "w": 0.036, "t": 0.05}, {"y": 0.2, "w": 0.03, "t": 0.07}, {"y": 0.31, "w": 0.008, "t": 0.08}, {"y": 0.33, "w": 0.002, "t": 0.06}],
				Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, y, 0.02)))
			_wrap(kit, "cord", y - 0.11, y - 0.05, 0.062, 2)
			_wrap(kit, "cord", y + 0.05, y + 0.1, 0.062, 2)
		"iron":
			# Hudson Bay trade axe: a slim cheek flaring into a fan-shaped bit whose toe sweeps
			# up further than the heel drops; a small poll behind a round eye.
			_handle(kit, "wood", 0.84, 0.028, 0.025)
			_head(kit, "iron", [Vector2(0.07, 0.055), Vector2(-0.04, 0.05), Vector2(-0.14, 0.045), Vector2(-0.26, 0.11), Vector2(-0.34, 0.17), Vector2(-0.37, 0.07), Vector2(-0.38, -0.02),
				Vector2(-0.35, -0.1), Vector2(-0.27, -0.08), Vector2(-0.14, -0.045), Vector2(-0.04, -0.05), Vector2(0.07, -0.055)], y, 0.045, -0.37)
			kit.box("iron_dark", Vector3(0, y, 0.035), Vector3(0.07, 0.115, 0.04))
		"steel":
			# Double-bit felling axe: two mirrored bits around a central eye, on a straight
			# handle (a double bit must swing either way round).
			var half := [Vector2(0.0, 0.065), Vector2(-0.12, 0.068), Vector2(-0.26, 0.12), Vector2(-0.33, 0.14), Vector2(-0.355, 0.05), Vector2(-0.36, -0.03), Vector2(-0.33, -0.12), Vector2(-0.26, -0.1), Vector2(-0.12, -0.068), Vector2(0.0, -0.065)]
			var both := half.duplicate()
			var back := _mirror_x(half)
			back.remove_at(0); back.remove_at(back.size() - 1)
			both.append_array(back)
			_handle(kit, "darkwood", 0.86, 0.028, 0.0)
			_head(kit, "steel", both, y, 0.05, -0.355)
			kit.box("steel_dark", Vector3(0, y, 0), Vector3(0.07, 0.13, 0.06))
			_wrap(kit, "wrap_black", -0.2, 0.05, 0.031, 5)
		"mythril":
			# Elven crescent broad axe: a thin, tall bite of an edge sweeping up into a curled
			# toe and down into a long beard; glowing windows cut through the cheek; a curled
			# hook for a poll.
			_handle(kit, "darkwood", 0.92, 0.027, 0.02)
			for yy in [0.2, 0.5, 0.88]:
				kit.lathe("steel", [Vector2(0.03, yy - 0.02), Vector2(0.034, yy), Vector2(0.03, yy + 0.02)], 6)
			var crescent := [Vector2(0.05, 0.07), Vector2(-0.09, 0.06), Vector2(-0.18, 0.2), Vector2(-0.24, 0.32), Vector2(-0.33, 0.27), Vector2(-0.4, 0.13), Vector2(-0.425, 0.0),
				Vector2(-0.4, -0.15), Vector2(-0.33, -0.3), Vector2(-0.25, -0.36), Vector2(-0.19, -0.24), Vector2(-0.09, -0.06), Vector2(0.05, -0.07)]
			_head(kit, "mythril", crescent, y, 0.04, -0.42)
			_inlay(kit, "mythril_rune", [Vector2(-0.16, 0.04), Vector2(-0.22, 0.17), Vector2(-0.27, 0.12), Vector2(-0.2, 0.0)], y, 0.032)
			_inlay(kit, "mythril_rune", [Vector2(-0.16, -0.04), Vector2(-0.2, 0.0), Vector2(-0.27, -0.14), Vector2(-0.22, -0.19)], y, 0.032)
			_inlay(kit, "mythril_rune", [Vector2(-0.375, 0.12), Vector2(-0.398, 0.0), Vector2(-0.375, -0.14), Vector2(-0.366, 0.0)], y, 0.012)
			kit.loft("mythril_deep", DIAMOND, [{"y": 0.0, "w": 0.026, "t": 0.03}, {"y": 0.1, "w": 0.018, "t": 0.02, "z": -0.03}, {"y": 0.16, "w": 0.0, "t": 0.0, "z": -0.09}],
				Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y + 0.02, 0.05)))
			kit.lathe("gem_blue", [Vector2(0.001, -0.02), Vector2(0.024, 0.0), Vector2(0.001, 0.02)], 6, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, y, 0.0)))
		"ember":
			# A cruel bearded axe: the edge breaks into flame-shaped teeth, the beard hooks
			# far below the haft, a spike juts from the poll and magma glows in its cracks.
			_handle(kit, "darkwood", 0.86, 0.029, 0.03, "ember_red")
			for yy in [0.12, 0.42]:
				kit.lathe("ember_red", [Vector2(0.031, yy - 0.025), Vector2(0.036, yy), Vector2(0.031, yy + 0.025)], 6)
			var jag := [Vector2(0.06, 0.07), Vector2(-0.08, 0.075), Vector2(-0.2, 0.13), Vector2(-0.3, 0.16), Vector2(-0.355, 0.11), Vector2(-0.32, 0.075), Vector2(-0.39, 0.02),
				Vector2(-0.335, -0.03), Vector2(-0.41, -0.1), Vector2(-0.34, -0.15), Vector2(-0.36, -0.24), Vector2(-0.27, -0.33), Vector2(-0.2, -0.22), Vector2(-0.12, -0.08), Vector2(0.06, -0.07)]
			_head(kit, "ember", jag, y, 0.05, -0.4)
			_inlay(kit, "ember_glow", [Vector2(-0.07, 0.02), Vector2(-0.16, 0.06), Vector2(-0.24, 0.02), Vector2(-0.29, 0.06), Vector2(-0.3, 0.04), Vector2(-0.24, 0.0), Vector2(-0.16, 0.035), Vector2(-0.07, 0.0)], y, 0.04)
			_inlay(kit, "ember_glow", [Vector2(-0.12, -0.05), Vector2(-0.2, -0.12), Vector2(-0.26, -0.2), Vector2(-0.25, -0.22), Vector2(-0.19, -0.14), Vector2(-0.11, -0.07)], y, 0.04)
			kit.loft("ember", DIAMOND, [{"y": 0.0, "w": 0.04, "t": 0.045}, {"y": 0.12, "w": 0.024, "t": 0.026}, {"y": 0.24, "w": 0.0, "t": 0.0, "z": 0.03}],
				Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0.05)))
		"sunsteel":
			# A labrys: twin crescent blades either side of a sun disc, gold inlaid with light,
			# a spike finial above the head.
			_handle(kit, "wrap_white", 0.9, 0.027, 0.0, "gold")
			for yy in [-0.05, 0.25, 0.5]:
				kit.lathe("gold", [Vector2(0.03, yy - 0.02), Vector2(0.035, yy), Vector2(0.03, yy + 0.02)], 6)
			var wing := [Vector2(0.0, 0.07), Vector2(-0.12, 0.08), Vector2(-0.24, 0.2), Vector2(-0.31, 0.27), Vector2(-0.36, 0.15), Vector2(-0.385, 0.0), Vector2(-0.36, -0.15), Vector2(-0.31, -0.27), Vector2(-0.24, -0.2), Vector2(-0.12, -0.08), Vector2(0.0, -0.07)]
			var both := wing.duplicate()
			var back := _mirror_x(wing)
			back.remove_at(0); back.remove_at(back.size() - 1)
			both.append_array(back)
			_head(kit, "sunsteel", both, y, 0.045, -0.38)
			for side in [-1.0, 1.0]:
				_inlay(kit, "sun_glow", [Vector2(side * 0.3, 0.2), Vector2(side * 0.345, 0.12), Vector2(side * 0.362, 0.0), Vector2(side * 0.345, -0.12), Vector2(side * 0.3, -0.2), Vector2(side * 0.33, 0.0)], y, 0.016)
			var disc := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, y, 0))
			kit.lathe("gold", [Vector2(0.03, -0.055), Vector2(0.085, -0.05), Vector2(0.09, 0.0), Vector2(0.085, 0.05), Vector2(0.03, 0.055)], 12, disc)
			kit.lathe("gem_sun", [Vector2(0.001, -0.065), Vector2(0.045, -0.04), Vector2(0.05, 0.0), Vector2(0.045, 0.04), Vector2(0.001, 0.065)], 8, disc)
			kit.loft("gold", DIAMOND, [{"y": 0.0, "w": 0.03, "t": 0.03}, {"y": 0.16, "w": 0.0, "t": 0.0}], Transform3D(Basis.IDENTITY, Vector3(0, y + 0.08, 0)))

## A pick head: spikes run out from the eye along Z and bend down toward the hands.
static func _spike(kit: Kit, key: String, y: float, toward: float, length: float, base: float, droop: float, section := DIAMOND, tip := 0.0) -> void:
	var rows := []
	for i in 5:
		var f := float(i) / 4.0
		var w := lerpf(base, tip, f * f) if i < 4 else tip
		rows.append({"y": length * f, "w": w * 0.85, "t": w, "z": -droop * f * f * toward})
	kit.loft(key, section, rows, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 * toward), Vector3(0, y, -0.025 * toward)))

static func _pickaxe(kit: Kit, tier: String) -> void:
	var y := 0.64
	match tier:
		"stone":
			# The first miners' pick: a red-deer antler tine lashed onto a branch, the burr
			# left on behind.
			_handle(kit, "wood", 0.76, 0.03, 0.02)
			var rows := []
			for i in 7:
				var f := float(i) / 6.0
				rows.append({"y": 0.48 * f, "w": lerpf(0.04, 0.008, f), "t": lerpf(0.045, 0.01, f), "z": -0.17 * f * f, "x": 0.02 * sin(f * 5.0)})
			kit.loft("bone", HEX, rows, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, y, 0.0)))
			kit.lathe("bone", [Vector2(0.03, -0.03), Vector2(0.055, 0.0), Vector2(0.05, 0.04), Vector2(0.02, 0.06)], 7, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0.03)))
			_wrap(kit, "cord", y - 0.08, y + 0.06, 0.042, 4)
		"iron":
			# Pick-mattock: a point for breaking rock, a broad adze opposite for clearing it.
			_handle(kit, "wood", 0.76, 0.03, 0.02)
			_spike(kit, "iron", y, 1.0, 0.44, 0.04, 0.13)
			kit.loft("iron", HEX, [{"y": 0.0, "w": 0.034, "t": 0.04}, {"y": 0.2, "w": 0.044, "t": 0.022, "z": 0.03}, {"y": 0.32, "w": 0.06, "t": 0.006, "z": 0.07}],
				Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0.025)))
			kit.box("iron_dark", Vector3(0, y, 0), Vector3(0.075, 0.1, 0.1))
		"steel":
			# Railroad pick: two long matched points with a gentle droop, a square boss.
			_handle(kit, "darkwood", 0.76, 0.03, 0.0)
			_spike(kit, "steel", y, 1.0, 0.46, 0.045, 0.1, HEX)
			_spike(kit, "steel", y, -1.0, 0.46, 0.045, 0.1, HEX)
			kit.box("steel_dark", Vector3(0, y, 0), Vector3(0.08, 0.11, 0.11))
			_wrap(kit, "wrap_black", -0.2, 0.05, 0.033, 5)
		"mythril":
			# A slender double pick, longer and finer, crystal set in its boss and light running
			# along each point.
			_handle(kit, "darkwood", 0.78, 0.028, 0.02)
			_spike(kit, "mythril", y, 1.0, 0.5, 0.036, 0.16)
			_spike(kit, "mythril", y, -1.0, 0.42, 0.034, 0.14)
			_spike(kit, "mythril_rune", y + 0.001, 1.0, 0.44, 0.012, 0.15)
			kit.lathe("mythril_deep", [Vector2(0.04, -0.06), Vector2(0.055, -0.03), Vector2(0.055, 0.03), Vector2(0.04, 0.06)], 8, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)))
			kit.lathe("gem_blue", [Vector2(0.001, -0.03), Vector2(0.028, 0.0), Vector2(0.001, 0.03)], 6, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, y, 0)))
			_wrap(kit, "wrap_blue", -0.2, 0.05, 0.031, 5)
		"ember":
			# A miner's poll pick: one brutal point, glowing along its underside, and a hammer
			# poll behind for breaking stone.
			_handle(kit, "darkwood", 0.76, 0.031, 0.025, "ember_red")
			_spike(kit, "ember", y, 1.0, 0.46, 0.055, 0.12, HEX)
			_spike(kit, "ember_glow", y - 0.012, 1.0, 0.4, 0.03, 0.12)
			kit.box("ember", Vector3(0, y, 0.09), Vector3(0.09, 0.1, 0.14))
			kit.box("ember_glow", Vector3(0, y, 0.162), Vector3(0.075, 0.085, 0.006))
			kit.box("ember_red", Vector3(0, y, 0), Vector3(0.08, 0.13, 0.08))
		"sunsteel":
			# A crescent double pick round a sun disc, inlaid with light.
			_handle(kit, "wrap_white", 0.78, 0.028, 0.0, "gold")
			_spike(kit, "sunsteel", y, 1.0, 0.46, 0.042, 0.18)
			_spike(kit, "sunsteel", y, -1.0, 0.46, 0.042, 0.18)
			_spike(kit, "sun_glow", y + 0.002, 1.0, 0.4, 0.014, 0.17)
			_spike(kit, "sun_glow", y + 0.002, -1.0, 0.4, 0.014, 0.17)
			var disc := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, y, 0))
			kit.lathe("gold", [Vector2(0.03, -0.05), Vector2(0.075, -0.045), Vector2(0.08, 0.0), Vector2(0.075, 0.045), Vector2(0.03, 0.05)], 12, disc)
			kit.lathe("gem_sun", [Vector2(0.001, -0.06), Vector2(0.04, -0.035), Vector2(0.045, 0.0), Vector2(0.04, 0.035), Vector2(0.001, 0.06)], 8, disc)

## One-handed lances, built at full length (about twice a sword). A long conical point
## dominates; a vamplate (the cone-shaped hand guard of a jousting lance) covers the fist,
## and a counterweighted butt sits behind the hand.
static func _lance(kit: Kit, tier: String) -> void:
	if tier == "sunsteel":
		_sunsteel_lance(kit)
		return
	# Butt: a pear-shaped counterweight with a short spike.
	kit.lathe("steel_dark", [Vector2(0.001, -0.72), Vector2(0.024, -0.66), Vector2(0.046, -0.6), Vector2(0.042, -0.55), Vector2(0.03, -0.52)], 8)
	kit.lathe("brass", [Vector2(0.034, -0.53), Vector2(0.04, -0.51), Vector2(0.034, -0.49)], 8)
	_grip(kit, "leather", -0.49, -0.04, 0.034, 5, "steel_dark")
	# Vamplate: a steel funnel, wide toward the hand, with a rolled brass rim and rivets.
	kit.lathe("steel", [Vector2(0.04, -0.04), Vector2(0.2, -0.005), Vector2(0.205, 0.02), Vector2(0.17, 0.06), Vector2(0.11, 0.17), Vector2(0.078, 0.27)], 12)
	kit.lathe("brass", [Vector2(0.198, -0.02), Vector2(0.214, 0.005), Vector2(0.198, 0.03)], 12)
	for i in 8:
		var a := TAU * float(i) / 8.0 + 0.2
		kit.box("brass", Vector3(cos(a) * 0.152, 0.085, sin(a) * 0.152), Vector3(0.018, 0.018, 0.018), Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.6))
	kit.lathe("steel_dark", [Vector2(0.06, 0.1), Vector2(0.055, 0.3)], 8)
	# The point: a long dark storm-grey cone with spiral flutes and brass bands.
	var profile := [Vector2(0.086, 0.27), Vector2(0.081, 0.4), Vector2(0.069, 0.75), Vector2(0.053, 1.15), Vector2(0.035, 1.55), Vector2(0.017, 1.9), Vector2(0.001, 2.12)]
	kit.lathe("steel_dark", profile, 8)
	kit.lathe("brass", [Vector2(0.088, 0.28), Vector2(0.093, 0.31), Vector2(0.093, 0.35), Vector2(0.087, 0.38)], 8)
	kit.lathe("brass", [Vector2(0.064, 0.86), Vector2(0.067, 0.88), Vector2(0.063, 0.9)], 8)
	for i in 4:
		var strip := []
		for j in 14:
			var f := float(j) / 13.0
			var y := lerpf(0.4, 1.96, f)
			var r: float = _profile_radius(profile, y) + 0.001
			var a := float(i) * TAU / 4.0 + f * 3.4
			var w := 0.009 * (1.0 - f * 0.65)
			strip.append({"y": y, "w": w, "t": w, "x": cos(a) * r, "z": sin(a) * r})
		kit.loft("iron_dark", DIAMOND, strip)

static func _profile_radius(profile: Array, y: float) -> float:
	for i in range(profile.size() - 1):
		var a: Vector2 = profile[i]; var b: Vector2 = profile[i + 1]
		if y >= a.y and y <= b.y: return lerpf(a.x, b.x, (y - a.y) / maxf(0.0001, b.y - a.y))
	return 0.0

## Sunsteel: a slender rear shaft ending in a gilded finial, a white-wrapped grip, a faceted
## white-and-gold crown of a vamplate with swept-back points and sun emblems. The point
## itself is four separate petals (see SUNSTEEL_POINT) so the special can split it open.
static func _sunsteel_lance(kit: Kit) -> void:
	kit.lathe("gold", [Vector2(0.001, -0.84), Vector2(0.018, -0.79), Vector2(0.03, -0.74), Vector2(0.016, -0.71), Vector2(0.026, -0.68), Vector2(0.014, -0.65)], 8)
	for y in [-0.6, -0.52]:
		kit.lathe("gold", [Vector2(0.02, y), Vector2(0.027, y + 0.014), Vector2(0.02, y + 0.028)], 8)
	kit.lathe("steel_dark", [Vector2(0.019, -0.66), Vector2(0.022, -0.3)], 8)
	_grip(kit, "wrap_white", -0.3, 0.05, 0.03, 4, "gold")
	kit.lathe("gold", [Vector2(0.028, 0.04), Vector2(0.044, 0.06), Vector2(0.038, 0.085)], 8)
	# The crown: a faceted six-sided bulb, white with gold seams.
	kit.lathe("dawn", [Vector2(0.036, 0.07), Vector2(0.1, 0.11), Vector2(0.158, 0.2), Vector2(0.172, 0.29), Vector2(0.142, 0.4), Vector2(0.104, 0.48)], 6)
	kit.lathe("gold", [Vector2(0.171, 0.27), Vector2(0.176, 0.29), Vector2(0.17, 0.31)], 6)
	kit.lathe("gold", [Vector2(0.1, 0.1), Vector2(0.105, 0.11), Vector2(0.1, 0.12)], 6)
	kit.lathe("gold", [Vector2(0.104, 0.47), Vector2(0.122, 0.49), Vector2(0.116, 0.51)], 8)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP).normalized()
		if i % 2 == 0:
			# Swept-back crown points flaring out over the hand, edged in gold.
			kit.loft("dawn", DIAMOND, [{"y": 0.0, "w": 0.07, "t": 0.032}, {"y": 0.2, "w": 0.04, "t": 0.018}, {"y": 0.4, "w": 0.0, "t": 0.0}],
				Transform3D(Basis(side, -PI * 0.74), out * 0.145 + Vector3(0, 0.22, 0)))
			kit.loft("gold", DIAMOND, [{"y": 0.0, "w": 0.018, "t": 0.038}, {"y": 0.27, "w": 0.0, "t": 0.0}],
				Transform3D(Basis(side, -PI * 0.74), out * 0.15 + Vector3(0, 0.22, 0)))
		else:
			# A sun emblem on each of the other faces: a gold disc, rays and a bright gem.
			var face := out * 0.163 + Vector3(0, 0.3, 0)
			kit.lathe("gold", [Vector2(0.001, -0.005), Vector2(0.028, 0.0), Vector2(0.001, 0.005)], 10, Transform3D(Basis(side, PI * 0.5), face))
			for r in 8:
				var ray := TAU * float(r) / 8.0
				var dir: Vector3 = (Vector3.UP * cos(ray) + side * sin(ray))
				kit.box("gold", face + dir * 0.04 + out * 0.002, Vector3(0.008, 0.03 if r % 2 == 0 else 0.018, 0.005), Basis(out, ray) * Basis(Vector3.UP, -a + PI * 0.5))
			kit.lathe("gem_sun", [Vector2(0.001, -0.008), Vector2(0.011, 0.0), Vector2(0.001, 0.01)], 6, Transform3D(Basis(side, PI * 0.5), face + out * 0.006))

## The sunsteel point: (radius, height above the crown) stations, and where it seats.
const SUNSTEEL_POINT := [Vector2(0.112, 0.0), Vector2(0.1, 0.22), Vector2(0.079, 0.58), Vector2(0.054, 0.98), Vector2(0.031, 1.32), Vector2(0.012, 1.56), Vector2(0.0, 1.67)]
const SUNSTEEL_POINT_BASE := 0.49

## One quarter of the sunsteel point: two outer facets, glowing inner faces (seen only when
## the point splits open) and a gold inlay running down its leading seam.
static func _petal_mesh(k: int) -> ArrayMesh:
	var key := "sunsteel_petal_%d" % k
	if _meshes.has(key): return _meshes[key]
	var kit := Kit.new()
	var a0 := TAU * float(k) / 4.0
	var a1 := a0 + TAU / 4.0
	var am := (a0 + a1) * 0.5
	var pts: Array = SUNSTEEL_POINT
	var ring := func(r: float, y: float, a: float) -> Vector3: return Vector3(cos(a) * r, y, sin(a) * r)
	var n0 := Vector3(sin(a0), 0, -cos(a0)); var n1 := Vector3(-sin(a1), 0, cos(a1))
	for i in range(pts.size() - 1):
		var r0: float = pts[i].x; var y0: float = pts[i].y; var r1: float = pts[i + 1].x; var y1: float = pts[i + 1].y
		for pair in [[a0, am], [am, a1]]:
			var p0: Vector3 = ring.call(r0, y0, pair[0]); var p1: Vector3 = ring.call(r0, y0, pair[1])
			var q1: Vector3 = ring.call(r1, y1, pair[1]); var q0: Vector3 = ring.call(r1, y1, pair[0])
			var mid: float = (float(pair[0]) + float(pair[1])) * 0.5
			kit.face4("dawn", p0, p1, q1, q0, -Vector3(cos(mid), 0.15, sin(mid)))
		kit.face4("sun_glow", Vector3(0, y0, 0), ring.call(r0, y0, a0), ring.call(r1, y1, a0), Vector3(0, y1, 0), -n0)
		kit.face4("sun_glow", Vector3(0, y0, 0), ring.call(r0, y0, a1), ring.call(r1, y1, a1), Vector3(0, y1, 0), -n1)
	kit.face("dawn", Vector3.ZERO, ring.call(pts[0].x, 0.0, a0), ring.call(pts[0].x, 0.0, am), Vector3.UP)
	kit.face("dawn", Vector3.ZERO, ring.call(pts[0].x, 0.0, am), ring.call(pts[0].x, 0.0, a1), Vector3.UP)
	var strip := []
	for j in 10:
		var f := float(j) / 9.0
		var y := lerpf(0.06, 1.3, f)
		var r: float = _profile_radius_xy(pts, y) + 0.002
		var w := 0.011 * (1.0 - f * 0.7)
		strip.append({"y": y, "w": w, "t": w, "x": cos(a0 + 0.05) * r, "z": sin(a0 + 0.05) * r})
	kit.loft("gold_inlay", DIAMOND, strip)
	_meshes[key] = kit.mesh()
	return _meshes[key]

static func _profile_radius_xy(pts: Array, y: float) -> float:
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
		if y >= a.y and y <= b.y: return lerpf(a.x, b.x, (y - a.y) / maxf(0.0001, b.y - a.y))
	return 0.0

## The sunsteel point as live parts: LanceHead (seated on the crown) > Spin > Petal0..3 and
## a glowing Core spike inside, so the Solar Railgun special can spin it up and split it.
static func _sunsteel_head(parent: Node3D) -> void:
	var head := Node3D.new(); head.name = "LanceHead"; head.position.y = SUNSTEEL_POINT_BASE
	parent.add_child(head)
	var spin := Node3D.new(); spin.name = "Spin"; head.add_child(spin)
	for k in 4:
		var petal := MeshInstance3D.new(); petal.name = "Petal%d" % k; petal.mesh = _petal_mesh(k)
		spin.add_child(petal)
	var core_kit := Kit.new()
	core_kit.lathe("sun_glow", [Vector2(0.05, 0.02), Vector2(0.038, 0.5), Vector2(0.02, 1.1), Vector2(0.001, 1.5)], 6)
	var core := MeshInstance3D.new(); core.name = "Core"; core.mesh = core_kit.mesh()
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spin.add_child(core)

static func _halberd(kit: Kit, tier: String) -> void:
	var k := _tier_keys(tier)
	_haft(kit, "darkwood", -1.0, 1.7, 0.034, 0.03, 6)
	kit.lathe(k.trim, [Vector2(0.038, -1.06), Vector2(0.04, -0.98)], 6)
	_wrap(kit, "leather", -0.26, 0.1, 0.036, 6)
	var y := 1.52
	# Axe blade forward (-Z), a hooked back spike (+Z), a top spike, langets.
	var outline := [Vector2(0.04, 0.13), Vector2(-0.18, 0.15), Vector2(-0.46, 0.28), Vector2(-0.52, 0.07), Vector2(-0.5, -0.17), Vector2(-0.4, -0.25), Vector2(-0.18, -0.1), Vector2(0.04, -0.1)]
	var thick := []
	for p in outline: thick.append(lerpf(0.05, 0.007, smoothstep(-0.12, -0.48, p.x)))
	kit.plate("steel", outline, thick, Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3(0, y, 0))
	kit.loft("steel", DIAMOND, [{"y": 0.0, "w": 0.04, "t": 0.04}, {"y": 0.16, "w": 0.024, "t": 0.026, "z": 0.05}, {"y": 0.28, "w": 0.0, "t": 0.0, "z": 0.15}],
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y - 0.02, 0.04)))
	kit.loft("steel", DIAMOND, [{"y": 0.0, "w": 0.05, "t": 0.03}, {"y": 0.26, "w": 0.036, "t": 0.022}, {"y": 0.46, "w": 0.0, "t": 0.0}], Transform3D(Basis.IDENTITY, Vector3(0, y + 0.12, 0)))
	kit.box(k.trim, Vector3(0, y, 0), Vector3(0.075, 0.2, 0.075))
	for side in [-1.0, 1.0]:
		kit.box(k.trim, Vector3(side * 0.033, y - 0.24, 0), Vector3(0.008, 0.3, 0.022))

static func _mace(kit: Kit, tier: String) -> void:
	var k := _tier_keys(tier)
	_pommel(kit, k.trim, -0.26, 0.04, "cap")
	_grip(kit, k.grip, -0.24, 0.08, 0.03, 5, k.wrap)
	kit.lathe("steel_dark", [Vector2(0.03, 0.08), Vector2(0.026, 0.55), Vector2(0.032, 0.6)], 6)
	kit.box(k.trim, Vector3(0, 0.1, 0), Vector3(0.07, 0.03, 0.07))
	# Six flanges round a central core, then a top knob.
	kit.lathe("steel", [Vector2(0.035, 0.58), Vector2(0.05, 0.62), Vector2(0.05, 0.8), Vector2(0.03, 0.84)], 6)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		kit.plate("steel", [Vector2(0.0, 0.6), Vector2(0.11, 0.66), Vector2(0.12, 0.76), Vector2(0.0, 0.84)], [0.012, 0.006, 0.006, 0.012],
			out, Vector3.UP, out.cross(Vector3.UP).normalized(), out * 0.035)
	kit.lathe(k.trim, [Vector2(0.03, 0.84), Vector2(0.038, 0.88), Vector2(0.001, 0.93)], 6)

static func _spear(kit: Kit, tier: String) -> void:
	var k := _tier_keys(tier)
	_haft(kit, "darkwood", -1.0, 1.55, 0.03, 0.026, 6)
	kit.lathe(k.trim, [Vector2(0.032, -1.06), Vector2(0.034, -0.98)], 6)
	_grip(kit, k.grip, -0.2, 0.2, 0.033, 5, k.wrap)
	# Socket and a long leaf blade with a midrib.
	kit.lathe(k.fit, [Vector2(0.03, 1.48), Vector2(0.036, 1.55), Vector2(0.03, 1.68)], 6)
	_blade(kit, k.blade, DIAMOND, 1.66, 0.58, 0.07, 0.024, func(f): return (0.5 + 0.9 * sin(minf(1.0, f * 1.4) * PI * 0.6)) * (1.0 if f < 0.55 else smoothstep(1.0, 0.55, f)), 9)
	if k.glow != "":
		_blade(kit, k.glow, DIAMOND, 1.7, 0.48, 0.009, 0.025, func(f): return 1.0 - f * 0.6, 4)
	# Mythril ribbons tied below the blade.
	if tier == "mythril":
		for side in [-1.0, 1.0]:
			kit.plate("wrap_blue", [Vector2(0, 0), Vector2(0.03, -0.02), Vector2(0.06 * side, -0.24), Vector2(0.03 * side, -0.25)], [0.004], Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(0, 1.48, 0))

static func _dagger(kit: Kit, tier: String) -> void:
	var k := _tier_keys(tier)
	_blade(kit, k.blade, FULLERED, 0.06, 0.4, 0.04, 0.014, func(f): return (1.0 - 0.3 * f + 0.06 * sin(f * PI)) * (1.0 if f < 0.7 else smoothstep(1.0, 0.7, f)), 8, 0.03)
	if k.glow != "":
		_blade(kit, k.glow, DIAMOND, 0.09, 0.28, 0.006, 0.015, func(f): return 1.0 - f * 0.6, 3, 0.02)
	_cross(kit, k.fit, 0.045, 0.07, 0.018, 0.02, 0.025)
	_grip(kit, k.grip, -0.13, 0.03, 0.022, 3, k.wrap)
	_pommel(kit, k.trim if tier != "mythril" else "mythril_deep", -0.155, 0.028, "pear")

static func _rapier(kit: Kit, tier: String) -> void:
	var k := _tier_keys(tier)
	# Long, narrow, stiff blade for thrusting, then a swept hilt: quillons, a knuckle bow and
	# side rings to guard the hand.
	_blade(kit, k.blade, DIAMOND, 0.1, 1.42, 0.03, 0.014, func(f): return (1.0 - 0.55 * f) * (1.0 if f < 0.9 else smoothstep(1.0, 0.9, f)), 10)
	if k.glow != "":
		_blade(kit, k.glow, DIAMOND, 0.12, 1.1, 0.005, 0.0148, func(f): return 1.0 - f * 0.7, 4)
	kit.lathe(k.fit, [Vector2(0.028, 0.04), Vector2(0.032, 0.07), Vector2(0.024, 0.11)], 6)
	_cross(kit, k.fit, 0.07, 0.15, 0.014, 0.016, 0.05)
	for i in 9:
		var a := lerpf(-0.15, PI + 0.1, float(i) / 8.0)
		var a2 := lerpf(-0.15, PI + 0.1, float(i + 1) / 8.0)
		var p1 := Vector3(sin(a) * 0.085, 0.08 - (1.0 - cos(a)) * 0.125, 0)
		var p2 := Vector3(sin(a2) * 0.085, 0.08 - (1.0 - cos(a2)) * 0.125, 0)
		var mid := (p1 + p2) * 0.5
		var dir := (p2 - p1)
		if dir.length() < 0.001: continue
		kit.box(k.fit, mid, Vector3(0.014, dir.length() + 0.006, 0.014), Basis(Quaternion(Vector3.UP, dir.normalized())))
	for side in [-1.0, 1.0]:
		kit.lathe(k.fit, [Vector2(0.04, -0.006), Vector2(0.046, 0.0), Vector2(0.04, 0.006)], 8, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.11, side * 0.045)))
	_grip(kit, k.grip, -0.16, 0.04, 0.024, 6, "steel")
	_pommel(kit, k.trim if tier != "mythril" else "mythril_deep", -0.2, 0.034, "pear")

static func _katana(kit: Kit, tier: String) -> void:
	# Curved single-edged blade (sori), a habaki collar, a round tsuba and a long tsuka with
	# diamond wrap.
	var curve := 0.07
	var rows := []
	for i in 13:
		var f := float(i) / 12.0
		var w := 0.036 * (1.0 - 0.25 * f) * (1.0 if f < 0.9 else smoothstep(1.0, 0.9, f) * 0.9)
		rows.append({"y": 0.1 + 1.2 * f, "w": w, "t": 0.016 * lerpf(1.0, 0.45, f) * (1.0 if f < 0.999 else 0.0), "x": curve * f * f - 0.004})
	kit.loft("ember", KATANA, rows)
	var hamon := []
	for i in 13:
		var f := float(i) / 12.0
		hamon.append({"y": 0.1 + 1.2 * f, "w": 0.012 * (1.0 if f < 0.92 else smoothstep(1.0, 0.92, f)), "t": 0.0125 * lerpf(1.0, 0.5, f) * (1.0 if f < 0.999 else 0.0), "x": curve * f * f + 0.026 * (1.0 - f * 0.25) + 0.004 * sin(f * 40.0)})
	kit.loft("ember_glow", DIAMOND, hamon)
	kit.box("gold", Vector3(0, 0.085, 0), Vector3(0.075, 0.04, 0.036))
	var tsuba := Transform3D(Basis.IDENTITY, Vector3(0, 0.055, 0))
	kit.lathe("wrap_black", [Vector2(0.03, -0.012), Vector2(0.095, -0.01), Vector2(0.095, 0.01), Vector2(0.03, 0.012)], 10, tsuba)
	_grip(kit, "wrap_black", -0.38, 0.03, 0.027)
	for i in 6:
		var y := lerpf(-0.35, 0.0, (float(i) + 0.5) / 6.0)
		kit.box("wrap_red", Vector3(0, y, 0), Vector3(0.062, 0.03, 0.058), Basis(Vector3.UP, PI * 0.25))
	_pommel(kit, "gold", -0.4, 0.03, "cap")

static func _warhammer(kit: Kit, tier: String) -> void:
	# Two-handed: a long haft with langets, a heavy square face (-Z) and a back spike (+Z).
	_haft(kit, "darkwood", -0.62, 1.28, 0.036, 0.034, 6)
	kit.lathe("ember_red", [Vector2(0.042, -0.68), Vector2(0.044, -0.6)], 6)
	_wrap(kit, "wrap_black", -0.55, -0.15, 0.038, 7)
	_wrap(kit, "wrap_black", 0.05, 0.4, 0.038, 6)
	var y := 1.12
	kit.box("ember", Vector3(0, y, -0.15), Vector3(0.26, 0.3, 0.3))
	kit.box("ember", Vector3(0, y, -0.34), Vector3(0.31, 0.34, 0.08))
	kit.box("ember_red", Vector3(0, y, -0.15), Vector3(0.27, 0.06, 0.24))
	kit.box("ember_glow", Vector3(0, y, -0.383), Vector3(0.25, 0.28, 0.006))
	for side in [-1.0, 1.0]:
		kit.box("ember_glow", Vector3(side * 0.132, y + 0.06, -0.16), Vector3(0.006, 0.05, 0.22))
		kit.box("ember_glow", Vector3(side * 0.132, y - 0.07, -0.13), Vector3(0.006, 0.04, 0.16))
	kit.loft("ember", DIAMOND, [{"y": 0.0, "w": 0.1, "t": 0.1}, {"y": 0.2, "w": 0.05, "t": 0.05, "z": 0.04}, {"y": 0.36, "w": 0.0, "t": 0.0, "z": 0.12}],
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0.0)))
	kit.loft("ember", DIAMOND, [{"y": 0.0, "w": 0.06, "t": 0.06}, {"y": 0.22, "w": 0.0, "t": 0.0}], Transform3D(Basis.IDENTITY, Vector3(0, y + 0.15, -0.08)))
	for side in [-1.0, 1.0]:
		kit.box("ember_red", Vector3(side * 0.039, y - 0.3, 0), Vector3(0.009, 0.36, 0.024))

static func _staff(kit: Kit, tier: String) -> void:
	# A gnarled staff bound in ember-metal bands; at the top, a claw cage holds a fire crystal.
	var rows := []
	for i in 9:
		var f := float(i) / 8.0
		rows.append({"y": lerpf(-1.1, 1.22, f), "w": lerpf(0.03, 0.04, f) * (1.0 + 0.12 * sin(f * 17.0)), "t": lerpf(0.03, 0.04, f) * (1.0 + 0.12 * cos(f * 13.0)), "x": 0.02 * sin(f * 6.0), "z": 0.02 * cos(f * 5.0)})
	kit.loft("darkwood", HEX, rows)
	for y in [-0.9, 0.18, 0.95, 1.18]:
		kit.lathe("ember_red", [Vector2(0.045, y - 0.025), Vector2(0.05, y), Vector2(0.045, y + 0.025)], 6, Transform3D(Basis.IDENTITY, Vector3(0.02 * sin((y + 1.1) / 2.32 * 6.0), 0, 0)))
	_wrap(kit, "wrap_red", -0.15, 0.15, 0.042, 5)
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.4
		var out := Vector3(cos(a), 0, sin(a))
		kit.loft("ember", DIAMOND, [{"y": 0.0, "w": 0.018, "t": 0.018}, {"y": 0.14, "w": 0.014, "t": 0.014, "x": 0.06}, {"y": 0.3, "w": 0.0, "t": 0.0, "x": 0.0}],
			Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.0), Vector3(0, 1.2, 0) + out * 0.03))
	kit.lathe("gem_fire", [Vector2(0.001, 1.27), Vector2(0.085, 1.37), Vector2(0.065, 1.48), Vector2(0.001, 1.58)], 6)

static func _orb(kit: Kit, tier: String) -> void:
	# Held above the open palm: a glowing core inside a sunsteel-glass sphere (rings are
	# added as spinning nodes by build()).
	kit.lathe("orb_core", [Vector2(0.001, -0.07), Vector2(0.05, -0.05), Vector2(0.07, 0.0), Vector2(0.05, 0.05), Vector2(0.001, 0.07)], 8, Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)))
	kit.lathe("orb_glass", [Vector2(0.001, -0.14), Vector2(0.07, -0.12), Vector2(0.12, -0.07), Vector2(0.14, 0.0), Vector2(0.12, 0.07), Vector2(0.07, 0.12), Vector2(0.001, 0.14)], 12, Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)))

static func _makeshift(kit: Kit) -> void:
	# A branch with a stone tied on diagonally.
	var rows := []
	for i in 6:
		var f := float(i) / 5.0
		rows.append({"y": lerpf(-0.26, 0.8, f), "w": 0.03 + 0.004 * sin(f * 9.0), "t": 0.03, "x": 0.015 * sin(f * 4.0)})
	kit.loft("wood", HEX, rows)
	kit.plate("stone", [Vector2(0.03, 0.06), Vector2(-0.15, 0.09), Vector2(-0.3, 0.02), Vector2(-0.27, -0.1), Vector2(-0.1, -0.08), Vector2(0.03, -0.05)], [0.055, 0.04, 0.012, 0.016, 0.045, 0.055],
		Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3(0, 0.62, 0))
	_wrap(kit, "cord", 0.52, 0.72, 0.038, 4)

# ---------------------------------------------------------------- building

static func mesh(id: String) -> ArrayMesh:
	if _meshes.has(id): return _meshes[id]
	var g: Dictionary = Arsenal.gear(id)
	if g.is_empty(): return null
	var kit := Kit.new()
	var tier: String = g.tier
	if id == "makeshift_axe": _makeshift(kit)
	elif g.has("look"): _legacy_blade(kit, g.look)
	else:
		match str(g["class"]):
			"sword": _sword(kit, tier)
			"axe": _axe(kit, tier)
			"pickaxe": _pickaxe(kit, tier)
			"lance": _lance(kit, tier)
			"halberd": _halberd(kit, tier)
			"mace": _mace(kit, tier)
			"spear": _spear(kit, tier)
			"daggers": _dagger(kit, tier)
			"rapier": _rapier(kit, tier)
			"katana": _katana(kit, tier)
			"warhammer": _warhammer(kit, tier)
			"staff": _staff(kit, tier)
			"orb": _orb(kit, tier)
	_meshes[id] = kit.mesh()
	return _meshes[id]

## Fill `parent` with the model for `id` (in the hand frame). Returns false if unknown.
static func build(parent: Node3D, id: String) -> bool:
	var m := mesh(id)
	if m == null: return false
	var node := MeshInstance3D.new(); node.name = "Model"; node.mesh = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	var g: Dictionary = Arsenal.gear(id)
	if id == "sunsteel_lance": _sunsteel_head(parent)
	if g.get("element", "") == "fire" and str(g["class"]) in ["sword", "katana"]:
		_flames(parent, 0.12, 1.26 if g["class"] == "katana" else 1.12, g["class"] == "katana")
	if str(g["class"]) == "staff": _flames(parent, 1.32, 1.62, false, 0.09)
	if str(g["class"]) == "orb": _orb_rings(parent)
	parent.set_meta("weapon_model", id)
	return true

## Animated flames along a blade: crossed quads with a scrolling flame shader.
static func _flames(parent: Node3D, y0: float, y1: float, curved: bool, width := 0.11) -> void:
	var holder := Node3D.new(); holder.name = "Flames"; parent.add_child(holder)
	var m := ShaderMaterial.new(); m.shader = FLAME_SHADER
	m.set_shader_parameter("hollow", 0.6)
	m.set_shader_parameter("strength", 1.0)
	var quad := QuadMesh.new(); quad.size = Vector2(width * 2.3, y1 - y0 + 0.2)
	quad.center_offset = Vector3(0, (y1 + y0) * 0.5, 0)
	for k in 2:
		var q := MeshInstance3D.new(); q.mesh = quad; q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.rotation.y = PI * float(k) / 2.0
		if curved: q.position.x = 0.03
		holder.add_child(q)
	var light := OmniLight3D.new(); light.light_color = Color("#ff8a3a"); light.light_energy = 0.9; light.omni_range = 1.4
	light.position = Vector3(0, (y0 + y1) * 0.5, 0); light.shadow_enabled = false
	holder.add_child(light)

static func _orb_rings(parent: Node3D) -> void:
	var spin := Node3D.new(); spin.name = "OrbRings"; spin.position = Vector3(0, 0.3, 0)
	spin.set_script(load("res://scripts/spin_node.gd"))
	parent.add_child(spin)
	for i in 3:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new(); torus.inner_radius = 0.17 + i * 0.025; torus.outer_radius = 0.183 + i * 0.025; torus.rings = 24; torus.ring_segments = 4
		ring.mesh = torus; ring.material_override = material("gold" if i != 1 else "sun_glow")
		ring.rotation = Vector3(0.6 * i + 0.3, 0.9 * i, 0.4 * i)
		spin.add_child(ring)
	var light := OmniLight3D.new(); light.light_color = Color("#ffe9a0"); light.light_energy = 1.0; light.omni_range = 1.6; light.shadow_enabled = false
	spin.add_child(light)
