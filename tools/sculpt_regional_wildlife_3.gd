extends "res://tools/sculpt_regional_wildlife_2.gd"
## Regional wildlife, batch 3: Ashfall Caldera (ash, basalt and embers), Hollowmourn (the
## haunted moor) and Prismere (crystal country). Real animals' anatomy with each region's
## touch, built at a natural size and scaled to the game's size where that differs.


func build(variant: String) -> Node3D:
	root = Node3D.new()
	material.uv1_scale = Vector3.ONE * (4.0 if variant in ["prismhart"] else 7.0)
	match variant:
		"ash_moth": return _ash_moth()
		"basalt_beetle": return _basalt_beetle()
		"cinderfin_fish": return _cinderfin_fish()
		"copperback_gecko": return _copperback_gecko()
		"ember_salamander": return _ember_salamander()
		"ventwing_swift": return _ventwing_swift()
		"ashen_raven": return _ashen_raven()
		"gravemoss_snail": return _gravemoss_snail()
		"pallid_moth": return _pallid_moth()
		"chimewing_manta": return _chimewing_manta()
		"faceted_finch": return _faceted_finch()
		"geode_tortoise": return _geode_tortoise()
		"opaline_otter": return _opaline_otter()
		"prismhart": return _prismhart()
		"quartz_hare": return _quartz_hare()
	return null


# ------------------------------------------------------------------ shared

## Moves everything built so far under one node scaled by k and lifted, so an animal sculpted
## at its natural size fits the game's size for it.
func rescale(k: float, lift := Vector3.ZERO) -> void:
	var s := Node3D.new(); s.name = "Scale"
	for c in root.get_children():
		root.remove_child(c); s.add_child(c)
	root.add_child(s)
	s.scale = Vector3.ONE * k; s.position = lift


## A moth at a natural size (wing about 0.3 long), its wings painted by fore(p, u, t) and
## hind(p, u, t), where u runs across the wing fan from the leading edge and t out from the
## body. Returns the parts so each species can add its own touch.
func moth(fur: Callable, fore: Callable, hind: Callable, fore_mat: Material, hind_mat: Material, feathery := true) -> Dictionary:
	var body := Sculpt.new(); var bp := body.add_painter(fur)
	body.blob(Vector3(0, 0.0, -0.05), Vector3(0.042, 0.042, 0.056), bp, {"lat": 7, "lon": 10, "lump": 0.3})
	body.tube([Vector3(0, -0.005, -0.005), Vector3(0, -0.012, 0.06), Vector3(0, -0.02, 0.13), Vector3(0, -0.025, 0.17)], [0.035, 0.034, 0.024, 0.01], bp, {"sides": 9, "per": 2, "lump": 0.1})
	var lp := body.add_painter(func (p, n, v, w): return Color("#5a524a"))
	for side: float in [-1.0, 1.0]:
		for k in range(3):
			var at := Vector3(0.02 * side, -0.03, -0.075 + k * 0.03)
			body.tube([at, at + Vector3(0.03 * side, -0.02, -0.01 + k * 0.01), at + Vector3(0.04 * side, -0.04, 0.02 + k * 0.01)], [0.005, 0.004, 0.002], lp, {"sides": 4, "per": 1})
	part(root, "Body", body)
	var head := joint(root, "Head", Vector3(0, 0.005, -0.1))
	var hs := Sculpt.new(); var hp := hs.add_painter(fur)
	hs.blob(Vector3(0, 0.0, -0.11), Vector3(0.026, 0.024, 0.022), hp, {"lat": 6, "lon": 8, "lump": 0.2})
	var an := hs.add_painter(func (p, n, v, w): return Color("#6a5a4a").lerp(Color("#3a3028"), v))
	var tips: Array = []
	for side: float in [-1.0, 1.0]:
		var a0 := Vector3(0.01 * side, 0.015, -0.125)
		var a1 := a0 + Vector3(0.04 * side, 0.03, -0.05)
		var a2 := a0 + Vector3(0.07 * side, 0.035, -0.08)
		hs.tube([a0, a1, a2], [0.003, 0.0025, 0.0012], an, {"sides": 4, "per": 2})
		tips.append(a2)
		if feathery:
			for k in range(6):
				var t := 0.15 + k * 0.14
				var at: Vector3 = a0.lerp(a1, minf(t * 1.6, 1.0)) if t < 0.62 else a1.lerp(a2, (t - 0.62) / 0.38)
				var len := 0.014 * sin(PI * clampf(t, 0.0, 1.0)) + 0.004
				for f: float in [-1.0, 1.0]:
					hs.tube([at, at + Vector3(-f * 0.3 * side, 0, f).normalized() * len], [0.0012, 0.0005], an, {"sides": 3, "per": 1, "cap0": false, "cap1": false})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.02, -0.002, -0.122), Vector3(-0.02, -0.002, -0.122)], 0.009, Color("#1a1412"), false, Vector3(1, 0, -0.5))
	var wings: Array = []; var meshes: Array = []
	var fore_rf := func (u: float) -> float: return 1.0 + 0.08 * smoothstep(0.05, 0.2, u) * smoothstep(0.38, 0.2, u) - 0.42 * smoothstep(0.3, 1.0, u)
	var hind_rf := func (u: float) -> float: return 0.7 + 0.3 * sin(PI * clampf(u * 1.15, 0.0, 1.0))
	for side: float in [-1.0, 1.0]:
		var sh := Vector3(0.03 * side, 0.01, -0.06)
		var w := joint(root, "WingLeft" if side < 0 else "WingRight", sh)
		var hind_root := sh + Vector3(0, -0.004, 0.025)
		var hs2 := Sculpt.new(); var hp2 := hs2.add_painter(func (p, n, v, u): return hind.call(p, u, v))
		moth_sheet(hs2, hp2, hind_root, side, 0.25, 1.45, hind_rf, 0.24, 18, 7)
		meshes.append(part(w, "HindwingMembrane", hs2, hind_mat))
		var fs := Sculpt.new(); var fp := fs.add_painter(func (p, n, v, u): return fore.call(p, u, v))
		moth_sheet(fs, fp, sh + Vector3(0, 0.004, 0), side, -0.3, 1.15, fore_rf, 0.3, 20, 8)
		meshes.append(part(w, "ForewingMembrane", fs, fore_mat))
		wings.append(w)
	return {"head": head, "wings": wings, "meshes": meshes, "tips": tips, "fore_rf": fore_rf, "hind_rf": hind_rf}


## A flying bird's spread wing at a natural (songbird) size scaled by k. `prim` stretches the
## primaries (long for swifts), `fingers` spreads their tips apart like a raven's.
func bird_wing2(side: float, sh: Vector3, k: float, prim: float, chord: float, flight: Callable, covert: Callable, arm: Callable, fingers := 0.0, glass: Material = null, glass_paint := Callable()) -> Node3D:
	var w := joint(root, "LeftWing" if side < 0 else "RightWing", sh)
	var s := Sculpt.new(); var fp := s.add_painter(flight); var cp := s.add_painter(covert)
	var wrist := sh + Vector3(0.16 * side, 0.01, 0.0) * k
	var hand := sh + Vector3(0.22 * side, 0.0, 0.02) * k
	s.tube([sh, sh + Vector3(0.08 * side, 0.012, 0.025) * k, wrist, hand], [0.014 * k, 0.012 * k, 0.009 * k, 0.006 * k], s.add_painter(arm), {"sides": 6, "per": 2, "flat": 0.5, "side": Vector3.UP})
	var gs := Sculpt.new(); var gp := gs.add_painter(glass_paint) if glass_paint.is_valid() else 0
	for i in range(8):
		var t := float(i) / 7.0
		var base := wrist.lerp(hand, t)
		var dir := Vector3(side * (1.0 - t * 0.5), 0, 0.12 + t * (0.75 - fingers * 0.3))
		var length := (0.14 - absf(t - 0.3) * 0.04) * k * prim
		var width := 0.022 * k * chord * (1.0 - fingers * 0.35)
		feather(s, fp, base, dir, length, width, Vector3.UP, -0.03)
		if glass != null: feather(gs, gp, base + dir.normalized() * length * 0.65 - Vector3(0, 0.002, 0), dir, length * 0.55, width * 0.9, Vector3.UP, -0.03)
	for i in range(7):
		var t := float(i) / 6.0
		feather(s, fp, sh.lerp(wrist, 0.12 + t * 0.88), Vector3(side * 0.1, 0, 1.0), 0.1 * k * chord, 0.026 * k, Vector3.UP, -0.03)
	for i in range(7):
		var t := float(i) / 6.0
		feather(s, cp, sh.lerp(hand, 0.05 + t * 0.85) + Vector3(0, 0.006, -0.005) * k, Vector3(side * (0.2 + t * 0.3), 0, 1.0), 0.06 * k * chord, 0.026 * k, Vector3.UP, -0.02)
	part(w, "Wing", s, feather_mat)
	if glass != null: part(w, "GlassTips", gs, glass)
	return w


## A small flying bird at songbird size: body, head with bill and eyes, spread wings and a
## tail fan. Returns the parts; the caller scales it with rescale().
func flier(spec: Dictionary) -> Dictionary:
	var body := Sculpt.new(); var bp := body.add_painter(spec.coat)
	var bpts: Array = []; var bsec: Array = []
	for row in spec.body: bpts.append(row[0]); bsec.append(row[1])
	body.loft(bpts, bsec, bp, {"sides": 12, "per": 3, "cap_len": 0.7})
	part(root, "Body", body)
	var head := joint(root, "Head", spec.head_at)
	var hs := Sculpt.new(); var hp := hs.add_painter(spec.get("face", spec.coat))
	var hpts: Array = []; var hsec: Array = []
	for row in spec.head: hpts.append(row[0]); hsec.append(row[1])
	hs.loft(hpts, hsec, hp, {"sides": 12, "per": 3, "cap_len": 0.6})
	hs.tube(spec.bill, spec.bill_r, hs.add_painter(spec.bill_paint), {"sides": 7, "per": 2, "flat": 0.8, "side": Vector3.UP, "cap1": false})
	var wings: Array = []
	for side: float in [-1.0, 1.0]:
		wings.append(bird_wing2(side, Vector3(0.05 * side, spec.get("wing_y", 0.03), spec.get("wing_z", -0.04)), float(spec.get("k", 1.0)), float(spec.get("prim", 1.0)), float(spec.get("chord", 1.0)), spec.flight, spec.covert, spec.get("arm", spec.coat), float(spec.get("fingers", 0.0)), spec.get("glass", null), spec.get("glass_paint", Callable())))
	var tail := joint(root, "Tail", Vector3(0, 0.005, 0.12))
	var tl := Sculpt.new(); var tf := tl.add_painter(spec.tail_paint)
	var n: int = spec.get("tail_n", 8)
	for i in range(n):
		var t := (i - (n - 1) * 0.5) / ((n - 1) * 0.5)
		var fork: float = spec.get("fork", 0.0)
		var length: float = float(spec.get("tail_len", 0.12)) * (1.0 + fork * absf(t) - float(spec.get("wedge", 0.0)) * absf(t))
		feather(tl, tf, Vector3(t * 0.012, 0.005, 0.11), Vector3(t * float(spec.get("tail_spread", 0.22)), 0.04, 1.0), length, 0.026, Vector3.UP, 0.02)
	part(tail, "Tail", tl, feather_mat)
	return {"head": head, "head_sculpt": hs, "wings": wings, "tail": tail, "body": body}


## A lizard on the ground: low torso loft, splayed legs, five toes, a long tail chain.
func lizard(spec: Dictionary) -> Dictionary:
	var coat: Callable = spec.coat
	var toes := func (s: Sculpt, at: Vector3) -> void:
		var tp := s.add_painter(coat)
		var side := signf(at.x)
		for t in range(5):
			var a := (t - 2.0) * 0.4
			var dir := Vector3(side * sin(a + 0.6), -0.1, -cos(a + 0.6))
			s.tube([at, at + dir * 0.035], [0.006, 0.004], tp, {"sides": 4, "per": 1})
			if spec.get("pads", false): s.blob(at + dir * 0.037, Vector3.ONE * 0.007, tp, {"lat": 3, "lon": 5})
	var q := quad({"coat": coat, "face": spec.get("face", coat), "torso": spec.torso, "leg_up": Vector3.UP, "material": spec.get("material", null),
		"neck": spec.neck, "head_at": spec.head_at, "head": spec.head, "head_shape": 2.4,
		"fore": spec.fore, "fore_knee": 1, "hind": spec.hind, "hind_knee": 1, "foot": toes})
	part(root, "Body", q.body, spec.get("material", null))
	var tails := tail_chain(spec.tail, spec.tail_r, coat, spec.tail_seg, {"sides": 9})
	if spec.has("material"):
		for t: Node3D in tails:
			for m in t.get_children(): if m is MeshInstance3D: m.material_override = spec.material
	return {"q": q, "tails": tails}


# ------------------------------------------------------------------ Ashfall Caldera

## Ash Moth, from an underwing moth: forewings mottled like ash-grey bark with fine black
## zig-zag lines, hiding hindwings banded flame-orange and black. Caldera touch: the orange
## bands of its hindwings glow like embers, and its antennae end in sparks.
func _ash_moth() -> Node3D:
	var fur := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#8a8682").lerp(Color("#4a4642"), clampf(Sculpt.fbm(p * 40.0) * 0.8 + 0.2, 0.0, 1.0))
	var fore := func (p: Vector3, u: float, t: float) -> Color:
		var c := Color("#a8a49e").lerp(Color("#5a5652"), clampf(Sculpt.fbm(p * 22.0) * 0.8 + 0.1, 0.0, 1.0))
		c = c.lerp(Color("#2a2622"), smoothstep(0.012, 0.0, absf(fposmod(t * 3.2 + sin(u * 22.0) * 0.06, 1.0) - 0.5) - 0.47) * 0.8)
		return c.lerp(Color("#e8e4dc"), smoothstep(0.9, 0.98, t) * 0.4)
	var hind := func (p: Vector3, u: float, t: float) -> Color:
		var c := Color("#ff7a1e").lerp(Color("#ffb040"), smoothstep(0.3, 0.6, t))
		c = c.lerp(Color("#1a1614"), smoothstep(0.55, 0.6, t) * smoothstep(0.75, 0.7, t))
		c = c.lerp(Color("#1a1614"), smoothstep(0.86, 0.9, t))
		return c.lerp(Color("#3a3430"), smoothstep(0.22, 0.05, t))
	var hm := StandardMaterial3D.new(); hm.vertex_color_use_as_albedo = true; hm.roughness = 0.85
	hm.emission_enabled = true; hm.emission = Color("#ff5a10"); hm.emission_energy_multiplier = 0.3
	var m := moth(fur, fore, hind, null, hm, false)
	var ss := Sculpt.new(); var sp := ss.add_painter(func (p, n, v, w): return Color("#ffb040"))
	for t: Vector3 in m.tips: ss.blob(t, Vector3.ONE * 0.007, sp, {"lat": 3, "lon": 5})
	part(m.head, "AntennaSparks", ss, glow_mat(Color("#ff8a20"), 2.0))
	rescale(2.0, Vector3(0, 0.42, 0))
	return wild_finish("Ash Moth", {"head": m.head, "wings": m.wings, "wing_meshes": m.meshes}, "ash_moth", "moth")


## Basalt Beetle, from a ground beetle: long legs, a narrow pronotum, a long oval body whose
## wing cases are ridged lengthwise. Caldera touch: the ridges are dark basalt and the grooves
## between them glow with lava.
func _basalt_beetle() -> Node3D:
	var black := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#1e1c1c").lerp(Color("#4a4644"), clampf(n.y, 0.0, 1.0) * 0.35)
	var basalt := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#2a2828").lerp(Color("#4e4a48"), clampf(Sculpt.fbm(p * 18.0) * 0.6 + n.y * 0.3, 0.0, 1.0))
		return c.darkened(smoothstep(0.6, 0.9, sin(absf(p.x) * 110.0)) * 0.35)
	var body := Sculpt.new(); var bp := body.add_painter(black)
	body.loft([Vector3(0, 0.2, -0.04), Vector3(0, 0.22, -0.15), Vector3(0, 0.21, -0.24)], [Vector3(0.1, 0.06, 0.05), Vector3(0.115, 0.065, 0.055), Vector3(0.09, 0.055, 0.05)], bp, {"sides": 12, "per": 2, "shape": 2.6})
	part(root, "Body", body)
	var ec := Sculpt.new(); var ep := ec.add_painter(basalt)
	ec.loft([Vector3(0, 0.2, -0.03), Vector3(0, 0.25, 0.12), Vector3(0, 0.24, 0.32), Vector3(0, 0.19, 0.46)], [Vector3(0.13, 0.07, 0.05), Vector3(0.17, 0.1, 0.07), Vector3(0.16, 0.09, 0.07), Vector3(0.05, 0.04, 0.04)], ep, {"sides": 18, "per": 3})
	part(root, "Elytra", ec, shiny_mat(0.4))
	# Glowing lava in the grooves between the ridges.
	var ls := Sculpt.new(); var lp := ls.add_painter(func (p, n, v, w): return Color("#ff7a20"))
	var E := [[-0.03, 0.25, 0.0, 0.13], [0.12, 0.35, 0.0, 0.17], [0.32, 0.33, 0.0, 0.16], [0.46, 0.23, 0.0, 0.05]]
	for th: float in [-0.95, -0.55, -0.2, 0.2, 0.55, 0.95]:
		var pts: Array = []; var rr: Array = []
		for i in range(7):
			var z := lerpf(0.0, 0.42, float(i) / 6.0)
			var c := torso_point([[-0.03, 0.27, 0.13, 0.13], [0.12, 0.35, 0.15, 0.17], [0.32, 0.33, 0.15, 0.16], [0.46, 0.24, 0.14, 0.05]], z, th, 0.006)
			pts.append(c); rr.append(0.0065)
		ls.tube(pts, rr, lp, {"sides": 4, "per": 2})
	part(root, "LavaSeams", ls, glow_mat(Color("#ff6a10"), 1.6))
	var head := joint(root, "Head", Vector3(0, 0.2, -0.26))
	var hs := Sculpt.new(); var hp := hs.add_painter(black)
	hs.loft([Vector3(0, 0.2, -0.24), Vector3(0, 0.2, -0.3), Vector3(0, 0.185, -0.35)], [Vector3(0.065, 0.045, 0.04), Vector3(0.07, 0.045, 0.04), Vector3(0.045, 0.03, 0.03)], hp, {"sides": 10, "per": 2})
	for side: float in [-1.0, 1.0]:
		hs.tube([Vector3(0.025 * side, 0.18, -0.35), Vector3(0.05 * side, 0.175, -0.39), Vector3(0.025 * side, 0.17, -0.42)], [0.012, 0.009, 0.002], hp, {"sides": 5, "per": 2, "cap1": false})
		hs.tube([Vector3(0.05 * side, 0.21, -0.33), Vector3(0.12 * side, 0.26, -0.42), Vector3(0.2 * side, 0.27, -0.46), Vector3(0.26 * side, 0.25, -0.46)], [0.006, 0.005, 0.004, 0.003], hp, {"sides": 4, "per": 2})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.06, 0.215, -0.32), Vector3(-0.06, 0.215, -0.32)], 0.013, Color("#2a2420"), false, Vector3(1, 0.1, -0.3))
	var lg := insect_legs([[Vector3(0.07, 0.17, -0.18), Vector3(0.17, 0.2, -0.26), Vector3(0.22, 0.02, -0.36), 0.016, 0.011],
		[Vector3(0.08, 0.17, -0.06), Vector3(0.2, 0.2, -0.04), Vector3(0.28, 0.02, 0.02), 0.016, 0.011],
		[Vector3(0.08, 0.17, 0.04), Vector3(0.2, 0.2, 0.14), Vector3(0.26, 0.02, 0.32), 0.016, 0.011]], black)
	return wild_finish("Basalt Beetle", {"head": head, "legs": lg[0], "knees": lg[1]}, "basalt_beetle", "beetle")


## Cinderfin Fish, from the grayling: a slim, streamlined fish with a small head, a big sail
## of a dorsal fin, a forked tail and fine silvery-grey scales. Caldera touch: its fins burn
## at the edges like embers, and glowing cracks run along its flanks.
func _cinderfin_fish() -> Node3D:
	var scales := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#6a7078").lerp(Color("#262c34"), smoothstep(0.1, 0.7, n.y))
		c = c.lerp(Color("#c8c8c4"), smoothstep(-0.2, -0.7, n.y))
		c = c.darkened(smoothstep(0.75, 0.95, Sculpt.noise(p * 70.0)) * 0.35 * smoothstep(-0.2, 0.4, n.y))
		return c.lerp(Color("#ff9a40"), smoothstep(0.008, 0.0, absf(p.y - 0.31)) * smoothstep(0.5, 0.85, absf(n.x)) * 0.8)
	var fin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#3a3438").lerp(Color("#ff6a1a"), smoothstep(0.45, 0.95, v)).lerp(Color("#ffd070"), smoothstep(0.85, 1.0, v))
	var body := Sculpt.new(); var bp := body.add_painter(scales)
	body.loft([Vector3(0, 0.3, 0.3), Vector3(0, 0.3, 0.15), Vector3(0, 0.3, -0.05), Vector3(0, 0.3, -0.2)], [Vector3(0.025, 0.035, 0.035), Vector3(0.05, 0.08, 0.07), Vector3(0.065, 0.1, 0.09), Vector3(0.055, 0.08, 0.075)], bp, {"sides": 14, "per": 3})
	var fins := Sculpt.new(); var fp := fins.add_painter(fin)
	# The sail: a tall dorsal fin, and the small fins under the body.
	fins.tube([Vector3(0, 0.39, -0.12), Vector3(0, 0.5, -0.06), Vector3(0, 0.52, 0.04), Vector3(0, 0.45, 0.14), Vector3(0, 0.39, 0.16)], [0.02, 0.06, 0.07, 0.04, 0.005], fp, {"sides": 6, "per": 3, "flat": 0.06, "side": Vector3.RIGHT})
	for side: float in [-1.0, 1.0]:
		fins.tube([Vector3(0.05 * side, 0.25, -0.14), Vector3(0.1 * side, 0.22, -0.1), Vector3(0.13 * side, 0.2, -0.05)], [0.02, 0.025, 0.004], fp, {"sides": 5, "per": 2, "flat": 0.1, "side": Vector3.UP})
		fins.tube([Vector3(0.03 * side, 0.21, 0.04), Vector3(0.05 * side, 0.17, 0.08)], [0.015, 0.004], fp, {"sides": 5, "per": 2, "flat": 0.1, "side": Vector3(side, 0, 0)})
	fins.tube([Vector3(0, 0.22, 0.14), Vector3(0, 0.17, 0.2)], [0.018, 0.004], fp, {"sides": 5, "per": 2, "flat": 0.08, "side": Vector3.RIGHT})
	var fm := StandardMaterial3D.new(); fm.vertex_color_use_as_albedo = true; fm.roughness = 0.55; fm.emission_enabled = true; fm.emission = Color("#ff5a10"); fm.emission_energy_multiplier = 0.25; fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	part(root, "Body", body, shiny_mat(0.4))
	part(root, "Fins", fins, fm)
	var head := joint(root, "Head", Vector3(0, 0.3, -0.2))
	var hs := Sculpt.new(); var hp := hs.add_painter(scales)
	hs.loft([Vector3(0, 0.3, -0.18), Vector3(0, 0.3, -0.27), Vector3(0, 0.29, -0.34)], [Vector3(0.055, 0.075, 0.07), Vector3(0.045, 0.06, 0.055), Vector3(0.02, 0.025, 0.025)], hp, {"sides": 12, "per": 2})
	part(head, "Head", hs, shiny_mat(0.3))
	eyes(head, [Vector3(0.036, 0.315, -0.27), Vector3(-0.036, 0.315, -0.27)], 0.014, Color("#e8a040"), false, Vector3(1, 0, -0.2))
	var tail := joint(root, "Tail", Vector3(0, 0.3, 0.26))
	var ts := Sculpt.new(); var tp := ts.add_painter(fin)
	for lobe: float in [-1.0, 1.0]:
		ts.tube([Vector3(0, 0.3, 0.26), Vector3(0, 0.3 + lobe * 0.05, 0.34), Vector3(0, 0.3 + lobe * 0.11, 0.42)], [0.02, 0.035, 0.004], tp, {"sides": 5, "per": 2, "flat": 0.08, "side": Vector3.RIGHT})
	part(tail, "Caudal", ts, fm)
	return wild_finish("Cinderfin Fish", {"head": head, "tails": [tail]}, "cinderfin_fish", "fish")


## Copperback Gecko, from the leopard gecko: a big head with lidded eyes, a thick body with
## a bumpy skin of tiny tubercles, slender toes and a fat carrot-shaped tail. Caldera touch:
## its back is polished copper, spotted with green verdigris.
func _copperback_gecko() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#c87a3a").lerp(Color("#8a4a22"), clampf(Sculpt.fbm(p * 14.0) * 0.6, 0.0, 1.0))
		c = c.lerp(Color("#3a9a7a"), smoothstep(0.68, 0.78, Sculpt.noise(p * 26.0)) * smoothstep(0.2, 0.6, n.y))
		c = c.lerp(Color("#3a1e10"), smoothstep(0.62, 0.72, Sculpt.noise(p * 38.0 + Vector3(5, 2, 1))) * smoothstep(0.0, 0.5, n.y) * 0.8)
		c = c.darkened(smoothstep(0.75, 0.95, Sculpt.noise(p * 140.0)) * 0.2)
		return c.lerp(Color("#f0e0c8"), smoothstep(-0.3, -0.75, n.y))
	var cu := StandardMaterial3D.new(); cu.vertex_color_use_as_albedo = true; cu.metallic = 0.55; cu.roughness = 0.35
	var g := lizard({"coat": coat, "material": cu,
		"torso": [[0.28, 0.13, 0.04, 0.06], [0.2, 0.15, 0.03, 0.09], [0.05, 0.16, 0.03, 0.11], [-0.1, 0.16, 0.03, 0.1], [-0.22, 0.15, 0.05, 0.08]],
		"neck": [[Vector3(0, 0.1, -0.22), Vector3(0.07, 0.05, 0.05)], [Vector3(0, 0.11, -0.3), Vector3(0.065, 0.048, 0.045)]],
		"head_at": Vector3(0, 0.11, -0.32),
		"head": [[Vector3(0, 0.12, -0.3), Vector3(0.07, 0.05, 0.045)], [Vector3(0, 0.125, -0.36), Vector3(0.078, 0.052, 0.045)], [Vector3(0, 0.11, -0.43), Vector3(0.05, 0.035, 0.035)], [Vector3(0, 0.1, -0.47), Vector3(0.025, 0.02, 0.022)]],
		"fore": [[Vector3(0.08, 0.08, -0.17), Vector3(0.026, 0.024, 0.024)], [Vector3(0.15, 0.08, -0.2), Vector3(0.019, 0.017, 0.017)], [Vector3(0.18, 0.02, -0.22), Vector3(0.014, 0.012, 0.012)]],
		"hind": [[Vector3(0.08, 0.08, 0.18), Vector3(0.03, 0.026, 0.026)], [Vector3(0.16, 0.08, 0.2), Vector3(0.021, 0.019, 0.019)], [Vector3(0.19, 0.02, 0.24), Vector3(0.015, 0.012, 0.012)]],
		"tail": [Vector3(0, 0.09, 0.27), Vector3(0, 0.08, 0.38), Vector3(0, 0.07, 0.5), Vector3(0, 0.05, 0.62), Vector3(0, 0.04, 0.72)], "tail_r": [0.06, 0.065, 0.05, 0.028, 0.008], "tail_seg": [[0, 2], [2, 4]]})
	var q: Dictionary = g.q
	var head: Node3D = q.head
	part(head, "Head", q.head_sculpt, cu)
	eyes(head, [Vector3(0.066, 0.145, -0.38), Vector3(-0.066, 0.145, -0.38)], 0.02, Color("#d8b890"), true, Vector3(1, 0.2, -0.3))
	return wild_finish("Copperback Gecko", {"head": head, "legs": q.legs, "knees": q.knees, "tails": g.tails}, "copperback_gecko", "lizard")


## Ember Salamander, from the fire salamander: a stout, glossy black body, a broad head with
## bulging glands behind the eyes, short sturdy legs, a long rounded tail, splashed with
## bright blotches. Caldera touch: the blotches glow like embers, hottest at the tail tip.
func _ember_salamander() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#141214").lerp(Color("#3a3438"), clampf(n.y, 0.0, 1.0) * 0.3)
	var wet := shiny_mat(0.18)
	var T := [[0.3, 0.12, 0.04, 0.05], [0.2, 0.14, 0.03, 0.075], [0.05, 0.15, 0.03, 0.09], [-0.1, 0.15, 0.03, 0.09], [-0.22, 0.14, 0.05, 0.075]]
	var g := lizard({"coat": coat, "material": wet, "torso": T,
		"neck": [[Vector3(0, 0.1, -0.22), Vector3(0.068, 0.045, 0.045)], [Vector3(0, 0.1, -0.3), Vector3(0.07, 0.045, 0.04)]],
		"head_at": Vector3(0, 0.1, -0.32),
		"head": [[Vector3(0, 0.11, -0.3), Vector3(0.075, 0.048, 0.042)], [Vector3(0, 0.11, -0.36), Vector3(0.072, 0.045, 0.04)], [Vector3(0, 0.1, -0.42), Vector3(0.048, 0.032, 0.03)], [Vector3(0, 0.095, -0.45), Vector3(0.025, 0.018, 0.02)]],
		"fore": [[Vector3(0.07, 0.07, -0.16), Vector3(0.03, 0.026, 0.026)], [Vector3(0.13, 0.07, -0.19), Vector3(0.022, 0.02, 0.02)], [Vector3(0.16, 0.015, -0.21), Vector3(0.017, 0.013, 0.013)]],
		"hind": [[Vector3(0.07, 0.07, 0.18), Vector3(0.032, 0.028, 0.028)], [Vector3(0.14, 0.07, 0.2), Vector3(0.023, 0.021, 0.021)], [Vector3(0.17, 0.015, 0.23), Vector3(0.017, 0.013, 0.013)]],
		"tail": [Vector3(0, 0.08, 0.29), Vector3(0, 0.07, 0.42), Vector3(0, 0.06, 0.56), Vector3(0, 0.05, 0.68), Vector3(0, 0.04, 0.76)], "tail_r": [0.045, 0.04, 0.03, 0.02, 0.006], "tail_seg": [[0, 2], [2, 4]]})
	var q: Dictionary = g.q
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	for side: float in [-1.0, 1.0]: hs.blob(Vector3(0.05 * side, 0.135, -0.31), Vector3(0.028, 0.02, 0.035), hp, {"lat": 4, "lon": 7})
	part(head, "Head", hs, wet)
	eyes(head, [Vector3(0.05, 0.135, -0.37), Vector3(-0.05, 0.135, -0.37)], 0.014, Color("#1a1412"), false, Vector3(1, 0.3, -0.3))
	# The ember blotches: glowing splashes across the head, back and tail.
	var em := Sculpt.new(); var ep := em.add_painter(func (p, n, v, w): return Color("#ffa030"))
	for i in range(14):
		var z := lerpf(-0.18, 0.26, float(i) / 13.0)
		var th := (0.5 if i % 2 == 0 else -0.5) + Sculpt.noise(Vector3(i, 2, 0)) * 0.4
		var at := torso_point(T, z, th, -0.004)
		var nrm := Vector3(sin(th), cos(th), 0).normalized()
		var b := Basis(nrm.cross(Vector3.FORWARD).normalized(), nrm, nrm.cross(Vector3.FORWARD).normalized().cross(nrm)).orthonormalized()
		em.blob(at, Vector3(0.022, 0.008, 0.03) * (0.8 + 0.4 * absf(Sculpt.noise(Vector3(i, 7, 1)))), ep, {"lat": 3, "lon": 7, "basis": b})
	part(root, "EmberBlotches", em, glow_mat(Color("#ff7a18"), 1.3))
	var hb := Sculpt.new(); var hbp := hb.add_painter(func (p, n, v, w): return Color("#ffa030"))
	for side: float in [-1.0, 1.0]: hb.blob(Vector3(0.05 * side, 0.152, -0.31), Vector3(0.02, 0.008, 0.026), hbp, {"lat": 3, "lon": 6})
	part(head, "EmberBrows", hb, glow_mat(Color("#ff7a18"), 1.3))
	var tip := Sculpt.new(); var tpp := tip.add_painter(func (p, n, v, w): return Color("#ffc060"))
	tip.blob(Vector3(0, 0.045, 0.74), Vector3(0.014, 0.014, 0.03), tpp, {"lat": 4, "lon": 6})
	part(g.tails[-1], "EmberTip", tip, glow_mat(Color("#ff8a20"), 2.0))
	return wild_finish("Ember Salamander", {"head": head, "legs": q.legs, "knees": q.knees, "tails": g.tails}, "ember_salamander", "lizard")


## Ventwing Swift, from the common swift: a sooty, cigar-shaped body, a pale throat, long
## sickle wings and a short forked tail. Caldera touch: heat shimmers off its wing tips, which
## glow like the vents it rides.
func _ventwing_swift() -> Node3D:
	var soot := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#3a3634").lerp(Color("#1e1c1c"), clampf(n.y * 0.5 + 0.3, 0.0, 1.0))
	var face := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#2a2826").lerp(Color("#d8d0c4"), smoothstep(0.05, 0.03, p.y) * smoothstep(-0.12, -0.15, p.z))
	var b := flier({"coat": soot, "face": face, "flight": func (p, n, v, w): return Color("#2a2826").lerp(Color("#141212"), v),
		"covert": func (p, n, v, w): return Color("#3a3634"), "tail_paint": func (p, n, v, w): return Color("#262422"),
		"body": [[Vector3(0, 0.0, 0.13), Vector3(0.02, 0.02, 0.02)], [Vector3(0, 0.0, 0.05), Vector3(0.05, 0.048, 0.05)], [Vector3(0, 0.005, -0.04), Vector3(0.055, 0.052, 0.055)], [Vector3(0, 0.02, -0.09), Vector3(0.045, 0.045, 0.045)]],
		"head_at": Vector3(0, 0.035, -0.1),
		"head": [[Vector3(0, 0.04, -0.09), Vector3(0.04, 0.038, 0.038)], [Vector3(0, 0.042, -0.12), Vector3(0.043, 0.04, 0.04)], [Vector3(0, 0.035, -0.15), Vector3(0.026, 0.024, 0.024)]],
		"bill": [Vector3(0, 0.035, -0.155), Vector3(0, 0.03, -0.17)], "bill_r": [0.008, 0.002], "bill_paint": func (p, n, v, w): return Color("#141212"),
		"k": 1.2, "prim": 2.0, "chord": 0.7, "tail_n": 6, "tail_len": 0.08, "fork": 0.7, "tail_spread": 0.1,
		"glass": glow_mat(Color("#ff9a40"), 1.0, 0.55), "glass_paint": func (p, n, v, w): return Color("#ffb060").lerp(Color("#ff5a10"), v)})
	part(b.head, "Head", b.head_sculpt)
	eyes(b.head, [Vector3(0.032, 0.052, -0.125), Vector3(-0.032, 0.052, -0.125)], 0.01, Color("#0c0a0a"), false, Vector3(1, 0, -0.4))
	rescale(1.8, Vector3(0, 0.45, 0))
	return wild_finish("Ventwing Swift", {"head": b.head, "wings": b.wings, "tails": [b.tail]}, "ventwing_swift", "bird")


# ------------------------------------------------------------------ Hollowmourn

## Ashen Raven, from the common raven: big and glossy black with a purple sheen, a heavy
## arched bill, shaggy throat feathers, broad fingered wings and a wedge-shaped tail.
## Hollowmourn touch: its feathers are edged in ash grey, its eyes glow a pale, ghostly blue,
## and wisps of grey smoke trail from its wing fingers.
func _ashen_raven() -> Node3D:
	var black := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#141218").lerp(Color("#3a3048"), smoothstep(0.3, 0.9, n.y) * 0.5)
	var feather_black := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#141218").lerp(Color("#8a8884"), smoothstep(0.82, 0.98, v) * 0.8)
	var b := flier({"coat": black, "flight": feather_black, "covert": feather_black, "tail_paint": feather_black, "arm": black,
		"body": [[Vector3(0, 0.0, 0.13), Vector3(0.025, 0.025, 0.025)], [Vector3(0, 0.0, 0.05), Vector3(0.062, 0.06, 0.065)], [Vector3(0, 0.005, -0.04), Vector3(0.07, 0.066, 0.072)], [Vector3(0, 0.025, -0.1), Vector3(0.055, 0.058, 0.06)]],
		"head_at": Vector3(0, 0.05, -0.12),
		"head": [[Vector3(0, 0.055, -0.11), Vector3(0.045, 0.045, 0.045)], [Vector3(0, 0.06, -0.14), Vector3(0.046, 0.044, 0.044)], [Vector3(0, 0.055, -0.175), Vector3(0.03, 0.03, 0.03)]],
		"bill": [Vector3(0, 0.058, -0.175), Vector3(0, 0.055, -0.22), Vector3(0, 0.042, -0.26)], "bill_r": [0.02, 0.012, 0.002], "bill_paint": func (p, n, v, w): return Color("#1a181c"),
		"k": 1.6, "prim": 1.25, "chord": 1.2, "fingers": 1.0, "tail_n": 10, "tail_len": 0.15, "wedge": 0.3, "tail_spread": 0.3,
		"glass": glow_mat(Color("#b8b8c0"), 0.5, 0.35), "glass_paint": func (p, n, v, w): return Color("#e0e0e8").lerp(Color("#80808a"), v)})
	var hs: Sculpt = b.head_sculpt
	# Shaggy throat hackles.
	var hk := hs.add_painter(black)
	for i in range(6):
		var x := (i - 2.5) * 0.012
		hs.crystal(Vector3(x, 0.02, -0.12), Vector3(x * 2.0, -0.6, 0.4), 0.05, 0.01, hk, 3)
	part(b.head, "Head", hs)
	var es := Sculpt.new(); var ep := es.add_painter(func (p, n, v, w): return Color("#c8e8ff"))
	for side: float in [-1.0, 1.0]: es.blob(Vector3(0.04 * side, 0.07, -0.15), Vector3.ONE * 0.009, ep, {"lat": 4, "lon": 6})
	part(b.head, "GhostEyes", es, glow_mat(Color("#a8d8ff"), 2.0))
	rescale(2.6, Vector3(0, 0.5, 0))
	return wild_finish("Ashen Raven", {"head": b.head, "wings": b.wings, "tails": [b.tail]}, "ashen_raven", "bird")


## Gravemoss Snail, from the Roman snail: a big, globe-shaped spiral shell banded in browns,
## a long grey foot with a wrinkled skin, two long eye stalks and two short feelers.
## Hollowmourn touch: graveyard moss grows over its shell, with little ghost-light mushrooms
## glowing pale blue in it.
func _gravemoss_snail() -> Node3D:
	var skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#8a8478").lerp(Color("#5a5448"), clampf(Sculpt.noise(p * 60.0) * 0.6 + n.y * 0.3, 0.0, 1.0))
	var foot := Sculpt.new(); var fp := foot.add_painter(skin)
	foot.loft([Vector3(0, 0.035, 0.32), Vector3(0, 0.045, 0.18), Vector3(0, 0.055, -0.05), Vector3(0, 0.07, -0.28), Vector3(0, 0.1, -0.38)], [Vector3(0.03, 0.02, 0.02), Vector3(0.08, 0.04, 0.035), Vector3(0.1, 0.05, 0.045), Vector3(0.085, 0.05, 0.05), Vector3(0.06, 0.05, 0.05)], fp, {"sides": 14, "per": 3, "lump": 0.08, "lump_freq": 20.0})
	part(root, "Foot", foot)
	# The shell: a tube coiled in a tightening spiral, rising in a low helix.
	var shell := Sculpt.new()
	var sp := shell.add_painter(func (p, n, v, w):
		var c := Color("#a8885a").lerp(Color("#6a4e30"), smoothstep(0.4, 0.8, sin(v * 70.0) * 0.5 + 0.5) * 0.6)
		var grow := smoothstep(0.55, 0.85, n.y + Sculpt.fbm(p * 9.0) * 0.5) * smoothstep(0.3, 0.38, p.y)
		return c.lerp(moss_color(p), grow))
	var pts: Array = []; var rr: Array = []
	for i in range(34):
		var th := float(i) / 33.0 * 5.0 * PI
		var R := 0.15 * exp(-0.11 * th)
		var r := 0.56 * R
		pts.append(Vector3(0.075 * th / TAU, 0.22 + sin(th) * R, 0.05 + cos(th) * R)); rr.append(r)
	shell.tube(pts, rr, sp, {"sides": 12, "per": 1, "cap0": true})
	part(root, "Shell", shell)
	var ms := Sculpt.new(); var mp := ms.add_painter(moss)
	moss_clump(ms, mp, Vector3(0.02, 0.4, 0.04), 0.06, 4)
	hanging(ms, ms.add_painter(func (p, n, v, w): return Color("#4c6a2a").lerp(Color("#7a9a44"), v)), [Vector3(0.1, 0.33, 0.12), Vector3(0.11, 0.3, -0.06), Vector3(-0.1, 0.32, 0.1)], 0.08, 0.01)
	part(root, "Moss", ms)
	var gs := Sculpt.new(); var stem := gs.add_painter(func (p, n, v, w): return Color("#c8d8e8")); var capp := gs.add_painter(func (p, n, v, w): return Color("#b8e0ff").lerp(Color("#ffffff"), clampf(n.y, 0.0, 1.0)))
	for m in [[Vector3(0.04, 0.41, 0.07), 0.06], [Vector3(-0.02, 0.42, 0.02), 0.045], [Vector3(0.02, 0.4, -0.04), 0.035]]:
		var at: Vector3 = m[0]; var size: float = m[1]
		gs.tube([at, at + Vector3(0, size * 0.7, 0)], [size * 0.12, size * 0.09], stem, {"sides": 5})
		mushroom_cap(gs, capp, at + Vector3(0, size * 0.7, 0), size * 0.9, Basis.IDENTITY)
	part(root, "GhostLights", gs, glow_mat(Color("#9ad0ff"), 1.4))
	var head := joint(root, "Head", Vector3(0, 0.1, -0.38))
	var hs := Sculpt.new(); var hp := hs.add_painter(skin)
	for side: float in [-1.0, 1.0]:
		hs.tube([Vector3(0.025 * side, 0.13, -0.38), Vector3(0.04 * side, 0.22, -0.42), Vector3(0.05 * side, 0.29, -0.44)], [0.012, 0.008, 0.006], hp, {"sides": 6, "per": 2})
		hs.blob(Vector3(0.05 * side, 0.295, -0.445), Vector3.ONE * 0.012, hs.add_painter(func (p, n, v, w): return Color("#1a1614")), {"lat": 4, "lon": 6})
		hs.tube([Vector3(0.03 * side, 0.09, -0.42), Vector3(0.045 * side, 0.08, -0.47)], [0.008, 0.005], hp, {"sides": 5, "per": 2})
	part(head, "Head", hs)
	return wild_finish("Gravemoss Snail", {"head": head}, "gravemoss_snail", "snail")


## Pallid Moth, from the white ermine moth: a fluffy white thorax, a yellow body spotted
## black, feathery antennae and white wings scattered with small black dots. Hollowmourn
## touch: the wings are pale as a ghost, glowing faintly blue at their edges.
func _pallid_moth() -> Node3D:
	var fur := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#f4f2ec").lerp(Color("#d8d4cc"), clampf(Sculpt.fbm(p * 40.0) * 0.6, 0.0, 1.0))
		return c.lerp(Color("#e8c848"), smoothstep(0.01, 0.04, p.z) * 0.8).lerp(Color("#1a1614"), smoothstep(0.03, 0.05, p.z) * smoothstep(0.8, 0.92, Sculpt.noise(p * 90.0)))
	var dots := func (p: Vector3, u: float, t: float) -> Color:
		var c := Color("#f6f6f2").lerp(Color("#c8e0f0"), smoothstep(0.75, 1.0, t) * 0.8)
		return c.lerp(Color("#1a1818"), smoothstep(0.8, 0.86, Sculpt.noise(p * 70.0)) * smoothstep(0.2, 0.35, t))
	var wm := StandardMaterial3D.new(); wm.vertex_color_use_as_albedo = true; wm.roughness = 0.9
	wm.emission_enabled = true; wm.emission = Color("#a8d0ff"); wm.emission_energy_multiplier = 0.2
	var m := moth(fur, dots, dots, wm, wm, true)
	rescale(2.0, Vector3(0, 0.42, 0))
	return wild_finish("Pallid Moth", {"head": m.head, "wings": m.wings, "wing_meshes": m.meshes}, "pallid_moth", "moth")


# ------------------------------------------------------------------ Prismere

## Chimewing Manta, from the manta ray: a broad diamond of a body with long pointed wings,
## two rolled horn-like fins either side of the wide mouth, gill slits underneath and a thin
## whip tail; dark above with pale shoulder patches, white below. Prismere touch: crystal
## chimes hang along the trailing edge of each wing and glow as they ring.
func _chimewing_manta() -> Node3D:
	var skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#26303e").lerp(Color("#3a4a5e"), clampf(Sculpt.fbm(p * 8.0) * 0.6, 0.0, 1.0))
		c = c.lerp(Color("#d8dce0"), smoothstep(0.1, -0.3, n.y))
		return c.lerp(Color("#c8ccd0"), smoothstep(0.2, 0.5, n.y) * smoothstep(0.12, 0.06, Vector2(absf(p.x) - 0.18, p.z + 0.05).length()))
	var body := Sculpt.new(); var bp := body.add_painter(skin)
	body.loft([Vector3(0, 0.0, 0.28), Vector3(0, 0.0, 0.1), Vector3(0, 0.0, -0.1), Vector3(0, 0.0, -0.24)], [Vector3(0.06, 0.03, 0.025), Vector3(0.2, 0.06, 0.04), Vector3(0.2, 0.06, 0.045), Vector3(0.14, 0.04, 0.035)], bp, {"sides": 14, "per": 3})
	for side: float in [-1.0, 1.0]:
		body.tube([Vector3(0.1 * side, 0.0, -0.24), Vector3(0.13 * side, 0.01, -0.33), Vector3(0.12 * side, 0.03, -0.38)], [0.03, 0.025, 0.012], bp, {"sides": 6, "per": 2, "flat": 0.4, "side": Vector3.UP})
	var gill := body.add_painter(func (p, n, v, w): return Color("#8a8e94"))
	for side: float in [-1.0, 1.0]:
		for i in range(5):
			body.blob(Vector3(0.12 * side, -0.04, -0.12 + i * 0.03), Vector3(0.025, 0.003, 0.004), gill, {"lat": 2, "lon": 5})
	part(root, "Body", body)
	var head := joint(root, "Head", Vector3(0, 0.0, -0.22))
	var hs := Sculpt.new(); var hp := hs.add_painter(skin)
	hs.loft([Vector3(0, -0.005, -0.2), Vector3(0, -0.01, -0.27)], [Vector3(0.12, 0.035, 0.03), Vector3(0.1, 0.02, 0.02)], hp, {"sides": 10, "per": 2})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.115, 0.01, -0.24), Vector3(-0.115, 0.01, -0.24)], 0.012, Color("#1a1e24"), false, Vector3(1, 0, -0.2))
	var wings: Array = []; var meshes: Array = []
	var chime := glow_mat(Color("#c8f0ff"), 1.2, 0.75)
	for side: float in [-1.0, 1.0]:
		var sh := Vector3(0.18 * side, 0.0, -0.02)
		var w := joint(root, "WingLeft" if side < 0 else "WingRight", sh)
		var ws := Sculpt.new(); var wp := ws.add_painter(skin)
		ws.tube([sh, sh + Vector3(0.2 * side, 0.02, 0.03), sh + Vector3(0.42 * side, 0.03, 0.1), sh + Vector3(0.6 * side, 0.02, 0.2)], [0.2, 0.15, 0.08, 0.004], wp, {"sides": 8, "per": 3, "flat": 0.12, "side": Vector3.UP, "cap1": false})
		meshes.append(part(w, "Wing", ws))
		var cs := Sculpt.new(); var cp := cs.add_painter(func (p, n, v, w2): return Color("#e0f8ff").lerp(Color("#b8a8ff"), v))
		for i in range(4):
			var t := 0.2 + i * 0.2
			var edge: Vector3 = sh.lerp(sh + Vector3(0.6 * side, 0.02, 0.2), t) + Vector3(0, -0.01, 0.16 * (1.0 - t) + 0.02)
			cs.crystal(edge, Vector3(0, -1, 0.15), 0.09 - t * 0.04, 0.012, cp, 6)
		part(w, "Chimes", cs, chime)
		wings.append(w)
	var tail := joint(root, "Tail", Vector3(0, 0.0, 0.26))
	var ts := Sculpt.new(); var tp := ts.add_painter(skin)
	ts.tube([Vector3(0, 0.0, 0.26), Vector3(0, 0.01, 0.4), Vector3(0, 0.0, 0.58)], [0.015, 0.008, 0.002], tp, {"sides": 5, "per": 2})
	part(tail, "Tail", ts)
	rescale(1.5, Vector3(0, 0.35, 0))
	return wild_finish("Chimewing Manta", {"head": head, "wings": wings, "wing_meshes": meshes, "tails": [tail]}, "chimewing_manta", "manta")


## Faceted Finch, from the European goldfinch: a red face ringed in black and white, a
## buff-brown back, black wings with a broad golden bar, a forked black tail with white spots
## and a pale conical bill. Prismere touch: the tips of its flight feathers are clear,
## faceted crystal that catches the light.
func _faceted_finch() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#b89a7a").lerp(Color("#f0e8dc"), smoothstep(-0.2, -0.7, n.y))
	var face := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#f4f0ea")
		c = c.lerp(Color("#141212"), smoothstep(-0.12, -0.1, p.z) * smoothstep(0.08, 0.1, p.y))
		return c.lerp(Color("#d42a24"), smoothstep(-0.14, -0.16, p.z) * smoothstep(0.05, 0.065, p.y))
	var flight := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#141212").lerp(Color("#f0c420"), smoothstep(0.15, 0.25, v) * smoothstep(0.5, 0.4, v)).lerp(Color("#f4f0ea"), smoothstep(0.88, 0.95, v))
	var b := flier({"coat": coat, "face": face, "flight": flight, "covert": func (p, n, v, w): return Color("#141212").lerp(Color("#f0c420"), smoothstep(0.4, 0.8, v)),
		"tail_paint": func (p, n, v, w): return Color("#141212").lerp(Color("#f4f0ea"), smoothstep(0.8, 0.9, v) * 0.8), "arm": func (p, n, v, w): return Color("#141212"),
		"body": [[Vector3(0, 0.005, 0.13), Vector3(0.028, 0.028, 0.028)], [Vector3(0, 0.0, 0.05), Vector3(0.062, 0.06, 0.066)], [Vector3(0, 0.0, -0.03), Vector3(0.068, 0.066, 0.07)], [Vector3(0, 0.025, -0.08), Vector3(0.055, 0.055, 0.055)]],
		"head_at": Vector3(0, 0.07, -0.1),
		"head": [[Vector3(0, 0.075, -0.09), Vector3(0.042, 0.042, 0.042)], [Vector3(0, 0.08, -0.12), Vector3(0.045, 0.043, 0.043)], [Vector3(0, 0.075, -0.15), Vector3(0.03, 0.028, 0.028)]],
		"bill": [Vector3(0, 0.072, -0.155), Vector3(0, 0.068, -0.19)], "bill_r": [0.016, 0.002], "bill_paint": func (p, n, v, w): return Color("#e8d8c8"),
		"k": 1.0, "prim": 1.1, "chord": 1.0, "tail_n": 8, "tail_len": 0.11, "fork": 0.4,
		"glass": glass_mat(Color("#e8f8ff"), 0.55, 0.6), "glass_paint": func (p, n, v, w): return Color("#ffffff").lerp(Color("#c8b8ff"), v)})
	part(b.head, "Head", b.head_sculpt)
	eyes(b.head, [Vector3(0.033, 0.088, -0.13), Vector3(-0.033, 0.088, -0.13)], 0.0095, Color("#0c0a0a"), false, Vector3(1, 0, -0.5))
	rescale(1.7, Vector3(0, 0.45, 0))
	return wild_finish("Faceted Finch", {"head": b.head, "wings": b.wings, "tails": [b.tail]}, "faceted_finch", "bird")


## Geode Tortoise, from the leopard tortoise: a tall dome of a shell, column legs with heavy
## scales, a beaked head on a wrinkled neck. Prismere touch: its shell is cracked open along
## the top like a geode, lined with violet crystal points.
func _geode_tortoise() -> Node3D:
	var skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#8a7a62").lerp(Color("#5a4c3c"), clampf(Sculpt.noise(p * 70.0) * 0.6 + n.y * 0.3, 0.0, 1.0))
	var stone := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#8a8478").lerp(Color("#5a564e"), clampf(Sculpt.fbm(p * 9.0) * 0.7 + 0.15, 0.0, 1.0))
		var q := Vector2(p.x, p.z) / 0.17
		var cell := Vector2(roundf(q.x), roundf(q.y + 0.5 * fposmod(roundf(q.x), 2.0)) - 0.5 * fposmod(roundf(q.x), 2.0))
		return c.lerp(Color("#2e2a26"), smoothstep(0.4, 0.5, (q - cell).length())).lerp(Color("#a8a090"), smoothstep(0.25, 0.0, (q - cell).length()) * 0.3)
	var claws := func (s: Sculpt, at: Vector3) -> void:
		var cp := s.add_painter(func (p, n, v, w): return Color("#3a3028"))
		for t in range(4): s.crystal(at + Vector3((t - 1.5) * 0.018, 0.0, -0.035), Vector3(0, -0.3, -1), 0.022, 0.008, cp, 4)
	var q := quad({"coat": skin, "torso": [[0.25, 0.22, 0.1, 0.18], [0.0, 0.24, 0.09, 0.24], [-0.25, 0.22, 0.1, 0.18]], "leg_up": Vector3.FORWARD,
		"neck": [[Vector3(0, 0.17, -0.3), Vector3(0.06, 0.055, 0.055)], [Vector3(0, 0.2, -0.4), Vector3(0.05, 0.048, 0.048)], [Vector3(0, 0.22, -0.46), Vector3(0.045, 0.045, 0.045)]],
		"head_at": Vector3(0, 0.22, -0.44),
		"head": [[Vector3(0, 0.23, -0.45), Vector3(0.05, 0.048, 0.048)], [Vector3(0, 0.235, -0.5), Vector3(0.055, 0.05, 0.05)], [Vector3(0, 0.22, -0.55), Vector3(0.035, 0.032, 0.034)]],
		"fore": [[Vector3(0.18, 0.18, -0.24), Vector3(0.06, 0.06, 0.06)], [Vector3(0.25, 0.12, -0.3), Vector3(0.055, 0.055, 0.055)], [Vector3(0.26, 0.03, -0.3), Vector3(0.05, 0.05, 0.05)]],
		"fore_knee": 1,
		"hind": [[Vector3(0.18, 0.18, 0.24), Vector3(0.065, 0.065, 0.065)], [Vector3(0.22, 0.11, 0.29), Vector3(0.06, 0.06, 0.06)], [Vector3(0.22, 0.03, 0.29), Vector3(0.055, 0.055, 0.055)]],
		"hind_knee": 1, "foot": claws})
	var shell: Sculpt = q.body
	var sp := shell.add_painter(stone)
	shell.blob(Vector3(0, 0.22, 0.0), Vector3(0.3, 0.3, 0.38), sp, {"lat": 16, "lon": 24})
	shell.tube([Vector3(0, 0.15, -0.36), Vector3(0.27, 0.15, -0.24), Vector3(0.32, 0.14, 0.02), Vector3(0.28, 0.14, 0.28), Vector3(0, 0.14, 0.4), Vector3(-0.28, 0.14, 0.28), Vector3(-0.32, 0.14, 0.02), Vector3(-0.27, 0.15, -0.24), Vector3(0, 0.15, -0.36)], [0.04, 0.04, 0.04, 0.04, 0.04, 0.04, 0.04, 0.04, 0.04], sp, {"sides": 6, "per": 3, "flat": 0.4, "side": Vector3.UP})
	part(root, "Shell", shell)
	# The geode: a crack along the top of the dome, lined with violet crystal points.
	var gs := Sculpt.new(); var gp := gs.add_painter(func (p, n, v, w): return Color("#b890ff").lerp(Color("#f0e0ff"), v))
	var rim := gs.add_painter(func (p, n, v, w): return Color("#e8e0d8"))
	gs.loft([Vector3(0, 0.5, -0.18), Vector3(0, 0.52, 0.0), Vector3(0, 0.5, 0.18)], [Vector3(0.05, 0.02, 0.02), Vector3(0.09, 0.025, 0.025), Vector3(0.05, 0.02, 0.02)], rim, {"sides": 10, "per": 2})
	for i in range(16):
		var z := lerpf(-0.15, 0.15, float(i) / 15.0)
		var x := Sculpt.noise(Vector3(i, 3, 0)) * 0.06
		var dir := Vector3(x * 4.0 + Sculpt.noise(Vector3(i, 7, 1)) * 0.6, 1.0, Sculpt.noise(Vector3(i, 9, 2)) * 0.5).normalized()
		gs.crystal(Vector3(x, 0.5, z), dir, 0.08 + 0.05 * absf(Sculpt.noise(Vector3(i, 1, 4))), 0.022, gp, 6)
	part(root, "Geode", gs, glass_mat(Color("#c8a8ff"), 0.85, 0.6))
	var head: Node3D = q.head
	q.head_sculpt.blob(Vector3(0, 0.205, -0.57), Vector3(0.028, 0.022, 0.022), q.head_sculpt.add_painter(func (p, n, v, w): return Color("#3a3028")), {"lat": 4, "lon": 7})
	part(head, "Head", q.head_sculpt)
	eyes(head, [Vector3(0.042, 0.245, -0.52), Vector3(-0.042, 0.245, -0.52)], 0.012, Color("#2a1a0e"), false, Vector3(1, 0.1, -0.5))
	var tails := tail_chain([Vector3(0, 0.14, 0.38), Vector3(0, 0.11, 0.44), Vector3(0, 0.09, 0.47)], [0.025, 0.018, 0.005], skin, [[0, 2]], {"sides": 6})
	return wild_finish("Geode Tortoise", {"head": head, "legs": q.legs, "knees": q.knees, "tails": tails}, "geode_tortoise", "tortoise")


## Opaline Otter, from the Eurasian otter: a long, low, sleek body, a flat broad head with
## small ears and whiskers, short legs with webbed feet and a thick tail that tapers to a
## point; dark brown with a pale throat. Prismere touch: its wet fur shimmers with opal
## colours, and it carries a polished opal in its mouth.
func _opaline_otter() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#5a3e2a").lerp(Color("#3a2618"), clampf(n.y * 0.4 + Sculpt.fbm(p * 12.0) * 0.4, 0.0, 1.0))
		var shimmer := Sculpt.noise(p * 9.0 + n * 2.0) * 0.5 + 0.5
		c = c.lerp(Color.from_hsv(fposmod(shimmer * 1.2 + n.x * 0.3, 1.0), 0.35, 0.75), smoothstep(0.3, 0.8, n.y) * 0.22)
		return c.lerp(Color("#d8c4a8"), smoothstep(-0.4, -0.8, n.y) * smoothstep(-0.2, -0.35, p.z))
	var webbed := func (s: Sculpt, at: Vector3) -> void:
		s.blob(at + Vector3(0, -0.004, -0.02), Vector3(0.028, 0.01, 0.035), s.add_painter(func (p, n, v, w): return Color("#3a2618")), {"lat": 3, "lon": 7})
	var T := [[0.35, 0.22, 0.12, 0.05], [0.25, 0.28, 0.08, 0.1], [0.05, 0.3, 0.08, 0.115], [-0.15, 0.3, 0.09, 0.11], [-0.28, 0.29, 0.12, 0.09], [-0.36, 0.28, 0.15, 0.07]]
	var q := quad({"coat": coat, "torso": T, "material": shiny_mat(0.35),
		"neck": [[Vector3(0, 0.24, -0.34), Vector3(0.075, 0.075, 0.075)], [Vector3(0, 0.27, -0.42), Vector3(0.068, 0.065, 0.065)]],
		"head_at": Vector3(0, 0.29, -0.45),
		"head": [[Vector3(0, 0.3, -0.42), Vector3(0.065, 0.055, 0.055)], [Vector3(0, 0.3, -0.48), Vector3(0.068, 0.052, 0.05)], [Vector3(0, 0.285, -0.54), Vector3(0.05, 0.038, 0.04)], [Vector3(0, 0.278, -0.57), Vector3(0.032, 0.026, 0.028)]],
		"head_shape": 2.4,
		"fore": [[Vector3(0.07, 0.18, -0.24), Vector3(0.035, 0.04, 0.04)], [Vector3(0.08, 0.1, -0.25), Vector3(0.025, 0.026, 0.026)], [Vector3(0.08, 0.04, -0.27), Vector3(0.02, 0.02, 0.02)], [Vector3(0.08, 0.015, -0.29), Vector3(0.018, 0.016, 0.016)]],
		"fore_knee": 2,
		"hind": [[Vector3(0.07, 0.18, 0.22), Vector3(0.045, 0.06, 0.06)], [Vector3(0.09, 0.1, 0.17), Vector3(0.032, 0.035, 0.035)], [Vector3(0.09, 0.04, 0.25), Vector3(0.02, 0.022, 0.026)], [Vector3(0.09, 0.015, 0.2), Vector3(0.018, 0.016, 0.016)]],
		"hind_knee": 2, "foot": webbed})
	part(root, "Body", q.body, shiny_mat(0.35))
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt
	hs.blob(Vector3(0, 0.29, -0.585), Vector3(0.018, 0.012, 0.01), hs.add_painter(func (p, n, v, w): return Color("#141010")), {"lat": 4, "lon": 6})
	var wp := hs.add_painter(func (p, n, v, w): return Color(0.92, 0.9, 0.86))
	for side: float in [-1.0, 1.0]:
		hs.blob(Vector3(0.055 * side, 0.335, -0.43), Vector3(0.014, 0.012, 0.008), hs.add_painter(coat), {"lat": 3, "lon": 6})
		for i in range(3):
			var at := Vector3(0.028 * side, 0.272 - i * 0.006, -0.56)
			hs.tube([at, at + Vector3(0.08 * side, 0.01 - i * 0.012, 0.025)], [0.0018, 0.0006], wp, {"sides": 3, "per": 1})
	part(head, "Head", hs, shiny_mat(0.35))
	eyes(head, [Vector3(0.045, 0.32, -0.505), Vector3(-0.045, 0.32, -0.505)], 0.012, Color("#120c0a"), false, Vector3(1, 0.3, -0.5))
	var os := Sculpt.new(); var op := os.add_painter(func (p, n, v, w): return Color.from_hsv(fposmod(Sculpt.noise(p * 80.0) * 0.6 + n.x * 0.4, 1.0), 0.45, 0.95))
	os.blob(Vector3(0, 0.26, -0.585), Vector3(0.026, 0.02, 0.022), op, {"lat": 6, "lon": 9})
	var om := shiny_mat(0.05); om.emission_enabled = true; om.emission = Color("#c8e8ff"); om.emission_energy_multiplier = 0.4
	part(head, "Opal", os, om)
	var tails := tail_chain([Vector3(0, 0.18, 0.34), Vector3(0, 0.15, 0.46), Vector3(0, 0.11, 0.58), Vector3(0, 0.07, 0.7), Vector3(0, 0.05, 0.78)], [0.055, 0.048, 0.035, 0.02, 0.006], coat, [[0, 2], [2, 4]], {"sides": 9})
	return wild_finish("Opaline Otter", {"head": head, "legs": q.legs, "knees": q.knees, "tails": tails}, "opaline_otter", "otter")


## Prismhart, from the fallow deer: a rich rufous coat spotted white, a white rump outlined in
## black, a black-striped tail and broad palmate antlers. Prismere touch: the antlers are
## clear prism crystal that splits light into colours.
func _prismhart() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#b8682e").lerp(Color("#8a4a22"), clampf(n.y * 0.45 + Sculpt.fbm(Vector3(p.x * 8.0, p.y * 8.0, p.z * 3.0)) * 0.4, 0.0, 1.0))
		c = c.lerp(Color("#f2e6d2"), smoothstep(-0.4, -0.8, n.y))
		var spot := smoothstep(0.55, 0.7, Sculpt.noise(Vector3(p.x * 30.0, p.y * 30.0, p.z * 30.0))) * smoothstep(0.1, 0.5, n.y + 0.2) * smoothstep(0.7, 0.85, p.y)
		c = c.lerp(Color("#f6efe2"), spot * 0.9)
		var rump := smoothstep(0.42, 0.52, p.z) * smoothstep(0.2, 0.5, n.z) * smoothstep(0.65, 0.78, p.y)
		c = c.lerp(Color("#1e1612"), smoothstep(0.36, 0.42, p.z) * smoothstep(0.48, 0.42, p.z) * smoothstep(0.3, 0.6, n.z) * smoothstep(0.65, 0.78, p.y))
		c = c.lerp(Color("#f6efe2"), rump)
		return c.lerp(Color("#4a3020"), smoothstep(0.5, 0.2, p.y) * 0.5)
	var T := [[0.58, 0.97, 0.83, 0.06], [0.52, 1.01, 0.75, 0.14], [0.38, 1.02, 0.7, 0.17], [0.15, 1.0, 0.68, 0.18], [-0.08, 1.02, 0.63, 0.19], [-0.27, 1.07, 0.6, 0.18], [-0.41, 1.04, 0.66, 0.15], [-0.5, 0.96, 0.76, 0.09]]
	var q := quad({"coat": coat, "torso": T,
		"neck": [[Vector3(0, 0.9, -0.36), Vector3(0.12, 0.19, 0.21)], [Vector3(0, 1.1, -0.52), Vector3(0.09, 0.12, 0.14)], [Vector3(0, 1.3, -0.62), Vector3(0.07, 0.075, 0.085)], [Vector3(0, 1.4, -0.66), Vector3(0.06, 0.06, 0.065)]],
		"head_at": Vector3(0, 1.43, -0.68),
		"head": [[Vector3(0, 1.47, -0.65), Vector3(0.055, 0.05, 0.055)], [Vector3(0, 1.47, -0.7), Vector3(0.072, 0.06, 0.065)], [Vector3(0, 1.44, -0.77), Vector3(0.063, 0.053, 0.062)], [Vector3(0, 1.39, -0.86), Vector3(0.045, 0.043, 0.05)], [Vector3(0, 1.35, -0.93), Vector3(0.036, 0.034, 0.04)], [Vector3(0, 1.335, -0.97), Vector3(0.028, 0.027, 0.03)]],
		"fore": [[Vector3(0.11, 0.93, -0.33), Vector3(0.062, 0.14, 0.11)], [Vector3(0.125, 0.69, -0.3), Vector3(0.05, 0.065, 0.072)], [Vector3(0.11, 0.53, -0.32), Vector3(0.034, 0.042, 0.039)], [Vector3(0.105, 0.39, -0.33), Vector3(0.029, 0.036, 0.031)], [Vector3(0.1, 0.24, -0.33), Vector3(0.019, 0.022, 0.02)], [Vector3(0.1, 0.11, -0.34), Vector3(0.023, 0.027, 0.027)], [Vector3(0.1, 0.06, -0.37), Vector3(0.021, 0.023, 0.023)]],
		"fore_knee": 3,
		"hind": [[Vector3(0.095, 0.9, 0.38), Vector3(0.07, 0.14, 0.16)], [Vector3(0.13, 0.69, 0.3), Vector3(0.06, 0.095, 0.105)], [Vector3(0.12, 0.57, 0.43), Vector3(0.04, 0.045, 0.07)], [Vector3(0.11, 0.48, 0.5), Vector3(0.027, 0.028, 0.053)], [Vector3(0.1, 0.27, 0.46), Vector3(0.019, 0.022, 0.021)], [Vector3(0.1, 0.11, 0.44), Vector3(0.023, 0.027, 0.027)], [Vector3(0.1, 0.06, 0.42), Vector3(0.021, 0.023, 0.023)]],
		"hind_knee": 3, "foot": hoof_foot(0.04)})
	part(root, "Body", q.body)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt
	hs.blob(Vector3(0, 1.34, -0.985), Vector3(0.03, 0.02, 0.012), hs.add_painter(func (p, n, v, w): return Color("#1a1412")), {"lat": 4, "lon": 7})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.062, 1.475, -0.76), Vector3(-0.062, 1.475, -0.76)], 0.018, Color("#1a100a"), false, Vector3(1, 0.05, -0.3))
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var e := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.06 * side, 1.51, -0.67))
		var es := Sculpt.new(); var ep := es.add_painter(func (p, n, v, w): return Color("#a8602a").lerp(Color("#f0e2d0"), smoothstep(0.0, -0.5, n.z) * 0.7))
		es.tube([Vector3(0.06 * side, 1.51, -0.67), Vector3(0.12 * side, 1.55, -0.66), Vector3(0.18 * side, 1.58, -0.65)], [0.024, 0.036, 0.004], ep, {"sides": 7, "per": 2, "cap1": false, "flat": 0.35, "side": Vector3(0, 0.3, 1)})
		part(e, "Ear", es)
		ears.append(e)
	# Prism antlers: a short beam with a brow tine, opening into a broad palm with points
	# along its rim, all clear crystal shading through the colours of the rainbow.
	var cs := Sculpt.new()
	var prism := cs.add_painter(func (p, n, v, w): return Color.from_hsv(fposmod(p.y * 2.2 + p.z * 1.3 + n.x * 0.15, 1.0), 0.35, 1.0))
	var tips: Array = []
	for side: float in [-1.0, 1.0]:
		var b0 := Vector3(0.045 * side, 1.52, -0.68)
		var b1 := b0 + Vector3(0.07 * side, 0.12, 0.03)
		cs.tube([b0, b1], [0.022, 0.02], prism, {"sides": 6, "per": 1, "cap0": false})
		cs.tube([b0 + Vector3(0.02 * side, 0.04, 0), b0 + Vector3(0.05 * side, 0.1, -0.12)], [0.014, 0.003], prism, {"sides": 5, "per": 1, "cap1": false})
		# The palm: a broad, flat blade rising and spreading back.
		var palm := [b1, b1 + Vector3(0.08 * side, 0.12, 0.06), b1 + Vector3(0.12 * side, 0.24, 0.1), b1 + Vector3(0.1 * side, 0.32, 0.06)]
		cs.tube(palm, [0.03, 0.07, 0.08, 0.03], prism, {"sides": 8, "per": 3, "flat": 0.2, "side": Vector3(1 * side, 0, -0.3).normalized()})
		for i in range(6):
			var t := float(i) / 5.0
			var rim: Vector3 = (palm[1] as Vector3).lerp(palm[3], t) + Vector3(0, 0, 0.07 - t * 0.04)
			var dir := Vector3(side * 0.3, 0.6, 1.0 - t * 1.2).normalized()
			cs.tube([rim, rim + dir * 0.07], [0.012, 0.002], prism, {"sides": 5, "per": 1, "cap1": false})
			tips.append(rim + dir * 0.07)
	part(head, "PrismAntlers", cs, glass_mat(Color("#e8f4ff"), 0.8, 0.45))
	var tails := tail_chain([Vector3(0, 0.95, 0.57), Vector3(0, 0.9, 0.63), Vector3(0, 0.82, 0.66)], [0.035, 0.032, 0.02], func (p, n, v, w): return Color("#f6efe2").lerp(Color("#1e1612"), smoothstep(0.0, 0.4, n.y + n.z * 0.4)), [[0, 2]], {"sides": 7})
	return wild_finish("Prismhart", {"head": head, "legs": q.legs, "knees": q.knees, "ears": ears, "tails": tails, "features": {"seedlit_antlers": head.get_node("PrismAntlers")}}, "prismhart", "deer")


## Quartz Hare, from the mountain hare in its winter coat: white all over but for the black
## tips of its shorter ears, round-headed and thick-furred, with broad furry hind feet for
## the snow. Prismere touch: clusters of clear quartz grow from its shoulders and the tips of
## its ears.
func _quartz_hare() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#f2f2f0").lerp(Color("#c8ccd4"), clampf(-n.y * 0.4 + Sculpt.fbm(p * 18.0) * 0.4, 0.0, 1.0))
	var T := [[0.24, 0.32, 0.2, 0.06], [0.18, 0.41, 0.16, 0.115], [0.07, 0.44, 0.16, 0.125], [-0.05, 0.42, 0.18, 0.11], [-0.14, 0.38, 0.2, 0.095], [-0.2, 0.35, 0.225, 0.074]]
	var paw := func (s: Sculpt, at: Vector3) -> void:
		s.blob(at + Vector3(0, 0, -0.012), Vector3(0.022, 0.014, 0.032), s.add_painter(coat), {"lat": 4, "lon": 7})
	var q := quad({"coat": coat, "torso": T, "lump": 0.04, "lump_freq": 14.0,
		"neck": [[Vector3(0, 0.33, -0.16), Vector3(0.07, 0.075, 0.08)], [Vector3(0, 0.41, -0.22), Vector3(0.056, 0.06, 0.064)], [Vector3(0, 0.45, -0.24), Vector3(0.05, 0.05, 0.05)]],
		"head_at": Vector3(0, 0.47, -0.26),
		"head": [[Vector3(0, 0.49, -0.215), Vector3(0.05, 0.05, 0.05)], [Vector3(0, 0.492, -0.255), Vector3(0.06, 0.062, 0.06)], [Vector3(0, 0.48, -0.3), Vector3(0.055, 0.052, 0.055)], [Vector3(0, 0.458, -0.342), Vector3(0.037, 0.035, 0.038)], [Vector3(0, 0.448, -0.368), Vector3(0.023, 0.022, 0.023)]],
		"fore": [[Vector3(0.047, 0.28, -0.15), Vector3(0.037, 0.052, 0.047)], [Vector3(0.052, 0.18, -0.17), Vector3(0.024, 0.029, 0.028)], [Vector3(0.05, 0.07, -0.19), Vector3(0.018, 0.02, 0.02)], [Vector3(0.05, 0.022, -0.21), Vector3(0.016, 0.018, 0.018)]],
		"fore_knee": 2,
		"hind": [[Vector3(0.064, 0.31, 0.12), Vector3(0.057, 0.115, 0.105)], [Vector3(0.09, 0.19, 0.0), Vector3(0.047, 0.062, 0.062)], [Vector3(0.09, 0.06, 0.15), Vector3(0.02, 0.024, 0.034)], [Vector3(0.09, 0.025, 0.04), Vector3(0.018, 0.02, 0.02)]],
		"hind_knee": 2, "foot": paw})
	part(root, "Body", q.body)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	for side: float in [-1.0, 1.0]: hs.blob(Vector3(0.026 * side, 0.455, -0.33), Vector3(0.029, 0.027, 0.033), hp, {"lat": 5, "lon": 8})
	hs.blob(Vector3(0, 0.455, -0.383), Vector3(0.01, 0.008, 0.006), hs.add_painter(func (p, n, v, w): return Color("#c89090")), {"lat": 4, "lon": 6})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.052, 0.492, -0.27), Vector3(-0.052, 0.492, -0.27)], 0.018, Color("#6a4a26"), false, Vector3(1, 0.15, -0.35))
	var quartz := glass_mat(Color("#e0f0ff"), 0.7, 0.55)
	var qp := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#ffffff").lerp(Color("#d8c8ff"), v * 0.6)
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var ear := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.028 * side, 0.53, -0.24))
		var es := Sculpt.new(); var ep := es.add_painter(func (p, n, v, w): return Color("#f2f2f0").lerp(Color("#d8c8c8"), smoothstep(0.3, 0.7, -n.z) * 0.5).lerp(Color("#141212"), smoothstep(0.82, 0.88, v)))
		es.tube([Vector3(0.028 * side, 0.52, -0.24), Vector3(0.04 * side, 0.6, -0.22), Vector3(0.052 * side, 0.67, -0.2)], [0.024, 0.034, 0.006], ep, {"sides": 8, "per": 2, "cap1": false, "flat": 0.35, "side": Vector3(1, 0, 0.35)})
		part(ear, "Ear", es)
		var xs := Sculpt.new(); var xp := xs.add_painter(qp)
		for c in range(3): xs.crystal(Vector3(0.052 * side, 0.665, -0.2), Vector3(side * (0.2 + c * 0.25), 1.0, 0.1 * (c - 1)), 0.05 - c * 0.01, 0.01, xp, 6)
		part(ear, "QuartzTip", xs, quartz)
		ears.append(ear)
	var cs := Sculpt.new(); var cp := cs.add_painter(qp)
	for side: float in [-1.0, 1.0]:
		var base := torso_point(T, -0.08, side * 0.55, -0.01)
		for c in range(5):
			var dir := Vector3(side * (0.2 + 0.2 * c), 1.0, -0.4 + c * 0.25).normalized()
			cs.crystal(base, dir, 0.06 + 0.03 * float(c % 2), 0.014, cp, 6)
	part(root, "QuartzCluster", cs, quartz)
	for i in [2, 3]:
		var side := -1.0 if i == 2 else 1.0
		var fs := Sculpt.new(); var fp := fs.add_painter(coat)
		var at := Vector3(0.09 * side, 0.025, 0.04)
		fs.tube([at + Vector3(0, 0, 0.12), at + Vector3(0, -0.002, 0.03), at + Vector3(0, -0.004, -0.045)], [0.026, 0.024, 0.02], fp, {"sides": 7, "per": 2, "flat": 0.9})
		part(q.knees[i], "Foot", fs)
	var tails := tail_chain([Vector3(0, 0.31, 0.22), Vector3(0, 0.32, 0.27), Vector3(0, 0.31, 0.3)], [0.03, 0.033, 0.012], coat, [[0, 2]], {"sides": 8, "lump": 0.2})
	return wild_finish("Quartz Hare", {"head": head, "legs": q.legs, "knees": q.knees, "ears": ears, "tails": tails}, "quartz_hare", "hare")
