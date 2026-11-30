extends "res://tools/sculpt_wildlife.gd"
## The regional wildlife, re-sculpted from the real animals each is based on, with a fantasy
## layer that fits its region. Mosswake Valley grows moss and glowing spores; S'morewood is
## a confection forest of caramel, cocoa, graham, marshmallow, soda fizz and spun sugar.


func build(variant: String) -> Node3D:
	root = Node3D.new()
	material.uv1_scale = Vector3.ONE * (4.0 if variant in ["craghorn_goat", "mallow_sheep"] else 7.0)
	match variant:
		"craghorn_goat": return _craghorn_goat()
		"riverglass_kingfisher": return _riverglass_kingfisher()
		"caramel_dormouse": return _caramel_dormouse()
		"cocoa_chipmunk": return _cocoa_chipmunk()
		"fizz_frog": return _fizz_frog()
		"graham_tortoise": return _graham_tortoise()
		"mallow_sheep": return _mallow_sheep()
		"sugarwing_bee": return _sugarwing_bee()
	return null


# ------------------------------------------------------------------ shared

## A see-through, glassy material (spun sugar, river glass, soda bubbles).
func glass_mat(tint: Color, alpha := 0.45, glow_energy := 0.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(tint, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.08; m.metallic_specular = 0.9
	m.emission_enabled = true; m.emission = tint; m.emission_energy_multiplier = glow_energy
	return m


## A bird's spread wing on a joint at the shoulder, scaled by k: arm bones, primaries fanning
## from the hand, secondaries along the forearm and a row of coverts.
func bird_wing(side: float, sh: Vector3, k: float, flight: Callable, covert: Callable, arm: Callable, glass: Material = null, glass_paint := Callable()) -> Node3D:
	var w := joint(root, "LeftWing" if side < 0 else "RightWing", sh)
	var s := Sculpt.new(); var fp := s.add_painter(flight); var cp := s.add_painter(covert)
	var wrist := sh + Vector3(0.16 * side, 0.01, 0.0) * k
	var hand := sh + Vector3(0.22 * side, 0.0, 0.02) * k
	s.tube([sh, sh + Vector3(0.08 * side, 0.012, 0.025) * k, wrist, hand], [0.014 * k, 0.012 * k, 0.009 * k, 0.006 * k], s.add_painter(arm), {"sides": 6, "per": 2, "flat": 0.5, "side": Vector3.UP})
	var gs := Sculpt.new(); var gp := gs.add_painter(glass_paint) if glass_paint.is_valid() else 0
	for i in range(7):
		var t := float(i) / 6.0
		var base := wrist.lerp(hand, t)
		var dir := Vector3(side * (1.0 - t * 0.6), 0, 0.2 + t * 0.9)
		var length := (0.14 - absf(t - 0.3) * 0.04) * k
		feather(s, fp, base, dir, length, 0.022 * k, Vector3.UP, -0.03)
		if glass != null: feather(gs, gp, base + dir.normalized() * length * 0.55 - Vector3(0, 0.002, 0), dir, length * 0.7, 0.02 * k, Vector3.UP, -0.03)
	for i in range(6):
		var t := float(i) / 5.0
		feather(s, fp, sh.lerp(wrist, 0.15 + t * 0.85), Vector3(side * 0.1, 0, 1.0), 0.1 * k, 0.026 * k, Vector3.UP, -0.03)
	for i in range(7):
		var t := float(i) / 6.0
		feather(s, cp, sh.lerp(hand, 0.05 + t * 0.85) + Vector3(0, 0.006, -0.005) * k, Vector3(side * (0.2 + t * 0.3), 0, 1.0), 0.06 * k, 0.026 * k, Vector3.UP, -0.02)
	part(w, "Wing", s, feather_mat)
	if glass != null: part(w, "GlassTips", gs, glass)
	return w


static func gloss_coat(base: Color, dark: Color, light: Color) -> Callable:
	return func (p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
		var c := base.lerp(dark, clampf(n.y * 0.5 + Sculpt.fbm(p * 12.0) * 0.4, 0.0, 1.0))
		return c.lerp(light, smoothstep(-0.3, -0.8, n.y))


# ------------------------------------------------------------------ Mosswake Valley

## Craghorn Goat, from the Alpine ibex: a stocky wild goat with a dark beard and huge,
## ridged horns sweeping back in a scimitar arc. Moss grows in the ridges of its horns, with
## a few glowing spore-lights, and a lichen beard hangs below its own.
static func ibex_coat(p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
	var c := Color("#8c7b64").lerp(Color("#6a5a48"), clampf(n.y * 0.5 + Sculpt.fbm(Vector3(p.x * 9.0, p.y * 9.0, p.z * 3.0)) * 0.5, 0.0, 1.0))
	c = c.lerp(Color("#ddd2bc"), smoothstep(-0.35, -0.8, n.y) * smoothstep(0.75, 0.6, p.y))
	# Dark stripe down the front of each leg and along the flank line.
	c = c.lerp(Color("#3e3226"), smoothstep(0.5, 0.35, p.y) * smoothstep(0.1, -0.5, n.z) * 0.8)
	c = c.lerp(Color("#4a3c2e"), smoothstep(0.04, 0.0, absf(p.y - 0.66 + p.z * 0.05)) * smoothstep(0.1, 0.5, absf(n.x)) * 0.6)
	return c


static func horn_paint(p: Vector3, n: Vector3, v: float, _w: float) -> Color:
	var c := Color("#5e5240").lerp(Color("#a08c6a"), clampf(v * 0.8 + Sculpt.noise(p * 30.0) * 0.2, 0.0, 1.0))
	var grow := smoothstep(0.35, 0.75, n.y + Sculpt.fbm(p * 14.0) * 0.5) * smoothstep(0.9, 0.4, v)
	return c.lerp(moss_color(p), grow * 0.9)


func _craghorn_goat() -> Node3D:
	var coat := Callable(self, "ibex_coat")
	var body := Sculpt.new(); var bp := body.add_painter(coat)
	body.tube([Vector3(0, 0.76, -0.5), Vector3(0, 0.84, -0.34), Vector3(0, 0.82, -0.05), Vector3(0, 0.81, 0.2), Vector3(0, 0.82, 0.36), Vector3(0, 0.78, 0.46)],
		[0.22, 0.28, 0.27, 0.25, 0.22, 0.1], bp, {"sides": 14, "per": 3, "flat": 0.82, "lump": 0.04})
	body.tube([Vector3(0, 0.84, -0.38), Vector3(0, 0.96, -0.5), Vector3(0, 1.07, -0.6)], [0.22, 0.19, 0.15], bp, {"sides": 12, "per": 3, "cap0": false})
	body.blob(Vector3(0, 0.74, -0.5), Vector3(0.17, 0.2, 0.13), bp, {"lat": 6, "lon": 10})
	part(root, "Body", body)

	var head := joint(root, "Head", Vector3(0, 1.12, -0.62))
	var hs := Sculpt.new(); var hp := hs.add_painter(coat)
	var np := hs.add_painter(func (p, n, v, w): return Color("#2a221c"))
	var beard := hs.add_painter(func (p, n, v, w): return Color("#3a2e24").lerp(Color("#5a4a38"), Sculpt.noise(p * 40.0) * 0.5 + 0.3))
	hs.blob(Vector3(0, 1.15, -0.68), Vector3(0.088, 0.095, 0.11), hp, {"lat": 8, "lon": 12})
	hs.tube([Vector3(0, 1.13, -0.74), Vector3(0, 1.08, -0.83), Vector3(0, 1.03, -0.9)], [0.07, 0.06, 0.048], hp, {"sides": 10, "per": 3, "flat": 0.85, "cap_rings": 2, "cap_len": 0.6})
	hs.blob(Vector3(0, 1.02, -0.925), Vector3(0.03, 0.022, 0.016), np, {"lat": 4, "lon": 7})
	hs.tube([Vector3(0, 1.02, -0.82), Vector3(0, 0.95, -0.8), Vector3(0, 0.87, -0.77)], [0.03, 0.028, 0.006], beard, {"sides": 7, "per": 2, "lump": 0.3, "flat": 0.7})
	var hornp := hs.add_painter(Callable(self, "horn_paint"))
	var spores: Array = []
	for side: float in [-1.0, 1.0]:
		var b0 := Vector3(0.04 * side, 1.22, -0.67)
		var horn := [b0, b0 + Vector3(0.03 * side, 0.16, 0.06), b0 + Vector3(0.06 * side, 0.28, 0.21), b0 + Vector3(0.085 * side, 0.3, 0.38), b0 + Vector3(0.1 * side, 0.21, 0.52)]
		hs.tube(horn, [0.045, 0.04, 0.032, 0.022, 0.008], hornp, {"sides": 8, "per": 4, "bands": 10, "band": 0.14, "flat": 0.85, "cap0": false})
		spores.append(horn[2] + Vector3(0.0, 0.03, -0.01)); spores.append(horn[3] + Vector3(0.0, 0.022, 0.0)); spores.append(horn[1] + Vector3(0.02 * side, 0.02, -0.03))
		hs.tube([Vector3(0.06 * side, 1.19, -0.66), Vector3(0.13 * side, 1.18, -0.66), Vector3(0.18 * side, 1.16, -0.65)], [0.025, 0.03, 0.003], hp, {"sides": 7, "per": 2, "cap1": false, "flat": 0.4, "side": Vector3.UP})
	var mp := hs.add_painter(moss)
	moss_clump(hs, mp, Vector3(0, 1.225, -0.66), 0.045, 3)
	hanging(hs, hs.add_painter(func (p, n, v, w): return Color("#9aa878").lerp(Color("#c8d4a4"), v)), [Vector3(0.015, 0.89, -0.775), Vector3(-0.015, 0.89, -0.775)], 0.07, 0.008)
	part(head, "Head", hs)
	var gs := Sculpt.new(); var gp := gs.add_painter(func (p, n, v, w): return Color("#c8ff9a"))
	for s2: Vector3 in spores: gs.blob(s2, Vector3.ONE * 0.012, gp, {"lat": 3, "lon": 5})
	part(head, "SporeLights", gs, glow_mat(Color("#b8ff8a"), 1.6))
	eyes(head, [Vector3(0.062, 1.175, -0.72), Vector3(-0.062, 1.175, -0.72)], 0.017, Color("#d6a23a"), false, Vector3(1, 0.1, -0.4), true)

	var legs: Array = []; var knees: Array = []
	var hoof := hoof_foot(0.045)
	for side: float in [-1.0, 1.0]:
		var f := leg("FrontLeftLeg" if side < 0 else "FrontRightLeg", [Vector3(0.13 * side, 0.82, -0.34), Vector3(0.14 * side, 0.58, -0.31), Vector3(0.12 * side, 0.32, -0.34), Vector3(0.115 * side, 0.12, -0.35), Vector3(0.115 * side, 0.055, -0.38)], [0.12, 0.085, 0.05, 0.042, 0.04], 2, coat, hoof)
		legs.append(f[0]); knees.append(f[1])
	for side: float in [-1.0, 1.0]:
		var h := leg("HindLeftLeg" if side < 0 else "HindRightLeg", [Vector3(0.12 * side, 0.82, 0.3), Vector3(0.14 * side, 0.58, 0.22), Vector3(0.12 * side, 0.4, 0.38), Vector3(0.115 * side, 0.12, 0.37), Vector3(0.115 * side, 0.055, 0.34)], [0.14, 0.1, 0.05, 0.042, 0.04], 2, coat, hoof)
		legs.append(h[0]); knees.append(h[1])
	var tails := tail_chain([Vector3(0, 0.86, 0.44), Vector3(0, 0.89, 0.5), Vector3(0, 0.86, 0.54)], [0.035, 0.035, 0.012], func (p, n, v, w): return Color("#3a2e24"), [[0, 2]], {"sides": 7})
	return wild_finish("Craghorn Goat", {"head": head, "legs": legs, "knees": knees, "tails": tails}, "craghorn_goat", "goat")


## Riverglass Kingfisher, from the common kingfisher: big head, dagger bill, cobalt and
## turquoise above, orange below, white throat and neck patch, short tail. The tips of its
## flight feathers and tail are river glass, clear and faintly glowing, and a drop of water
## hangs from its bill.
func _riverglass_kingfisher() -> Node3D:
	var k := 1.35
	var plumage := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#1f7fae").lerp(Color("#36c3d0"), smoothstep(0.4, 0.9, n.y) * smoothstep(0.02 * 1.35, 0.0, absf(p.x)) )
		c = c.lerp(Color("#155c8a"), Sculpt.fbm(p * 30.0) * 0.4)
		var under := smoothstep(0.1, -0.4, n.y)
		c = c.lerp(Color("#e8792a"), under)
		return c
	var body := Sculpt.new(); var bp := body.add_painter(plumage)
	body.tube([Vector3(0, 0.0, 0.16), Vector3(0, 0.0, 0.07), Vector3(0, 0.005, -0.04), Vector3(0, 0.04, -0.1)], [0.035, 0.08, 0.09, 0.07], bp, {"sides": 12, "per": 3, "flat": 0.88})
	# A turquoise stripe down the back.
	var stripe := body.add_painter(func (p, n, v, w): return Color("#5fe6e0").lerp(Color("#2ab3c8"), v))
	body.tube([Vector3(0, 0.07, -0.05), Vector3(0, 0.075, 0.04), Vector3(0, 0.05, 0.14)], [0.025, 0.03, 0.015], stripe, {"sides": 6, "per": 2, "flat": 0.4, "side": Vector3.UP})
	part(root, "Body", body)

	var head := joint(root, "Head", Vector3(0, 0.08, -0.12))
	var face := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c: Color = plumage.call(p, n, v, w)
		# Orange cheek patch, white throat and white neck flash.
		c = c.lerp(Color("#e8792a"), smoothstep(0.05, 0.065, absf(p.x)) * smoothstep(0.11, 0.08, p.y) * smoothstep(-0.2, -0.13, p.z))
		c = c.lerp(Color("#f4f2ea"), smoothstep(0.045, 0.03, p.y) * smoothstep(-0.12, -0.17, p.z))
		return c.lerp(Color("#f4f2ea"), smoothstep(0.012, 0.0, absf(p.y - 0.07)) * smoothstep(-0.08, -0.1, p.z) * smoothstep(0.05, 0.065, absf(p.x)))
	var hs := Sculpt.new(); var hp := hs.add_painter(face)
	var bill := hs.add_painter(func (p, n, v, w): return Color("#1a1614").lerp(Color("#c2562a"), smoothstep(0.0, -0.5, n.y) * 0.8))
	hs.blob(Vector3(0, 0.09, -0.14), Vector3(0.062, 0.06, 0.07), hp, {"lat": 8, "lon": 11})
	hs.tube([Vector3(0, 0.08, -0.2), Vector3(0, 0.072, -0.29), Vector3(0, 0.062, -0.37)], [0.018, 0.011, 0.002], bill, {"sides": 7, "per": 2, "flat": 0.75, "side": Vector3.UP, "cap1": false})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.045, 0.1, -0.17), Vector3(-0.045, 0.1, -0.17)], 0.011, Color("#0c0a0a"), false, Vector3(1, 0, -0.4))
	var drop := Sculpt.new(); var dp := drop.add_painter(func (p, n, v, w): return Color("#bff4ff"))
	drop.blob(Vector3(0, 0.05, -0.368), Vector3(0.009, 0.013, 0.009), dp, {"lat": 4, "lon": 6})
	var glass := glass_mat(Color("#9ff4ff"), 0.5, 0.6)
	part(head, "WaterDrop", drop, glass)

	var flight := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#1a6a98").lerp(Color("#0f3e5e"), smoothstep(0.5, 1.0, v))
	var covert := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#2a9cc0").lerp(Color("#7ae8f0"), smoothstep(0.75, 0.95, v) * 0.7)
	var arm := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#1f7fae")
	var glass_paint := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#c8fbff").lerp(Color("#5fdcf0"), v)
	var wings: Array = []
	for side: float in [-1.0, 1.0]:
		wings.append(bird_wing(side, Vector3(0.055 * side, 0.035, -0.04), k, flight, covert, arm, glass, glass_paint))
	var tail := joint(root, "Tail", Vector3(0, 0.005, 0.15))
	var tl := Sculpt.new(); var tf := tl.add_painter(func (p, n, v, w): return Color("#1a6a98").lerp(Color("#0f3e5e"), v))
	var tg := Sculpt.new(); var tgp := tg.add_painter(glass_paint)
	for i in range(6):
		var t := (i - 2.5) / 2.5
		feather(tl, tf, Vector3(t * 0.01, 0.005, 0.14), Vector3(t * 0.15, 0.03, 1.0), 0.09, 0.024, Vector3.UP, 0.02)
		feather(tg, tgp, Vector3(t * 0.014, 0.004, 0.2), Vector3(t * 0.18, 0.03, 1.0), 0.07, 0.022, Vector3.UP, 0.02)
	part(tail, "Tail", tl, feather_mat)
	part(tail, "GlassTail", tg, glass)
	return wild_finish("Riverglass Kingfisher", {"head": head, "wings": wings, "tails": [tail]}, "riverglass_kingfisher", "bird")


# ------------------------------------------------------------------ S'morewood

## A small rodent body shared by the dormouse and chipmunk: round body, big head and eyes,
## small round ears, short legs, and a bushy tail on a chain.
func rodent(coat: Callable, face: Callable, ear: Callable, tail_paint: Callable, long_body: bool, tail_pts: Array, tail_r: Array, tail_lump: float) -> Dictionary:
	var body := Sculpt.new(); var bp := body.add_painter(coat)
	var stretch := 1.15 if long_body else 1.0
	var body_sides := 22 if long_body else 12
	body.tube([Vector3(0, 0.19, -0.22 * stretch), Vector3(0, 0.215, -0.07 * stretch), Vector3(0, 0.215, 0.1 * stretch), Vector3(0, 0.17, 0.2 * stretch)], [0.11, 0.16 if not long_body else 0.14, 0.16 if not long_body else 0.145, 0.08], bp, {"sides": body_sides, "per": 4 if long_body else 3, "flat": 0.9})
	for side: float in [-1.0, 1.0]:
		body.blob(Vector3(0.075 * side, 0.15, 0.1 * stretch), Vector3(0.07, 0.09, 0.1), bp, {"lat": 6, "lon": 9})
	part(root, "Body", body)
	var head := joint(root, "Head", Vector3(0, 0.32, -0.3))
	var hs := Sculpt.new(); var hp := hs.add_painter(face)
	hs.blob(Vector3(0, 0.315, -0.3), Vector3(0.095, 0.09, 0.1), hp, {"lat": 8, "lon": 12})
	hs.blob(Vector3(0, 0.29, -0.38), Vector3(0.05, 0.045, 0.05), hp, {"lat": 6, "lon": 9})
	hs.blob(Vector3(0, 0.3, -0.428), Vector3(0.014, 0.011, 0.008), hs.add_painter(func (p, n, v, w): return Color("#d88a8a")), {"lat": 4, "lon": 6})
	var wp := hs.add_painter(func (p, n, v, w): return Color(0.95, 0.92, 0.86))
	for side: float in [-1.0, 1.0]:
		for i in range(3):
			var at := Vector3(0.03 * side, 0.29 - i * 0.006, -0.405)
			hs.tube([at, at + Vector3(0.09 * side, 0.015 - i * 0.015, 0.02)], [0.0018, 0.0006], wp, {"sides": 3, "per": 1})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.066, 0.33, -0.345), Vector3(-0.066, 0.33, -0.345)], 0.02, Color("#120c0a"), false, Vector3(1, 0.1, -0.5))
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var e := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.055 * side, 0.385, -0.27))
		var es := Sculpt.new(); var ep := es.add_painter(ear)
		es.tube([Vector3(0.055 * side, 0.385, -0.27), Vector3(0.075 * side, 0.42, -0.265), Vector3(0.085 * side, 0.445, -0.26)], [0.025, 0.033, 0.004], ep, {"sides": 8, "per": 2, "cap1": false, "flat": 0.35, "side": Vector3(0, 0, 1)})
		part(e, "Ear", es)
		ears.append(e)
	var legs: Array = []; var knees: Array = []
	var paw := func (s: Sculpt, at: Vector3) -> void:
		s.blob(at + Vector3(0, 0, -0.012), Vector3(0.022, 0.012, 0.03), s.add_painter(func (p, n, v, w): return Color("#e4c8b4")), {"lat": 4, "lon": 6})
	for side: float in [-1.0, 1.0]:
		var f := leg("FrontLeftLeg" if side < 0 else "FrontRightLeg", [Vector3(0.065 * side, 0.16, -0.2), Vector3(0.07 * side, 0.1, -0.22), Vector3(0.065 * side, 0.045, -0.23), Vector3(0.065 * side, 0.014, -0.25)], [0.045, 0.03, 0.02, 0.018], 2, coat, paw, 7)
		legs.append(f[0]); knees.append(f[1])
	for side: float in [-1.0, 1.0]:
		var h := leg("HindLeftLeg" if side < 0 else "HindRightLeg", [Vector3(0.085 * side, 0.15, 0.1 * stretch), Vector3(0.1 * side, 0.09, 0.03 * stretch), Vector3(0.09 * side, 0.04, 0.13 * stretch), Vector3(0.085 * side, 0.014, 0.06 * stretch)], [0.06, 0.04, 0.022, 0.02], 2, coat, paw, 7)
		legs.append(h[0]); knees.append(h[1])
	var tails := tail_chain(tail_pts, tail_r, tail_paint, [[0, 2], [2, 3], [3, tail_pts.size() - 1]], {"lump": tail_lump * 0.5, "sides": 10})
	return {"head": head, "head_sculpt": hs, "legs": legs, "knees": knees, "ears": ears, "tails": tails}


## Caramel Dormouse, from the hazel dormouse: round and golden with huge black eyes, small
## round ears and a long fluffy tail curled up over its back. Glossy caramel is drizzled over
## its back and drips from the swirl at its tail tip, and it carries a sugared hazelnut.
func _caramel_dormouse() -> Node3D:
	var coat := gloss_coat(Color("#d99a48"), Color("#b8762e"), Color("#f2dfbd"))
	var r := rodent(coat, coat, func (p, n, v, w): return Color("#d8946a").lerp(Color("#f0b8a0"), smoothstep(0.0, -0.6, n.z)),
		func (p, n, v, w): return Color("#d99a48").lerp(Color("#b8762e"), clampf(n.y * 0.5 + Sculpt.fbm(p * 14.0) * 0.4, 0.0, 1.0)),
		false, [Vector3(0, 0.21, 0.2), Vector3(0, 0.22, 0.34), Vector3(0, 0.25, 0.48), Vector3(0, 0.3, 0.6), Vector3(0, 0.36, 0.68), Vector3(0, 0.4, 0.7)], [0.05, 0.075, 0.085, 0.085, 0.07, 0.035], 0.3)
	var caramel := StandardMaterial3D.new(); caramel.vertex_color_use_as_albedo = true; caramel.roughness = 0.12; caramel.metallic_specular = 0.8
	var cs := Sculpt.new(); var cp := cs.add_painter(func (p, n, v, w): return Color("#c06a1c").lerp(Color("#f0a040"), clampf(n.y, 0.0, 1.0) * 0.6))
	# A zig-zag drizzle across the back with drips running down the sides.
	var pts: Array = []; var radii: Array = []
	for i in range(9):
		var z := -0.12 + i * 0.035
		var side := 1.0 if i % 2 == 0 else -1.0
		pts.append(Vector3(side * 0.1, 0.33 - absf(z - 0.02) * 0.25, z)); radii.append(0.011)
	cs.tube(pts, radii, cp, {"sides": 5, "per": 3})
	for i in range(0, 9, 2):
		var at: Vector3 = pts[i]
		var side2 := signf(at.x)
		cs.tube([at, at + Vector3(0.025 * side2, -0.05, 0), at + Vector3(0.03 * side2, -0.075, 0)], [0.009, 0.008, 0.012], cp, {"sides": 5, "per": 2})
	part(root, "CaramelDrizzle", cs, caramel)
	var ts := Sculpt.new(); var tp := ts.add_painter(func (p, n, v, w): return Color("#c06a1c").lerp(Color("#f0a040"), clampf(n.y, 0.0, 1.0) * 0.6))
	var swirl: Array = []; var sr: Array = []
	var tip := Vector3(0, 0.4, 0.69)
	for i in range(10):
		var a := i * 0.75
		swirl.append(tip + Vector3(cos(a) * 0.045 * (1.0 - i * 0.07), sin(a) * 0.045 * (1.0 - i * 0.07), -0.01 * i)); sr.append(0.012)
	ts.tube(swirl, sr, tp, {"sides": 5, "per": 2})
	ts.tube([tip + Vector3(0, -0.04, 0), tip + Vector3(0, -0.08, 0.01)], [0.01, 0.014], tp, {"sides": 5, "per": 2})
	part(r.tails[-1], "CaramelSwirl", ts, caramel)
	var ns := Sculpt.new()
	var nut := ns.add_painter(func (p, n, v, w): return Color("#8a5a2a").lerp(Color("#f6eedc"), smoothstep(0.62, 0.8, Sculpt.noise(p * 90.0))))
	ns.blob(Vector3(0, 0.27, -0.445), Vector3(0.032, 0.03, 0.036), nut, {"lat": 6, "lon": 9})
	ns.blob(Vector3(0, 0.297, -0.445), Vector3(0.02, 0.008, 0.02), ns.add_painter(func (p, n, v, w): return Color("#d8c49a")), {"lat": 3, "lon": 7})
	part(r.head, "SugaredHazelnut", ns, caramel)
	return wild_finish("Caramel Dormouse", {"head": r.head, "legs": r.legs, "knees": r.knees, "ears": r.ears, "tails": r.tails}, "caramel_dormouse", "rodent")


## Cocoa Chipmunk, from the eastern chipmunk: striped back and face, rusty rump, bulging
## cheek pouches, bushy tail held high. Its dark stripes are glossy chocolate and its pale
## stripes whipped cream, and it carries a square of chocolate in its mouth.
static func chipmunk_coat(p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
	var c := Color("#9a5e36").lerp(Color("#7a4426"), clampf(n.y * 0.4 + Sculpt.fbm(p * 14.0) * 0.4, 0.0, 1.0))
	c = c.lerp(Color("#b86a3a"), smoothstep(0.05, 0.2, p.z) * 0.6)
	var top := smoothstep(0.0, 0.35, n.y) * smoothstep(0.25, 0.15, p.z) * smoothstep(-0.3, -0.2, p.z)
	var ax := absf(p.x)
	var dark := maxf(smoothstep(0.018, 0.01, ax), smoothstep(0.016, 0.008, absf(ax - 0.07)))
	var pale := smoothstep(0.016, 0.008, absf(ax - 0.04))
	c = c.lerp(Color("#3a1c10"), dark * top)
	c = c.lerp(Color("#f4e8d4"), pale * top)
	return c.lerp(Color("#f2e6d2"), smoothstep(-0.4, -0.8, n.y))


static func chipmunk_face(p: Vector3, n: Vector3, v: float, w: float) -> Color:
	var c := chipmunk_coat(p, n, v, w) if p.z > -0.25 else Color("#a8683c").lerp(Color("#7a4426"), clampf(n.y * 0.4, 0.0, 1.0))
	if p.z <= -0.25:
		# A dark stripe through the eye with pale stripes above and below it.
		var y := p.y - 0.33 - (p.z + 0.35) * 0.3
		c = c.lerp(Color("#3a1c10"), smoothstep(0.012, 0.004, absf(y)) * smoothstep(0.03, 0.05, absf(p.x)))
		c = c.lerp(Color("#f4e8d4"), smoothstep(0.01, 0.003, absf(absf(y) - 0.022)) * smoothstep(0.03, 0.05, absf(p.x)))
		c = c.lerp(Color("#f2e6d2"), smoothstep(0.3, 0.27, p.y))
	return c


func _cocoa_chipmunk() -> Node3D:
	var coat := Callable(self, "chipmunk_coat")
	var r := rodent(coat, Callable(self, "chipmunk_face"), func (p, n, v, w): return Color("#7a4426").lerp(Color("#d8a090"), smoothstep(0.0, -0.6, n.z)),
		func (p, n, v, w): return Color("#6a3a20").lerp(Color("#c8885a"), smoothstep(-0.2, -0.7, n.y)).lerp(Color("#3a1c10"), smoothstep(0.6, 0.9, absf(n.x)) * 0.4),
		true, [Vector3(0, 0.21, 0.23), Vector3(0, 0.25, 0.36), Vector3(0, 0.33, 0.47), Vector3(0, 0.44, 0.53), Vector3(0, 0.53, 0.53)], [0.035, 0.06, 0.07, 0.065, 0.03], 0.35)
	# Cheek pouches stuffed full.
	var hs: Sculpt = r.head_sculpt
	var pouch := Sculpt.new(); var pp := pouch.add_painter(Callable(self, "chipmunk_face"))
	for side: float in [-1.0, 1.0]: pouch.blob(Vector3(0.058 * side, 0.285, -0.355), Vector3(0.04, 0.035, 0.04), pp, {"lat": 5, "lon": 8})
	part(r.head, "CheekPouches", pouch)
	var choc := StandardMaterial3D.new(); choc.vertex_color_use_as_albedo = true; choc.roughness = 0.25
	var cs := Sculpt.new(); var cp := cs.add_painter(func (p, n, v, w): return Color("#4a2414").lerp(Color("#6a3820"), clampf(n.y, 0.0, 1.0) * 0.5))
	slab(cs, cp, Vector3(0, 0.275, -0.45), Vector3(0.07, 0.014, 0.055), Basis(Vector3.RIGHT, 0.25), 0.15, 0.0)
	for i in range(2):
		for j in range(2):
			slab(cs, cp, Vector3(-0.017 + i * 0.034, 0.286 + j * 0.006, -0.464 + j * 0.026), Vector3(0.015, 0.006, 0.011), Basis(Vector3.RIGHT, 0.25), 0.5, 0.0)
	part(r.head, "ChocolateSquare", cs, choc)
	var dust := Sculpt.new(); var dp := dust.add_painter(func (p, n, v, w): return Color("#5a2e1a"))
	dust.blob(Vector3(0, 0.53, 0.53), Vector3(0.024, 0.03, 0.024), dp, {"lat": 4, "lon": 6, "lump": 0.4})
	part(r.tails[-1], "CocoaTip", dust, choc)
	return wild_finish("Cocoa Chipmunk", {"head": r.head, "legs": r.legs, "knees": r.knees, "ears": r.ears, "tails": r.tails}, "cocoa_chipmunk", "rodent")


## Fizz Frog, from a tree frog: crouched, wide flat head, bulging eyes on top, long folded
## hind legs, toe pads. Its glossy lime skin fizzes: pale bubble spots, a clear bubbling
## throat sac, and bubbles rising off its back.
func _fizz_frog() -> Node3D:
	var skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#3c7424").lerp(Color("#1f4a1a"), clampf(n.y * 0.4 + Sculpt.fbm(p * 10.0) * 0.5, 0.0, 1.0))
		c = c.lerp(Color("#16301a"), smoothstep(0.6, 0.7, Sculpt.fbm(p * 9.0 + Vector3(3, 1, 2))) * smoothstep(0.1, 0.5, n.y) * 0.7)
		c = c.lerp(Color("#ece8c4"), smoothstep(-0.3, -0.75, n.y))
		c = c.lerp(Color("#cfeea0"), smoothstep(0.84, 0.9, Sculpt.noise(p * 45.0)) * smoothstep(0.0, 0.5, n.y))
		# A pale line along the side, from the lip to the hip.
		return c.lerp(Color("#f6f8d8"), smoothstep(0.01, 0.0, absf(p.y - 0.24 - p.z * 0.05)) * smoothstep(0.4, 0.8, absf(n.x)))
	var body := Sculpt.new(); var bp := body.add_painter(skin)
	body.tube([Vector3(0, 0.2, 0.14), Vector3(0, 0.24, 0.0), Vector3(0, 0.25, -0.18)], [0.12, 0.155, 0.13], bp, {"sides": 12, "per": 3, "flat": 1.15})
	# Wet, glossy skin without the glow the shared gloss material adds.
	var wet := StandardMaterial3D.new(); wet.vertex_color_use_as_albedo = true; wet.roughness = 0.22; wet.metallic_specular = 0.7
	part(root, "Body", body, wet)
	var head := joint(root, "Head", Vector3(0, 0.28, -0.25))
	var hs := Sculpt.new(); var hp := hs.add_painter(skin)
	hs.blob(Vector3(0, 0.26, -0.29), Vector3(0.14, 0.075, 0.12), hp, {"lat": 7, "lon": 12})
	var lp := hs.add_painter(func (p, n, v, w): return Color("#2a5a1e"))
	hs.tube([Vector3(-0.12, 0.235, -0.26), Vector3(-0.07, 0.225, -0.36), Vector3(0, 0.222, -0.395), Vector3(0.07, 0.225, -0.36), Vector3(0.12, 0.235, -0.26)], [0.004, 0.004, 0.004, 0.004, 0.004], lp, {"sides": 4, "per": 2})
	for side: float in [-1.0, 1.0]:
		hs.blob(Vector3(0.085 * side, 0.315, -0.29), Vector3(0.045, 0.04, 0.045), hp, {"lat": 6, "lon": 9})
	part(head, "Head", hs, wet)
	eyes(head, [Vector3(0.092, 0.332, -0.3), Vector3(-0.092, 0.332, -0.3)], 0.03, Color("#c8902a"), false, Vector3(1, 0.4, -0.35), true)
	var sac := joint(head, "FizzThroat", Vector3(0, 0.205, -0.3))
	var ss := Sculpt.new(); var sp := ss.add_painter(func (p, n, v, w): return Color("#e8ffd0"))
	ss.blob(Vector3(0, 0.2, -0.31), Vector3(0.07, 0.04, 0.06), sp, {"lat": 6, "lon": 10})
	var bubbles := glass_mat(Color("#e6ffd0"), 0.4, 0.5)
	part(sac, "ThroatSac", ss, bubbles)
	var legs: Array = []; var knees: Array = []
	var pad := func (s: Sculpt, at: Vector3) -> void:
		var tp := s.add_painter(func (p, n, v, w): return Color("#8ac860"))
		for t in range(4):
			var a := (t - 1.5) * 0.45
			var dir := Vector3(sin(a), 0, -cos(a))
			s.tube([at, at + dir * 0.05], [0.007, 0.005], tp, {"sides": 4, "per": 1})
			s.blob(at + dir * 0.055, Vector3.ONE * 0.011, tp, {"lat": 3, "lon": 5})
	for side: float in [-1.0, 1.0]:
		var f := leg("FrontLeftLeg" if side < 0 else "FrontRightLeg", [Vector3(0.1 * side, 0.22, -0.2), Vector3(0.13 * side, 0.12, -0.25), Vector3(0.14 * side, 0.03, -0.3)], [0.045, 0.034, 0.024], 1, skin, pad, 7)
		legs.append(f[0]); knees.append(f[1])
	var webbed := func (s: Sculpt, at: Vector3) -> void:
		var tp := s.add_painter(func (p, n, v, w): return Color("#5a9a38"))
		s.tube([at + Vector3(0, 0, 0.0), at + Vector3(0, -0.01, -0.09)], [0.02, 0.026], tp, {"sides": 6, "per": 2, "flat": 0.35, "side": Vector3.UP})
		for t in range(4):
			var a := (t - 1.5) * 0.3
			var b := at + Vector3(0, -0.012, -0.09)
			var dir := Vector3(sin(a), 0, -cos(a))
			s.tube([b, b + dir * 0.06], [0.007, 0.004], tp, {"sides": 4, "per": 1})
			s.blob(b + dir * 0.064, Vector3.ONE * 0.01, tp, {"lat": 3, "lon": 5})
	for side: float in [-1.0, 1.0]:
		var h := leg("HindLeftLeg" if side < 0 else "HindRightLeg", [Vector3(0.1 * side, 0.2, 0.12), Vector3(0.24 * side, 0.13, -0.02), Vector3(0.2 * side, 0.06, 0.18), Vector3(0.22 * side, 0.03, 0.12)], [0.075, 0.055, 0.036, 0.026], 2, skin, webbed, 8)
		legs.append(h[0]); knees.append(h[1])
	# Bubbles rising off its back.
	var bub := joint(root, "Fizz", Vector3(0, 0.36, 0.0))
	var bs := Sculpt.new(); var bbp := bs.add_painter(func (p, n, v, w): return Color("#f0ffe0"))
	for i in range(9):
		var t := float(i) / 8.0
		var at := Vector3(Sculpt.noise(Vector3(i, 2, 0)) * 0.12, 0.37 + t * 0.32, Sculpt.noise(Vector3(i, 5, 1)) * 0.12)
		bs.blob(at, Vector3.ONE * (0.025 - t * 0.012), bbp, {"lat": 4, "lon": 7})
	part(bub, "Bubbles", bs, bubbles)
	return wild_finish("Fizz Frog", {"head": head, "legs": legs, "knees": knees, "features": {"fronds": [bub], "glowing_throat": sac}}, "fizz_frog", "frog")


## Graham Tortoise, from Hermann's tortoise: a high dome of scutes, a pale plastron, scaly
## column legs with claws, a beaked head. Its scutes are graham cracker, docked with rows of
## holes, with toasted marshmallows stuck on top and chocolate dripping round the rim.
static func graham_shell(p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
	# Scute cells on a hex grid over the dome, darker at the seams, with docking holes.
	var q := Vector2(p.x, p.z) / 0.13
	var cell := Vector2(roundf(q.x), roundf(q.y + 0.5 * fposmod(roundf(q.x), 2.0)) - 0.5 * fposmod(roundf(q.x), 2.0))
	var d := (q - cell).length()
	var c := Color("#d29a54").lerp(Color("#b87a3a"), clampf(Sculpt.fbm(p * 20.0) * 0.6, 0.0, 1.0))
	c = c.lerp(Color("#7a4a22"), smoothstep(0.42, 0.52, d))
	var hole := Vector2(fposmod(q.x * 3.0, 1.0) - 0.5, fposmod(q.y * 3.0, 1.0) - 0.5).length()
	c = c.lerp(Color("#8a5a2a"), smoothstep(0.14, 0.08, hole) * smoothstep(0.4, 0.3, d))
	return c.lerp(Color("#f0dfb8"), smoothstep(-0.2, -0.7, n.y))


func _graham_tortoise() -> Node3D:
	var skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#7a6650").lerp(Color("#4e4032"), clampf(Sculpt.noise(p * 70.0) * 0.6 + n.y * 0.3, 0.0, 1.0))
	var body := Sculpt.new()
	var base := body.add_painter(func (p, n, v, w): return Color("#7a4a22").lerp(Color("#a06a34"), Sculpt.fbm(p * 20.0) * 0.5))
	var c0 := Vector3(0, 0.17, 0.0); var rad := Vector3(0.29, 0.27, 0.37)
	body.blob(c0, rad, base, {"lat": 9, "lon": 14})
	body.tube([Vector3(0, 0.15, -0.36), Vector3(0.27, 0.15, -0.24), Vector3(0.32, 0.14, 0.02), Vector3(0.28, 0.14, 0.28), Vector3(0, 0.14, 0.4), Vector3(-0.28, 0.14, 0.28), Vector3(-0.32, 0.14, 0.02), Vector3(-0.27, 0.15, -0.24), Vector3(0, 0.15, -0.36)],
		[0.045, 0.045, 0.045, 0.045, 0.045, 0.045, 0.045, 0.045, 0.045], body.add_painter(Callable(self, "graham_shell")), {"sides": 6, "per": 3, "flat": 0.4, "side": Vector3.UP})
	# Scutes: a row of five down the spine and four down each side, each a raised cracker
	# tile with a darker rim and a grid of docking holes.
	var holes := body.add_painter(func (p, n, v, w): return Color("#6a3e1c"))
	var dirs: Array = []
	for i in range(5): dirs.append(Vector3(0, cos((i - 2) * 0.48), sin((i - 2) * 0.48)))
	for side: float in [-1.0, 1.0]:
		for i in range(4): dirs.append(Vector3(side * sin(0.95), cos(0.95) * cos((i - 1.5) * 0.5), cos(0.95) * 0 + sin((i - 1.5) * 0.5) * 0.85).normalized())
	for d: Vector3 in dirs:
		var at := c0 + Vector3(d.x * rad.x, d.y * rad.y, d.z * rad.z)
		var nrm := Vector3(d.x / rad.x, d.y / rad.y, d.z / rad.z).normalized()
		var tang := nrm.cross(Vector3.FORWARD if absf(nrm.z) < 0.9 else Vector3.RIGHT).normalized()
		var b := Basis(tang, nrm, tang.cross(nrm)).orthonormalized()
		var tile := body.add_painter(func (p, n, v, w): return Color("#d6a05a").lerp(Color("#8a5428"), smoothstep(0.07, 0.11, (p - at).length())).darkened(Sculpt.noise(p * 40.0) * 0.08))
		body.blob(at, Vector3(0.12, 0.02, 0.12), tile, {"lat": 3, "lon": 6, "basis": b})
		for hx in [-1.0, 1.0]:
			for hz in [-1.0, 1.0]:
				body.blob(at + b * Vector3(hx * 0.03, 0.024, hz * 0.03), Vector3(0.008, 0.004, 0.008), holes, {"lat": 2, "lon": 5, "basis": b})
	var pl := body.add_painter(func (p, n, v, w): return Color("#e8d2a4").lerp(Color("#c8a874"), Sculpt.noise(p * 20.0) * 0.4))
	body.blob(Vector3(0, 0.11, 0.02), Vector3(0.26, 0.05, 0.34), pl, {"lat": 5, "lon": 12})
	part(root, "Shell", body)
	# Marshmallows and chocolate drips.
	var treats := Sculpt.new()
	var mm := treats.add_painter(func (p, n, v, w): return Color("#f8f0e2").lerp(Color("#c8803a"), smoothstep(0.2, 0.8, n.y) * clampf(0.55 + Sculpt.fbm(p * 30.0) * 0.6, 0.0, 1.0)))
	for m in [[Vector3(0.09, 0.455, -0.08), 0.3], [Vector3(-0.11, 0.45, 0.06), -0.4], [Vector3(0.03, 0.46, 0.14), 0.5]]:
		var at: Vector3 = m[0]; var tilt: float = m[1]
		var up := Vector3(sin(tilt) * 0.3, 1, 0).normalized()
		treats.tube([at - up * 0.03, at + up * 0.035], [0.048, 0.048], mm, {"sides": 10, "per": 1, "cap_rings": 3, "cap_len": 0.45})
	var choc := treats.add_painter(func (p, n, v, w): return Color("#4a2414").lerp(Color("#7a4024"), clampf(n.y, 0.0, 1.0) * 0.5))
	for i in range(10):
		var a := TAU * i / 10.0 + 0.2
		var at := Vector3(sin(a) * 0.31, 0.2, cos(a) * 0.37)
		var l := 0.04 + 0.04 * absf(Sculpt.noise(Vector3(i, 3, 0)))
		treats.tube([at, at + Vector3(0, -l * 0.6, 0) + at.normalized() * 0.012, at + Vector3(0, -l, 0) + at.normalized() * 0.015], [0.016, 0.012, 0.016], choc, {"sides": 5, "per": 2})
	treats.tube([Vector3(0.0, 0.215, -0.37), Vector3(0.22, 0.215, -0.29), Vector3(0.31, 0.205, -0.04)], [0.014, 0.014, 0.012], choc, {"sides": 5, "per": 2})
	part(root, "Smores", treats, gloss)
	var head := joint(root, "Head", Vector3(0, 0.22, -0.44))
	var hs := Sculpt.new(); var hp := hs.add_painter(skin)
	hs.tube([Vector3(0, 0.17, -0.3), Vector3(0, 0.2, -0.4), Vector3(0, 0.22, -0.46)], [0.06, 0.05, 0.045], hp, {"sides": 9, "per": 2, "cap0": false})
	hs.blob(Vector3(0, 0.225, -0.5), Vector3(0.055, 0.05, 0.065), hp, {"lat": 6, "lon": 10})
	hs.blob(Vector3(0, 0.205, -0.55), Vector3(0.03, 0.025, 0.025), hs.add_painter(func (p, n, v, w): return Color("#3a3028")), {"lat": 4, "lon": 7})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.042, 0.24, -0.525), Vector3(-0.042, 0.24, -0.525)], 0.012, Color("#2a1a0e"), false, Vector3(1, 0.1, -0.5))
	var legs: Array = []; var knees: Array = []
	var claws := func (s: Sculpt, at: Vector3) -> void:
		var cp := s.add_painter(func (p, n, v, w): return Color("#3a3028"))
		for t in range(4):
			s.crystal(at + Vector3((t - 1.5) * 0.018, 0.0, -0.035), Vector3(0, -0.3, -1), 0.022, 0.008, cp, 4)
	for side: float in [-1.0, 1.0]:
		var f := leg("FrontLeftLeg" if side < 0 else "FrontRightLeg", [Vector3(0.18 * side, 0.18, -0.24), Vector3(0.25 * side, 0.12, -0.3), Vector3(0.26 * side, 0.03, -0.3)], [0.06, 0.055, 0.05], 1, skin, claws, 8)
		legs.append(f[0]); knees.append(f[1])
	for side: float in [-1.0, 1.0]:
		var h := leg("HindLeftLeg" if side < 0 else "HindRightLeg", [Vector3(0.18 * side, 0.18, 0.24), Vector3(0.22 * side, 0.11, 0.29), Vector3(0.22 * side, 0.03, 0.29)], [0.065, 0.06, 0.055], 1, skin, claws, 8)
		legs.append(h[0]); knees.append(h[1])
	var tails := tail_chain([Vector3(0, 0.15, 0.38), Vector3(0, 0.12, 0.44), Vector3(0, 0.1, 0.47)], [0.025, 0.018, 0.005], skin, [[0, 2]], {"sides": 6})
	return wild_finish("Graham Tortoise", {"head": head, "legs": legs, "knees": knees, "tails": tails}, "graham_tortoise", "tortoise")


## Mallow Sheep, from a woolly hill sheep: a deep fleece over a slim body, a long face, ears
## held out sideways, thin legs. Its fleece is marshmallow: soft pillowy puffs, a few toasted
## golden on top.
func _mallow_sheep() -> Node3D:
	var face_skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#f2e6da").lerp(Color("#d8c0b0"), clampf(Sculpt.fbm(p * 12.0) * 0.5 + n.y * 0.2, 0.0, 1.0))
		return c.lerp(Color("#5a4a44"), smoothstep(0.37, 0.22, p.y) * 0.85)
	var wool := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#fbf6ee").lerp(Color("#e8dccc"), clampf(-n.y * 0.6 + Sculpt.noise(p * 20.0) * 0.15, 0.0, 1.0))
		return c.lerp(Color("#d89a4a"), smoothstep(0.55, 0.95, n.y) * smoothstep(0.55, 0.75, Sculpt.fbm(p * 6.0) + 0.25) * 0.85)
	var body := Sculpt.new(); var wp := body.add_painter(wool)
	body.tube([Vector3(0, 0.54, -0.42), Vector3(0, 0.6, -0.25), Vector3(0, 0.6, 0.05), Vector3(0, 0.59, 0.3), Vector3(0, 0.54, 0.42)], [0.2, 0.27, 0.28, 0.26, 0.17], wp, {"sides": 12, "per": 2, "flat": 0.85, "lump": 0.1})
	# Marshmallow puffs over the fleece: short soft cylinders standing out from the body.
	for i in range(36):
		var u := float(i) / 36.0
		var z := lerpf(-0.36, 0.38, fposmod(u * 5.3, 1.0))
		var a := lerpf(-2.1, 2.1, fposmod(u * 7.7 + 0.13, 1.0))
		var rr := 0.27 - 0.08 * smoothstep(0.25, 0.42, absf(z - 0.02))
		var at := Vector3(sin(a) * rr * 0.85, 0.58 + cos(a) * rr, z)
		var out := Vector3(sin(a) * 0.85, cos(a), 0).normalized()
		body.tube([at - out * 0.02, at + out * 0.025], [0.07, 0.07], wp, {"sides": 8, "per": 1, "cap_rings": 2, "cap_len": 0.55})
	part(root, "Fleece", body)
	var neck := Sculpt.new(); var np := neck.add_painter(wool)
	neck.tube([Vector3(0, 0.62, -0.38), Vector3(0, 0.66, -0.52), Vector3(0, 0.66, -0.58)], [0.17, 0.14, 0.11], np, {"sides": 10, "per": 2, "lump": 0.25})
	part(root, "NeckWool", neck)
	var head := joint(root, "Head", Vector3(0, 0.63, -0.62))
	var hs := Sculpt.new(); var hp := hs.add_painter(face_skin)
	hs.blob(Vector3(0, 0.66, -0.65), Vector3(0.085, 0.085, 0.09), hp, {"lat": 7, "lon": 11})
	hs.tube([Vector3(0, 0.64, -0.69), Vector3(0, 0.59, -0.77), Vector3(0, 0.555, -0.8)], [0.072, 0.062, 0.052], hp, {"sides": 10, "per": 3, "flat": 0.9, "cap_rings": 2, "cap_len": 0.6})
	hs.blob(Vector3(0, 0.552, -0.832), Vector3(0.03, 0.02, 0.014), hs.add_painter(func (p, n, v, w): return Color("#d89a9a")), {"lat": 4, "lon": 7})
	var tuft := hs.add_painter(wool)
	for t in [Vector3(0, 0.735, -0.63), Vector3(0.04, 0.72, -0.6), Vector3(-0.04, 0.72, -0.6), Vector3(0, 0.72, -0.58)]:
		hs.blob(t, Vector3(0.045, 0.035, 0.04), tuft, {"lat": 5, "lon": 8})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.06, 0.675, -0.67), Vector3(-0.06, 0.675, -0.67)], 0.016, Color("#c89a3a"), false, Vector3(1, 0.1, -0.3), true)
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var e := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.07 * side, 0.69, -0.6))
		var es := Sculpt.new(); var ep := es.add_painter(face_skin)
		es.tube([Vector3(0.075 * side, 0.69, -0.62), Vector3(0.14 * side, 0.665, -0.62), Vector3(0.19 * side, 0.63, -0.63)], [0.022, 0.032, 0.004], ep, {"sides": 7, "per": 2, "cap1": false, "flat": 0.35, "side": Vector3.UP})
		part(e, "Ear", es)
		ears.append(e)
	var legs: Array = []; var knees: Array = []
	var hoof := hoof_foot(0.038, false)
	var leg_skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#6a5a52").lerp(Color("#4a3c36"), clampf(Sculpt.fbm(p * 14.0) * 0.6, 0.0, 1.0))
	for side: float in [-1.0, 1.0]:
		var f := leg("FrontLeftLeg" if side < 0 else "FrontRightLeg", [Vector3(0.12 * side, 0.47, -0.3), Vector3(0.12 * side, 0.3, -0.3), Vector3(0.11 * side, 0.2, -0.31), Vector3(0.11 * side, 0.04, -0.33)], [0.06, 0.045, 0.034, 0.03], 2, leg_skin, hoof)
		legs.append(f[0]); knees.append(f[1])
	for side: float in [-1.0, 1.0]:
		var h := leg("HindLeftLeg" if side < 0 else "HindRightLeg", [Vector3(0.12 * side, 0.47, 0.3), Vector3(0.12 * side, 0.3, 0.26), Vector3(0.11 * side, 0.24, 0.36), Vector3(0.11 * side, 0.04, 0.33)], [0.065, 0.05, 0.034, 0.03], 2, leg_skin, hoof)
		legs.append(h[0]); knees.append(h[1])
	# Woolly "trousers" over the tops of the legs.
	for i in range(4):
		var ts := Sculpt.new(); var tw := ts.add_painter(wool)
		var top: Vector3 = Vector3(0.12 * (-1.0 if i % 2 == 0 else 1.0), 0.47, -0.3 if i < 2 else 0.29)
		ts.blob(top, Vector3(0.062, 0.085, 0.068), tw, {"lat": 6, "lon": 9, "lump": 0.3})
		part(legs[i], "Wool", ts)
	var tails := tail_chain([Vector3(0, 0.58, 0.44), Vector3(0, 0.52, 0.5), Vector3(0, 0.42, 0.52)], [0.05, 0.05, 0.03], wool, [[0, 2]], {"sides": 8, "lump": 0.3})
	return wild_finish("Mallow Sheep", {"head": head, "legs": legs, "knees": knees, "ears": ears, "tails": tails}, "mallow_sheep", "sheep")


## Sugarwing Bee, from the honeybee: big compound eyes, elbowed antennae, a fuzzy thorax,
## banded abdomen, two pairs of veined wings and six legs, the hind pair carrying loads. Its
## wings are spun sugar, it carries sugar crystals instead of pollen, and its sting is a
## striped candy.
func _sugarwing_bee() -> Node3D:
	var fuzz := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#e0a038").lerp(Color("#a8641e"), clampf(Sculpt.fbm(p * 40.0) * 0.8, 0.0, 1.0))
	var body := Sculpt.new(); var fp := body.add_painter(fuzz)
	body.blob(Vector3(0, 0.0, -0.06), Vector3(0.085, 0.08, 0.1), fp, {"lat": 7, "lon": 10, "lump": 0.25})
	var band_paint := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var stripe := smoothstep(0.35, 0.6, sin(p.z * 70.0))
		return Color("#f0b040").lerp(Color("#3a2414"), stripe).lerp(Color("#ffe8a0"), clampf(n.y, 0.0, 1.0) * 0.2)
	var band := body.add_painter(band_paint)
	body.tube([Vector3(0, -0.005, 0.02), Vector3(0, -0.015, 0.1), Vector3(0, -0.03, 0.2), Vector3(0, -0.045, 0.26)], [0.07, 0.09, 0.075, 0.025], band, {"sides": 12, "per": 3})
	var lp := body.add_painter(func (p, n, v, w): return Color("#3a2414"))
	var sugar := body.add_painter(func (p, n, v, w): return Color("#fff4fa").lerp(Color("#f4b8d4"), clampf(n.y * 0.5 + 0.3, 0.0, 1.0)))
	for side: float in [-1.0, 1.0]:
		for i in range(3):
			var at := Vector3(0.05 * side, -0.05, -0.1 + i * 0.05)
			var knee := at + Vector3(0.08 * side, -0.02, -0.02 + i * 0.03)
			var foot := knee + Vector3(0.03 * side, -0.07, 0.04 + i * 0.03)
			body.tube([at, knee, foot], [0.012, 0.009, 0.005], lp, {"sides": 5, "per": 1})
			if i == 2:
				for c in range(4): body.crystal(knee.lerp(foot, 0.4) + Vector3(0.01 * side, 0, 0), Vector3(side * 0.3 + Sculpt.noise(Vector3(c, side, 0)) * 0.5, Sculpt.noise(Vector3(c, 4, 1)), Sculpt.noise(Vector3(c, 9, 2))), 0.05, 0.022, sugar, 4)
	part(root, "Body", body)
	var sting := Sculpt.new(); var stp := sting.add_painter(func (p, n, v, w): return Color("#ffffff").lerp(Color("#e83a5a"), smoothstep(0.3, 0.6, sin((p.z * 0.9 + p.y) * 160.0))))
	sting.tube([Vector3(0, -0.045, 0.27), Vector3(0, -0.05, 0.3), Vector3(0, -0.055, 0.33)], [0.012, 0.008, 0.001], stp, {"sides": 6, "per": 2, "cap1": false})
	part(root, "CandySting", sting, gloss)
	var head := joint(root, "Head", Vector3(0, 0.0, -0.17))
	var hs := Sculpt.new(); var hp := hs.add_painter(func (p, n, v, w): return Color("#3a2414").lerp(Color("#6a4424"), Sculpt.fbm(p * 40.0) * 0.6))
	hs.blob(Vector3(0, 0.0, -0.18), Vector3(0.065, 0.07, 0.05), hp, {"lat": 7, "lon": 10})
	var ap := hs.add_painter(func (p, n, v, w): return Color("#2a1a10"))
	for side: float in [-1.0, 1.0]:
		var a0 := Vector3(0.015 * side, 0.03, -0.22)
		var elbow := a0 + Vector3(0.015 * side, 0.07, -0.02)
		hs.tube([a0, elbow, elbow + Vector3(0.03 * side, 0.02, -0.08)], [0.005, 0.0045, 0.006], ap, {"sides": 4, "per": 1})
	part(head, "Head", hs)
	var es := Sculpt.new(); var ep := es.add_painter(func (p, n, v, w): return Color("#2a1e18").lerp(Color("#8a6a4a"), smoothstep(0.86, 0.94, Sculpt.noise(p * 180.0))))
	for side: float in [-1.0, 1.0]: es.blob(Vector3(0.05 * side, 0.01, -0.19), Vector3(0.028, 0.05, 0.035), ep, {"lat": 6, "lon": 8})
	part(head, "CompoundEyes", es, gloss)
	var wings: Array = []
	var spun := glass_mat(Color("#fff0f8"), 0.4, 0.35)
	for side: float in [-1.0, 1.0]:
		var sh := Vector3(0.05 * side, 0.06, -0.07)
		var w := joint(root, "LeftWing" if side < 0 else "RightWing", sh)
		var ws := Sculpt.new(); var mp := ws.add_painter(func (p, n, v, w2): return Color("#ffffff"))
		var vp := ws.add_painter(func (p, n, v, w2): return Color("#f6c8dc"))
		var fore_dir := Vector3(side, 0.06, 0.32).normalized()
		var hind_dir := Vector3(side, 0.03, 0.75).normalized()
		ws.blob(sh + fore_dir * 0.28, Vector3(0.28, 0.004, 0.085), mp, {"lat": 4, "lon": 14, "basis": Basis(Vector3.UP, atan2(-fore_dir.z, fore_dir.x * side) * side)})
		ws.blob(sh + hind_dir * 0.17 + Vector3(0, -0.006, 0), Vector3(0.17, 0.004, 0.06), mp, {"lat": 4, "lon": 12, "basis": Basis(Vector3.UP, atan2(-hind_dir.z, hind_dir.x * side) * side)})
		for i in range(3):
			var vdir := (fore_dir + Vector3(0, 0, (i - 1) * 0.14)).normalized()
			ws.tube([sh + Vector3(0, 0.005, 0), sh + vdir * (0.5 - absf(i - 1) * 0.1) + Vector3(0, 0.005, 0)], [0.003, 0.0015], vp, {"sides": 3, "per": 1})
		part(w, "SugarWing", ws, spun)
		wings.append(w)
	return wild_finish("Sugarwing Bee", {"head": head, "wings": wings}, "sugarwing_bee", "bee")
