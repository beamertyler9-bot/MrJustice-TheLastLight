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


## A thin membrane (a fin, a wing panel) spanned between a row of base points and a row of tip
## points, two layers so it lights correctly from either side. Painters get v from base (0) to
## tip (1) and w across the rows (0..1), so fin rays can be drawn along w.
func membrane(s: Sculpt, painter: int, base: Array, tip: Array, nr := 5, thick := 0.002) -> void:
	var n := base.size()
	var normal := ((tip[0] as Vector3) - (base[0] as Vector3)).cross((base[-1] as Vector3) - (base[0] as Vector3)).normalized()
	for layer in [0, 1]:
		var first := s._v.size()
		for i in range(n):
			for j in range(nr + 1):
				var t := float(j) / nr
				var q: Vector3 = (base[i] as Vector3).lerp(tip[i], t) + normal * thick * (1.0 if layer == 0 else -1.0) * (1.0 - t * 0.6)
				s._v.append(q); s._along.append(t); s._ridge.append(float(i) / (n - 1)); s._painter.append(painter)
		for i in range(n - 1):
			for j in range(nr):
				var a := first + i * (nr + 1) + j
				var b := a + nr + 1
				if layer == 0: s._i.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
				else: s._i.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))


## A moth at a natural size (wing about 0.3 long), its wings painted by fore(p, u, t) and
## hind(p, u, t), where u runs across the wing fan from the leading edge and t out from the
## body. Returns the parts so each species can add its own touch.
func moth(fur: Callable, fore: Callable, hind: Callable, fore_mat: Material, hind_mat: Material, feathery := true) -> Dictionary:
	var body := Sculpt.new(); var bp := body.add_painter(fur)
	# A thick, furry thorax with a shaggy collar of scales behind the head, and a soft
	# abdomen of overlapping rings tapering to the tail tuft.
	body.blob(Vector3(0, 0.0, -0.05), Vector3(0.044, 0.044, 0.058), bp, {"lat": 8, "lon": 12, "lump": 0.4})
	body.tube([Vector3(-0.034, 0.012, -0.09), Vector3(0, 0.03, -0.098), Vector3(0.034, 0.012, -0.09)], [0.016, 0.019, 0.016], bp, {"sides": 7, "per": 2, "lump": 0.3})
	var ab: Array = []; var abr: Array = []
	for k in range(9):
		var t := float(k) / 8.0
		ab.append(Vector3(0, -0.005 - t * 0.02, -0.005 + t * 0.165)); abr.append(0.035 * (1.0 - t * 0.6) * (1.0 if k % 2 == 0 else 0.93))
	body.tube(ab, abr, bp, {"sides": 10, "per": 2, "lump": 0.12})
	body.crystal(Vector3(0, -0.026, 0.165), Vector3(0, -0.05, 1), 0.035, 0.012, bp, 5)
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
	var hind_rf := func (u: float) -> float: return (0.7 + 0.3 * sin(PI * clampf(u * 1.15, 0.0, 1.0))) * (1.0 - 0.025 * (0.5 + 0.5 * cos(u * TAU * 7.0)))
	# Every wing gets fine veins running out from the base and a chequered fringe of scales.
	var veined := func (paint: Callable, p: Vector3, u: float, t: float) -> Color:
		var c: Color = paint.call(p, u, t)
		var vein := smoothstep(0.455, 0.49, absf(fposmod(u * 7.0 + t * 0.6, 1.0) - 0.5)) * smoothstep(0.1, 0.3, t) * smoothstep(0.97, 0.85, t)
		c = c.darkened(vein * 0.28)
		var fringe := smoothstep(0.92, 0.97, t)
		return c.lerp(c.lightened(0.35) if fposmod(u * 18.0, 1.0) < 0.5 else c.darkened(0.3), fringe * 0.7)
	for side: float in [-1.0, 1.0]:
		var sh := Vector3(0.03 * side, 0.01, -0.06)
		var w := joint(root, "WingLeft" if side < 0 else "WingRight", sh)
		var hind_root := sh + Vector3(0, -0.004, 0.025)
		var hs2 := Sculpt.new(); var hp2 := hs2.add_painter(func (p, n, v, u): return veined.call(hind, p, u, v))
		moth_sheet(hs2, hp2, hind_root, side, 0.25, 1.45, hind_rf, 0.24, 20, 9)
		meshes.append(part(w, "HindwingMembrane", hs2, hind_mat))
		var fs := Sculpt.new(); var fp := fs.add_painter(func (p, n, v, u): return veined.call(fore, p, u, v))
		moth_sheet(fs, fp, sh + Vector3(0, 0.004, 0), side, -0.3, 1.15, fore_rf, 0.3, 26, 11)
		meshes.append(part(w, "ForewingMembrane", fs, fore_mat))
		wings.append(w)
	return {"head": head, "wings": wings, "meshes": meshes, "tips": tips, "fore_rf": fore_rf, "hind_rf": hind_rf}


## A flying bird's spread wing at a natural (songbird) size scaled by k. The primaries fan
## from the hand the way a real wing's do: the innermost, by the wrist, point back along the
## secondaries and each one further out swings forward, so the outermost makes the leading
## edge of the wingtip. `prim` stretches them (long for swifts); `fingers` separates their
## tips like a raven's; `sweep` bends the whole hand back into a sickle.
func bird_wing2(side: float, sh: Vector3, k: float, prim: float, chord: float, flight: Callable, covert: Callable, arm: Callable, fingers := 0.0, glass: Material = null, glass_paint := Callable(), sweep := 0.0, glass_from := 0.0) -> Node3D:
	var w := joint(root, "LeftWing" if side < 0 else "RightWing", sh)
	var s := Sculpt.new(); var fp := s.add_painter(flight); var cp := s.add_painter(covert)
	var elbow := sh + Vector3(0.075 * side, 0.012, 0.022) * k
	var wrist := sh + Vector3(0.15 * side, 0.012, -0.004 + sweep * 0.02) * k
	var hand := wrist + Vector3(0.06 * side, -0.002, 0.012 + sweep * 0.03) * k
	s.tube([sh, elbow, wrist, hand], [0.014 * k, 0.011 * k, 0.008 * k, 0.005 * k], s.add_painter(arm), {"sides": 6, "per": 2, "flat": 0.5, "side": Vector3.UP})
	var gs := Sculpt.new(); var gp := gs.add_painter(glass_paint) if glass_paint.is_valid() else 0
	var n := 9
	for i in range(n):
		var t := float(i) / (n - 1)
		var base := wrist.lerp(hand, t)
		var a := deg_to_rad(lerpf(12.0 + sweep * 30.0, 78.0 - sweep * 14.0, pow(t, 0.85)))
		var dir := Vector3(side * sin(a), 0, cos(a))
		# Outer primaries are longest; fingered wings have their outer few nearly equal.
		var length := 0.13 * k * prim * lerpf(0.7, 1.0, smoothstep(0.0, 0.75 + fingers * 0.1, t)) * (1.0 - smoothstep(0.85, 1.0, t) * 0.12 * (1.0 - fingers))
		var width := 0.021 * k * chord * (1.0 - fingers * 0.3 * smoothstep(0.5, 1.0, t)) * (1.0 + sweep * 0.8)
		var lift := Vector3(0, 0.0015 * k * i, 0)
		feather(s, fp, base + lift, dir, length, width, Vector3.UP, -0.03 - sweep * 0.04)
		if glass != null and t >= float(glass_from): feather(gs, gp, base + lift + dir * length * 0.68 + Vector3(0, 0.002, 0), dir, length * 0.34, width * 0.9, Vector3.UP, -0.03)
	# Secondaries along the forearm, pointing straight back and slightly overlapping.
	for i in range(8):
		var t := float(i) / 7.0
		feather(s, fp, sh.lerp(elbow, 0.3).lerp(wrist, t) - Vector3(0, 0.001 * i, 0), Vector3(side * 0.06 * t, 0, 1.0), 0.1 * k * chord * (1.0 - t * 0.1), 0.024 * k, Vector3.UP, -0.03)
	# The coverts lie over the bases of the flight feathers as one smooth, shingled sheet
	# from the leading edge back, with a short scalloped row of feathers at its edge.
	var lead: Array = []; var back: Array = []
	for i in range(9):
		var t := float(i) / 8.0
		var at: Vector3 = sh.lerp(elbow, minf(t * 2.0, 1.0)) if t < 0.5 else elbow.lerp(wrist, (t - 0.5) * 2.0)
		at = at.lerp(hand, smoothstep(0.85, 1.0, t) * 0.6)
		lead.append(at + Vector3(0, 0.006, -0.006) * k)
		back.append(at + Vector3(side * 0.012 * t, 0.007 - 0.002 * t, 0.055 * chord * (1.0 - t * 0.35)) * k)
	membrane(s, cp, lead, back, 3, 0.002 * k)
	for i in range(10):
		var t := float(i) / 9.0
		var at: Vector3 = (back[mini(int(t * 8.0), 7)] as Vector3).lerp(back[mini(int(t * 8.0), 7) + 1], t * 8.0 - mini(int(t * 8.0), 7)) - Vector3(side * 0.0, 0, 0.012 * k)
		feather(s, cp, at, Vector3(side * (0.1 + t * 0.3), 0, 1.0), 0.03 * k * chord, 0.016 * k, Vector3.UP, -0.02)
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
		wings.append(bird_wing2(side, Vector3(0.05 * side, spec.get("wing_y", 0.03), spec.get("wing_z", -0.04)), float(spec.get("k", 1.0)), float(spec.get("prim", 1.0)), float(spec.get("chord", 1.0)), spec.flight, spec.covert, spec.get("arm", spec.coat), float(spec.get("fingers", 0.0)), spec.get("glass", null), spec.get("glass_paint", Callable()), float(spec.get("sweep", 0.0)), float(spec.get("glass_from", 0.0))))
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
		var c := Color("#a09c94").lerp(Color("#5e5a54"), clampf(Sculpt.fbm(p * 22.0) * 0.7 + 0.1, 0.0, 1.0))
		# Black zig-zag cross-lines, like cracks in ash-covered bark.
		c = c.lerp(Color("#1e1a18"), smoothstep(0.44, 0.48, absf(fposmod(t * 3.2 + absf(fposmod(u * 9.0, 1.0) - 0.5) * 0.12, 1.0) - 0.5)) * 0.85)
		# The pale kidney-shaped spot ringed in black near the middle of the wing.
		var kd := Vector2((u - 0.42) * 2.2, (t - 0.55) * 1.6).length()
		c = c.lerp(Color("#1e1a18"), smoothstep(0.16, 0.13, kd) * smoothstep(0.08, 0.11, kd) * 0.8).lerp(Color("#d8d0c4"), smoothstep(0.1, 0.06, kd) * 0.5)
		return c.lerp(Color("#e8e4dc"), smoothstep(0.9, 0.98, t) * 0.4)
	var hind := func (p: Vector3, u: float, t: float) -> Color:
		var c := Color("#ff7a1e").lerp(Color("#ffb040"), smoothstep(0.3, 0.6, t))
		c = c.lerp(Color("#1a1614"), smoothstep(0.55, 0.6, t) * smoothstep(0.75, 0.7, t))
		c = c.lerp(Color("#1a1614"), smoothstep(0.86, 0.9, t))
		return c.lerp(Color("#3a3430"), smoothstep(0.22, 0.05, t))
	var hm := StandardMaterial3D.new(); hm.vertex_color_use_as_albedo = true; hm.roughness = 0.85
	hm.emission_enabled = true; hm.emission = Color("#ff5a10"); hm.emission_energy_multiplier = 0.3
	var fm := StandardMaterial3D.new(); fm.vertex_color_use_as_albedo = true; fm.roughness = 0.9
	var m := moth(fur, fore, hind, fm, hm, false)
	var ss := Sculpt.new(); var sp := ss.add_painter(func (p, n, v, w): return Color("#ffb040"))
	for t: Vector3 in m.tips: ss.blob(t, Vector3.ONE * 0.007, sp, {"lat": 3, "lon": 5})
	part(m.head, "AntennaSparks", ss, glow_mat(Color("#ff8a20"), 2.0))
	rescale(2.0, Vector3(0, 0.42, 0))
	return wild_finish("Ash Moth", {"head": m.head, "wings": m.wings, "wing_meshes": m.meshes}, "ash_moth", "moth")


## Basalt Beetle, from a Carabus ground beetle: long, strong running legs with thick thighs and
## segmented feet, a heart-shaped shield (pronotum) with a raised rim behind a narrow head that
## carries big curved jaws and long beaded antennae, and a long oval pair of wing cases meeting
## in a straight seam down the back, each case ridged lengthwise. Caldera touch: the ridges are
## faceted basalt and the grooves between them glow with lava; the jaws are glassy obsidian.
func _basalt_beetle() -> Node3D:
	var black := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#1a1818").lerp(Color("#3e3a38"), clampf(n.y, 0.0, 1.0) * 0.4)
	var basalt := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#2a2828").lerp(Color("#4e4a48"), clampf(Sculpt.fbm(p * 18.0) * 0.6 + n.y * 0.3, 0.0, 1.0))
		# Fine pits along the wing cases, and a faint heat-glow low on the sides.
		c = c.darkened(smoothstep(0.55, 0.8, Sculpt.noise(p * 120.0)) * 0.3)
		return c.lerp(Color("#6a2a10"), smoothstep(0.0, -0.5, n.y) * 0.5)
	var body := Sculpt.new(); var bp := body.add_painter(black)
	# Underside and the narrow waist between shield and wing cases.
	body.loft([Vector3(0, 0.19, -0.06), Vector3(0, 0.2, 0.08), Vector3(0, 0.19, 0.3), Vector3(0, 0.17, 0.42)], [Vector3(0.1, 0.03, 0.05), Vector3(0.14, 0.03, 0.06), Vector3(0.12, 0.03, 0.05), Vector3(0.04, 0.02, 0.03)], bp, {"sides": 12, "per": 2})
	body.loft([Vector3(0, 0.205, -0.08), Vector3(0, 0.21, -0.03)], [Vector3(0.05, 0.04, 0.04), Vector3(0.06, 0.04, 0.04)], bp, {"sides": 10, "per": 1})
	# The heart-shaped pronotum: wide at the front, pinched behind, with a raised rim.
	body.loft([Vector3(0, 0.215, -0.06), Vector3(0, 0.23, -0.12), Vector3(0, 0.235, -0.18), Vector3(0, 0.225, -0.235)], [Vector3(0.075, 0.035, 0.04), Vector3(0.1, 0.045, 0.045), Vector3(0.105, 0.045, 0.045), Vector3(0.07, 0.035, 0.04)], bp, {"sides": 16, "per": 3, "shape": 2.6})
	var rim: Array = []; var rr: Array = []
	for i in range(17):
		var a := TAU * i / 16.0
		var wdt := lerpf(0.075, 0.105, smoothstep(-1.0, 0.2, -cos(a)))
		rim.append(Vector3(sin(a) * wdt, 0.238 - 0.015 * absf(sin(a)), -0.15 + cos(a) * 0.088)); rr.append(0.006)
	body.tube(rim, rr, bp, {"sides": 5, "per": 1, "cap0": false, "cap1": false})
	part(root, "Body", body, shiny_mat(0.35))
	# Wing cases: two long ovals with ridges, meeting in a seam down the middle.
	var ec := Sculpt.new(); var ep := ec.add_painter(basalt)
	var ridges := Sculpt.new(); var rp := ridges.add_painter(basalt)
	var lava := Sculpt.new(); var lp := lava.add_painter(func (p, n, v, w): return Color("#ffa040").lerp(Color("#ff5a10"), v))
	var E := [[-0.04, 0.24, 0.0, 0.07], [0.08, 0.3, 0.0, 0.085], [0.24, 0.3, 0.0, 0.082], [0.36, 0.26, 0.0, 0.06], [0.44, 0.2, 0.0, 0.02]]
	for side: float in [-1.0, 1.0]:
		var pts: Array = []; var secs: Array = []
		for row in E: pts.append(Vector3(side * float(row[3]) * 0.95, 0.205, row[0])); secs.append(Vector3(row[3], float(row[1]) - 0.2, 0.012))
		ec.loft(pts, secs, ep, {"sides": 12, "per": 2, "shape": 2.2, "cap_len": 0.5})
		# Three faceted ridges along each case, the grooves between glowing.
		for k in range(4):
			var f := 0.18 + k * 0.24
			var rpts: Array = []; var rrad: Array = []; var lpts: Array = []
			for i in range(9):
				var t := float(i) / 8.0
				var z := lerpf(-0.02, 0.4, t)
				var row := _row_at(E, z)
				var hw: float = row[1]; var ht: float = row[0]
				var x := side * hw * 0.95 + side * hw * (f * 2.0 - 1.0) * 0.92 * (1.0 - t * t * 0.4)
				var dx := (x - side * hw * 0.95) / maxf(hw, 0.001)
				var y := 0.205 + ht * sqrt(maxf(0.0, 1.0 - dx * dx))
				if k < 3: rpts.append(Vector3(x, y + 0.002, z)); rrad.append(0.011 * (1.0 - t * 0.6))
				var xl := x + side * hw * 0.12
				var dl := (xl - side * hw * 0.95) / maxf(hw, 0.001)
				lpts.append(Vector3(xl, 0.205 + ht * sqrt(maxf(0.0, 1.0 - dl * dl)) + 0.001, z))
			if k < 3: ridges.tube(rpts, rrad, rp, {"sides": 4, "per": 1})
			if k < 3:
				var lr: Array = []
				for i in range(lpts.size()): lr.append(0.0045)
				lava.tube(lpts, lr, lp, {"sides": 4, "per": 1})
	ec.tube([Vector3(0, 0.312, -0.03), Vector3(0, 0.31, 0.15), Vector3(0, 0.29, 0.33), Vector3(0, 0.22, 0.44)], [0.004, 0.004, 0.004, 0.003], ec.add_painter(func (p, n, v, w): return Color("#ff7a20")), {"sides": 4, "per": 2})
	part(root, "Elytra", ec, shiny_mat(0.45))
	part(root, "Ridges", ridges, shiny_mat(0.3))
	part(root, "LavaSeams", lava, glow_mat(Color("#ff6a10"), 1.6))
	var head := joint(root, "Head", Vector3(0, 0.21, -0.24))
	var hs := Sculpt.new(); var hp := hs.add_painter(black)
	hs.loft([Vector3(0, 0.215, -0.23), Vector3(0, 0.215, -0.28), Vector3(0, 0.205, -0.33)], [Vector3(0.05, 0.035, 0.035), Vector3(0.056, 0.036, 0.034), Vector3(0.04, 0.026, 0.026)], hp, {"sides": 12, "per": 2})
	var obs := hs.add_painter(func (p, n, v, w): return Color("#14101a").lerp(Color("#5a3a7a"), smoothstep(0.3, 0.9, n.y) * 0.5))
	var ant := hs.add_painter(func (p, n, v, w): return Color("#2a2624").lerp(Color("#5a4a40"), v))
	for side: float in [-1.0, 1.0]:
		# Curved sickle jaws crossing in front of the face.
		hs.tube([Vector3(0.03 * side, 0.2, -0.33), Vector3(0.05 * side, 0.198, -0.36), Vector3(0.042 * side, 0.195, -0.395), Vector3(0.012 * side, 0.193, -0.41)], [0.012, 0.01, 0.007, 0.0015], obs, {"sides": 6, "per": 2, "flat": 0.5, "side": Vector3.UP, "cap1": false})
		# Long beaded antennae of eleven segments, sweeping out and back.
		var a0 := Vector3(0.045 * side, 0.225, -0.31)
		var path := [a0, a0 + Vector3(0.05 * side, 0.03, -0.06), a0 + Vector3(0.12 * side, 0.05, -0.1), a0 + Vector3(0.2 * side, 0.045, -0.1), a0 + Vector3(0.26 * side, 0.03, -0.07)]
		var bead: Array = []; var bead_r: Array = []
		for k in range(23):
			var t := float(k) / 22.0
			var seg := t * 4.0; var i0 := mini(int(seg), 3)
			bead.append((path[i0] as Vector3).lerp(path[i0 + 1], seg - i0))
			bead_r.append((0.0055 - t * 0.002) * (1.0 if k % 2 == 1 else 0.62))
		hs.tube(bead, bead_r, ant, {"sides": 5, "per": 1})
		# Little palps under the jaws.
		hs.tube([Vector3(0.018 * side, 0.19, -0.33), Vector3(0.03 * side, 0.18, -0.36), Vector3(0.028 * side, 0.172, -0.375)], [0.004, 0.003, 0.002], ant, {"sides": 4, "per": 1})
	part(head, "Head", hs, shiny_mat(0.3))
	eyes(head, [Vector3(0.05, 0.225, -0.3), Vector3(-0.05, 0.225, -0.3)], 0.013, Color("#3a2a20"), false, Vector3(1, 0.1, -0.3))
	var lg := insect_legs([[Vector3(0.07, 0.19, -0.17), Vector3(0.17, 0.22, -0.25), Vector3(0.22, 0.02, -0.36), 0.02, 0.014],
		[Vector3(0.08, 0.19, -0.02), Vector3(0.2, 0.22, -0.02), Vector3(0.29, 0.02, 0.04), 0.02, 0.014],
		[Vector3(0.08, 0.19, 0.08), Vector3(0.21, 0.22, 0.17), Vector3(0.28, 0.02, 0.36), 0.022, 0.015]], black)
	# Five-segmented feet on each leg, ending in two little hooks.
	for knee: Node3D in lg[1]:
		var tib: MeshInstance3D = knee.get_node("Tibia")
		var low := Vector3.INF
		for v in (tib.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.y < low.y: low = v
		low += _world(knee)
		var side := signf(low.x)
		var ts := Sculpt.new(); var tp := ts.add_painter(black)
		var dir := Vector3(side * 0.4, 0, -1.0 if low.z < 0.0 else 0.6).normalized()
		var tp0 := low + Vector3(0, 0.004, 0) - dir * 0.006
		var seg: Array = []; var seg_r: Array = []
		for k in range(10):
			seg.append(tp0 + dir * (k * 0.006) + Vector3(0, -0.0003 * k, 0)); seg_r.append((0.0065 - k * 0.0004) * (1.0 if k % 2 == 1 else 0.7))
		ts.tube(seg, seg_r, tp, {"sides": 4, "per": 1})
		part(knee, "Tarsus", ts)
	return wild_finish("Basalt Beetle", {"head": head, "legs": lg[0], "knees": lg[1]}, "basalt_beetle", "beetle")


## Height and half-width of the wing-case rows at z.
static func _row_at(E: Array, z: float) -> Array:
	for i in range(E.size() - 1):
		var a: Array = E[i]; var b: Array = E[i + 1]
		if z >= float(a[0]) and z <= float(b[0]):
			var t := (z - float(a[0])) / (float(b[0]) - float(a[0]))
			return [lerpf(float(a[1]) - 0.2, float(b[1]) - 0.2, t), lerpf(float(a[3]), float(b[3]), t)]
	var e: Array = E[0] if z < float(E[0][0]) else E[-1]
	return [float(e[1]) - 0.2, float(e[3])]


## Cinderfin Fish, from the grayling: a slim, side-flattened body with a small head and mouth,
## a big gold-ringed eye, a long, tall sail of a dorsal fin speckled with spots, a little fatty
## fin near the tail, and a deeply forked tail; steel-grey on the back, silver on the sides with
## a scatter of dark spots near the front, and violet tints on the fins. Caldera touch: every
## fin's edge burns like an ember, and a thin glowing line runs along its flank.
func _cinderfin_fish() -> Node3D:
	var scales := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#7a6e62").lerp(Color("#221e1c"), smoothstep(0.05, 0.7, n.y))
		c = c.lerp(Color("#c8b8a4"), smoothstep(-0.15, -0.7, n.y))
		c = c.lerp(Color("#b04a1a"), smoothstep(-0.45, -0.85, n.y) * smoothstep(0.2, -0.1, p.z) * 0.45)
		# Overlapping scale rows, and dark spots towards the front.
		c = c.darkened(smoothstep(0.6, 0.95, sin(p.z * 210.0 + sin(p.y * 160.0) * 1.6)) * 0.12)
		c = c.lerp(Color("#1e2228"), smoothstep(0.62, 0.72, Sculpt.noise(p * 60.0)) * smoothstep(0.12, -0.05, p.z) * smoothstep(0.2, 0.6, absf(n.x)))
		return c.lerp(Color("#8a6aa0"), smoothstep(0.3, 0.8, absf(n.x)) * 0.1)
	var fin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#4a4258").lerp(Color("#7a5a8a"), v * 0.6)
		c = c.darkened(smoothstep(0.55, 0.9, sin(w * 90.0)) * 0.3)
		c = c.lerp(Color("#c83a3a"), smoothstep(0.82, 0.9, Sculpt.noise(p * 80.0)) * 0.7)
		return c.lerp(Color("#ff6a1a"), smoothstep(0.7, 0.92, v)).lerp(Color("#ffd070"), smoothstep(0.94, 1.0, v))
	var body := Sculpt.new(); var bp := body.add_painter(scales)
	body.loft([Vector3(0, 0.305, -0.24), Vector3(0, 0.31, -0.18), Vector3(0, 0.312, -0.08), Vector3(0, 0.306, 0.05), Vector3(0, 0.302, 0.17), Vector3(0, 0.3, 0.26), Vector3(0, 0.3, 0.31)],
		[Vector3(0.042, 0.058, 0.052), Vector3(0.048, 0.07, 0.064), Vector3(0.052, 0.082, 0.074), Vector3(0.048, 0.078, 0.068), Vector3(0.035, 0.056, 0.046), Vector3(0.018, 0.031, 0.026), Vector3(0.012, 0.022, 0.019)], bp, {"sides": 18, "per": 3, "cap_len": 0.4})
	part(root, "Body", body, shiny_mat(0.45))
	var fins := Sculpt.new(); var fp := fins.add_painter(fin)
	# The sail: a long base down the back, the tips tall at the front and swept back.
	var dbase: Array = []; var dtip: Array = []
	for i in range(9):
		var t := float(i) / 8.0
		var z := lerpf(-0.1, 0.14, t)
		var top := 0.312 + lerpf(0.082, 0.05, t) - 0.004
		dbase.append(Vector3(0, top, z))
		dtip.append(Vector3(0, top + lerpf(0.19, 0.06, t * t), z + lerpf(0.08, 0.1, t)))
	membrane(fins, fp, dbase, dtip, 5)
	# The little fatty fin, the anal fin, the pelvic fins and the pectoral fins.
	membrane(fins, fp, [Vector3(0, 0.33, 0.21), Vector3(0, 0.328, 0.24)], [Vector3(0, 0.36, 0.23), Vector3(0, 0.345, 0.26)], 2)
	membrane(fins, fp, [Vector3(0, 0.265, 0.13), Vector3(0, 0.272, 0.17), Vector3(0, 0.28, 0.2)], [Vector3(0, 0.21, 0.17), Vector3(0, 0.22, 0.2), Vector3(0, 0.255, 0.22)], 3)
	for side: float in [-1.0, 1.0]:
		membrane(fins, fp, [Vector3(0.025 * side, 0.245, 0.0), Vector3(0.022 * side, 0.243, 0.03)], [Vector3(0.06 * side, 0.2, 0.06), Vector3(0.045 * side, 0.205, 0.08)], 3)
		membrane(fins, fp, [Vector3(0.045 * side, 0.27, -0.17), Vector3(0.045 * side, 0.262, -0.15)], [Vector3(0.1 * side, 0.235, -0.1), Vector3(0.085 * side, 0.228, -0.09)], 3)
	var fm := StandardMaterial3D.new(); fm.vertex_color_use_as_albedo = true; fm.roughness = 0.55; fm.emission_enabled = true; fm.emission = Color("#ff5a10"); fm.emission_energy_multiplier = 0.2
	part(root, "Fins", fins, fm)
	var line := Sculpt.new(); var lp := line.add_painter(func (p, n, v, w): return Color("#ffb060"))
	for side: float in [-1.0, 1.0]:
		var lpts: Array = []; var lr: Array = []
		for i in range(10):
			var z := lerpf(-0.14, 0.26, float(i) / 9.0)
			var half_w := lerpf(0.05, 0.016, smoothstep(-0.05, 0.27, z))
			lpts.append(Vector3(side * (half_w + 0.002), 0.31, z)); lr.append(0.0035)
		line.tube(lpts, lr, lp, {"sides": 4, "per": 2})
	part(root, "EmberLine", line, glow_mat(Color("#ff8a30"), 1.4))
	var head := joint(root, "Head", Vector3(0, 0.305, -0.2))
	var hs := Sculpt.new(); var hp := hs.add_painter(scales)
	hs.loft([Vector3(0, 0.306, -0.2), Vector3(0, 0.305, -0.27), Vector3(0, 0.3, -0.32), Vector3(0, 0.297, -0.345)], [Vector3(0.044, 0.062, 0.056), Vector3(0.036, 0.048, 0.044), Vector3(0.022, 0.03, 0.028), Vector3(0.012, 0.016, 0.016)], hp, {"sides": 16, "per": 2, "cap0": false, "cap_len": 0.5})
	# The gill cover's edge and the small mouth.
	var dark := hs.add_painter(func (p, n, v, w): return Color("#3a3634"))
	for side: float in [-1.0, 1.0]:
		var arc: Array = []; var ar: Array = []
		for i in range(6):
			var a := lerpf(-1.2, 1.2, float(i) / 5.0)
			arc.append(Vector3(side * 0.043, 0.305 + sin(a) * 0.045, -0.215 - cos(a) * 0.012)); ar.append(0.0022)
		hs.tube(arc, ar, dark, {"sides": 4, "per": 2})
	hs.tube([Vector3(-0.012, 0.29, -0.34), Vector3(0, 0.288, -0.348), Vector3(0.012, 0.29, -0.34)], [0.0025, 0.0025, 0.0025], dark, {"sides": 4, "per": 2})
	part(head, "Head", hs, shiny_mat(0.4))
	eyes(head, [Vector3(0.03, 0.315, -0.29), Vector3(-0.03, 0.315, -0.29)], 0.016, Color("#e8b040"), false, Vector3(1, 0, -0.25))
	var tail := joint(root, "Tail", Vector3(0, 0.3, 0.3))
	var ts := Sculpt.new(); var tp := ts.add_painter(fin)
	var tb: Array = []; var tt: Array = []
	for i in range(7):
		var t := float(i) / 6.0
		var y := lerpf(0.278, 0.322, t)
		tb.append(Vector3(0, y, 0.305))
		var fork := absf(t - 0.5) * 2.0
		tt.append(Vector3(0, lerpf(0.17, 0.43, t), 0.37 + fork * 0.1))
	membrane(ts, tp, tb, tt, 4)
	part(tail, "Caudal", ts, fm)
	return wild_finish("Cinderfin Fish", {"head": head, "tails": [tail]}, "cinderfin_fish", "fish")


## Copperback Gecko, from the leopard gecko: a broad, triangular head wider than its neck,
## big lidded eyes with slit pupils, a plump body covered in little raised tubercles, legs
## held out to the sides with slender clawed toes, and a fat, ringed tail; pale below, spotted
## dark above. Caldera touch: its back is polished copper, the spots darkened like old metal
## and freckled with green verdigris.
func _copperback_gecko() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#9a5a2a").lerp(Color("#6a3618"), clampf(Sculpt.fbm(p * 12.0) * 0.5, 0.0, 1.0))
		# Dark leopard spots over the back and legs, and dark rings round the tail.
		var spot := smoothstep(0.36, 0.42, Sculpt.noise(p * 52.0 + Vector3(5, 2, 1)))
		spot = maxf(spot, smoothstep(0.35, 0.75, sin(p.z * 48.0)) * smoothstep(0.26, 0.32, p.z) * 0.8)
		c = c.lerp(Color("#24140c"), spot * smoothstep(-0.2, 0.35, n.y) * 0.9)
		c = c.lerp(Color("#3aa080"), smoothstep(0.74, 0.82, Sculpt.noise(p * 52.0)) * smoothstep(0.3, 0.7, n.y) * 0.8)
		return c.lerp(Color("#f0e2cc"), smoothstep(-0.25, -0.7, n.y))
	var cu := StandardMaterial3D.new(); cu.vertex_color_use_as_albedo = true; cu.metallic = 0.4; cu.roughness = 0.42
	var T := [[0.27, 0.12, 0.045, 0.055], [0.2, 0.15, 0.03, 0.09], [0.06, 0.165, 0.028, 0.11], [-0.08, 0.165, 0.032, 0.105], [-0.18, 0.15, 0.048, 0.085], [-0.23, 0.135, 0.06, 0.065]]
	var g := lizard({"coat": coat, "material": cu, "torso": T,
		"neck": [[Vector3(0, 0.1, -0.2), Vector3(0.062, 0.046, 0.045)], [Vector3(0, 0.11, -0.26), Vector3(0.06, 0.044, 0.04)]],
		"head_at": Vector3(0, 0.115, -0.27),
		"head": [[Vector3(0, 0.115, -0.24), Vector3(0.055, 0.04, 0.038)], [Vector3(0, 0.125, -0.3), Vector3(0.085, 0.054, 0.044)], [Vector3(0, 0.12, -0.36), Vector3(0.078, 0.047, 0.04)], [Vector3(0, 0.106, -0.42), Vector3(0.048, 0.032, 0.03)], [Vector3(0, 0.099, -0.452), Vector3(0.026, 0.02, 0.02)]],
		"fore": [[Vector3(0.07, 0.085, -0.15), Vector3(0.026, 0.025, 0.025)], [Vector3(0.145, 0.09, -0.17), Vector3(0.019, 0.019, 0.019)], [Vector3(0.165, 0.018, -0.2), Vector3(0.013, 0.012, 0.012)]],
		"hind": [[Vector3(0.075, 0.085, 0.17), Vector3(0.032, 0.028, 0.028)], [Vector3(0.155, 0.09, 0.19), Vector3(0.022, 0.02, 0.02)], [Vector3(0.18, 0.018, 0.23), Vector3(0.014, 0.012, 0.012)]],
		"tail": [Vector3(0, 0.085, 0.25), Vector3(0, 0.08, 0.36), Vector3(0, 0.068, 0.48), Vector3(0, 0.05, 0.6), Vector3(0, 0.035, 0.7)], "tail_r": [0.055, 0.062, 0.048, 0.026, 0.006], "tail_seg": [[0, 2], [2, 4]]})
	var q: Dictionary = g.q
	# Raised tubercles in rows along the back.
	var tub := Sculpt.new(); var tbp := tub.add_painter(coat)
	for i in range(11):
		var z := lerpf(-0.2, 0.24, float(i) / 10.0)
		for th: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
			var at := torso_point(T, z + (0.02 if th == 0.0 else 0.0), th + Sculpt.noise(Vector3(i, th * 3.0, 1)) * 0.1, -0.003)
			tub.blob(at, Vector3.ONE * 0.0075, tbp, {"lat": 3, "lon": 5})
	part(root, "Tubercles", tub, cu)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	var lids := hs.add_painter(coat)
	for side: float in [-1.0, 1.0]:
		hs.blob(Vector3(0.062 * side, 0.142, -0.335), Vector3(0.026, 0.024, 0.028), lids, {"lat": 5, "lon": 9})
	hs.tube([Vector3(-0.05, 0.1, -0.43), Vector3(0, 0.094, -0.455), Vector3(0.05, 0.1, -0.43)], [0.0025, 0.0025, 0.0025], hs.add_painter(func (p, n, v, w): return Color("#3a2014")), {"sides": 4, "per": 2})
	part(head, "Head", hs, cu)
	eyes(head, [Vector3(0.075, 0.147, -0.34), Vector3(-0.075, 0.147, -0.34)], 0.019, Color("#d8b890"), true, Vector3(1, 0.3, -0.25))
	for t: Node3D in g.tails:
		for m in t.get_children():
			if m is MeshInstance3D: m.material_override = null; m.mesh.surface_set_material(0, cu)
	return wild_finish("Copperback Gecko", {"head": head, "legs": q.legs, "knees": q.knees, "tails": g.tails}, "copperback_gecko", "lizard")


## Ember Salamander, from the fire salamander: a stout, glossy black body with ridged grooves
## down its flanks, a broad, rounded head with big bulging glands behind the dark eyes, short
## sturdy legs with blunt toes and a long, rounded tail, all splashed with bright blotches.
## Caldera touch: the blotches glow like embers, hottest on the glands and at the tail tip.
func _ember_salamander() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#16141a").lerp(Color("#3a3640"), clampf(n.y, 0.0, 1.0) * 0.3)
		# The costal grooves down each flank.
		return c.darkened(smoothstep(0.7, 0.95, sin(p.z * 95.0)) * smoothstep(0.3, 0.8, absf(n.x)) * 0.6)
	var wet := shiny_mat(0.22)
	var T := [[0.3, 0.12, 0.045, 0.05], [0.2, 0.145, 0.03, 0.078], [0.05, 0.155, 0.028, 0.092], [-0.1, 0.155, 0.03, 0.092], [-0.2, 0.145, 0.048, 0.078], [-0.24, 0.135, 0.06, 0.065]]
	var g := lizard({"coat": coat, "material": wet, "torso": T,
		"neck": [[Vector3(0, 0.1, -0.21), Vector3(0.068, 0.046, 0.046)], [Vector3(0, 0.102, -0.27), Vector3(0.07, 0.045, 0.042)]],
		"head_at": Vector3(0, 0.105, -0.28),
		"head": [[Vector3(0, 0.108, -0.26), Vector3(0.07, 0.047, 0.042)], [Vector3(0, 0.112, -0.31), Vector3(0.078, 0.048, 0.042)], [Vector3(0, 0.106, -0.37), Vector3(0.066, 0.04, 0.035)], [Vector3(0, 0.098, -0.415), Vector3(0.042, 0.028, 0.026)], [Vector3(0, 0.095, -0.432), Vector3(0.026, 0.018, 0.018)]],
		"fore": [[Vector3(0.07, 0.075, -0.15), Vector3(0.032, 0.028, 0.028)], [Vector3(0.13, 0.075, -0.18), Vector3(0.024, 0.022, 0.022)], [Vector3(0.155, 0.016, -0.2), Vector3(0.018, 0.014, 0.014)]],
		"hind": [[Vector3(0.07, 0.075, 0.18), Vector3(0.035, 0.03, 0.03)], [Vector3(0.14, 0.075, 0.2), Vector3(0.025, 0.023, 0.023)], [Vector3(0.165, 0.016, 0.23), Vector3(0.018, 0.014, 0.014)]],
		"tail": [Vector3(0, 0.085, 0.28), Vector3(0, 0.075, 0.41), Vector3(0, 0.062, 0.54), Vector3(0, 0.05, 0.66), Vector3(0, 0.04, 0.75)], "tail_r": [0.048, 0.042, 0.032, 0.02, 0.006], "tail_seg": [[0, 2], [2, 4]]})
	var q: Dictionary = g.q
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	for side: float in [-1.0, 1.0]: hs.blob(Vector3(0.05 * side, 0.135, -0.285), Vector3(0.03, 0.022, 0.04), hp, {"lat": 5, "lon": 8})
	part(head, "Head", hs, wet)
	eyes(head, [Vector3(0.052, 0.135, -0.345), Vector3(-0.052, 0.135, -0.345)], 0.016, Color("#141012"), false, Vector3(1, 0.35, -0.3))
	# The ember blotches: glowing splashes over the head, back, legs and tail.
	var em := Sculpt.new(); var ep := em.add_painter(func (p, n, v, w): return Color("#ffa030"))
	for i in range(16):
		var z := lerpf(-0.2, 0.26, float(i) / 15.0)
		var th := (0.55 if i % 2 == 0 else -0.55) + Sculpt.noise(Vector3(i, 2, 0)) * 0.35
		var at := torso_point(T, z, th, -0.004)
		var nrm := Vector3(sin(th), cos(th), 0).normalized()
		var tg := nrm.cross(Vector3.FORWARD).normalized()
		var b := Basis(tg, nrm, tg.cross(nrm)).orthonormalized()
		em.blob(at, Vector3(0.022, 0.008, 0.032) * (0.8 + 0.4 * absf(Sculpt.noise(Vector3(i, 7, 1)))), ep, {"lat": 3, "lon": 8, "basis": b})
	part(root, "EmberBlotches", em, glow_mat(Color("#ff7a18"), 1.3))
	var hb := Sculpt.new(); var hbp := hb.add_painter(func (p, n, v, w): return Color("#ffb040"))
	for side: float in [-1.0, 1.0]: hb.blob(Vector3(0.05 * side, 0.155, -0.285), Vector3(0.022, 0.008, 0.032), hbp, {"lat": 3, "lon": 7})
	part(head, "EmberGlands", hb, glow_mat(Color("#ff8a20"), 1.6))
	var tb := Sculpt.new(); var tbp := tb.add_painter(func (p, n, v, w): return Color("#ffa030"))
	for z: float in [0.33, 0.42, 0.51]:
		tb.blob(Vector3(0.0, 0.085 - (z - 0.28) * 0.08 + 0.035, z), Vector3(0.02, 0.008, 0.028), tbp, {"lat": 3, "lon": 7})
	part(g.tails[0], "TailEmbers", tb, glow_mat(Color("#ff7a18"), 1.3))
	var tip := Sculpt.new(); var tpp := tip.add_painter(func (p, n, v, w): return Color("#ffc060"))
	tip.blob(Vector3(0, 0.045, 0.73), Vector3(0.015, 0.015, 0.035), tpp, {"lat": 4, "lon": 6})
	part(g.tails[-1], "EmberTip", tip, glow_mat(Color("#ff8a20"), 2.0))
	return wild_finish("Ember Salamander", {"head": head, "legs": q.legs, "knees": q.knees, "tails": g.tails}, "ember_salamander", "lizard")


## Ventwing Swift, from the common swift: a sooty, torpedo-shaped body, a short broad head
## with deep-set eyes under a bristly brow and a tiny bill over a huge gape, a pale throat
## patch, long, narrow scythe-shaped wings swept back from a short arm, and a narrow, deeply
## forked tail. Caldera touch: its outer primaries glow at the tips like the vents it rides,
## and its sooty plumage is edged with ember-brown.
func _ventwing_swift() -> Node3D:
	var soot := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#34302e").lerp(Color("#1a1818"), clampf(n.y * 0.5 + 0.3, 0.0, 1.0))
		return c.lerp(Color("#5a3420"), smoothstep(0.6, 0.9, sin(p.z * 260.0 + p.x * 140.0)) * smoothstep(0.2, 0.7, n.y) * 0.3)
	var face := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c: Color = soot.call(p, n, v, w)
		return c.lerp(Color("#cfc6b8"), smoothstep(0.03, 0.015, p.y) * smoothstep(-0.115, -0.14, p.z) * smoothstep(-0.2, -0.6, n.y + n.z * 0.3))
	var edge := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#2a2624").lerp(Color("#141212"), v).lerp(Color("#6a4630"), smoothstep(0.85, 1.0, v) * 0.3)
	var b := flier({"coat": soot, "face": face, "flight": edge,
		"covert": func (p, n, v, w): return Color("#34302e").lerp(Color("#4a3a30"), smoothstep(0.6, 1.0, v)), "tail_paint": edge,
		"body": [[Vector3(0, 0.0, 0.12), Vector3(0.016, 0.014, 0.014)], [Vector3(0, 0.002, 0.06), Vector3(0.038, 0.034, 0.036)], [Vector3(0, 0.006, -0.02), Vector3(0.048, 0.043, 0.048)], [Vector3(0, 0.014, -0.08), Vector3(0.042, 0.04, 0.042)]],
		"head_at": Vector3(0, 0.025, -0.095),
		"head": [[Vector3(0, 0.026, -0.085), Vector3(0.038, 0.035, 0.036)], [Vector3(0, 0.03, -0.115), Vector3(0.041, 0.034, 0.035)], [Vector3(0, 0.025, -0.14), Vector3(0.03, 0.024, 0.025)], [Vector3(0, 0.022, -0.152), Vector3(0.016, 0.014, 0.014)]],
		"bill": [Vector3(0, 0.024, -0.152), Vector3(0, 0.02, -0.164)], "bill_r": [0.007, 0.0015], "bill_paint": func (p, n, v, w): return Color("#141212"),
		"k": 1.15, "prim": 2.3, "chord": 0.62, "sweep": 1.0, "wing_y": 0.022, "wing_z": -0.03,
		"tail_n": 6, "tail_len": 0.075, "fork": 1.1, "tail_spread": 0.16, "glass_from": 0.6,
		"glass": glow_mat(Color("#ff9a40"), 1.2, 0.6), "glass_paint": func (p, n, v, w): return Color("#ffc070").lerp(Color("#ff5a10"), v)})
	var hs: Sculpt = b.head_sculpt
	var hp := hs.add_painter(soot)
	for side: float in [-1.0, 1.0]: hs.blob(Vector3(0.026 * side, 0.046, -0.12), Vector3(0.014, 0.007, 0.016), hp, {"lat": 3, "lon": 6})
	# The wide gape line running back under the eye.
	hs.tube([Vector3(-0.026, 0.017, -0.125), Vector3(0, 0.018, -0.156), Vector3(0.026, 0.017, -0.125)], [0.0018, 0.0018, 0.0018], hs.add_painter(func (p, n, v, w): return Color("#0e0c0c")), {"sides": 4, "per": 2})
	part(b.head, "Head", hs)
	eyes(b.head, [Vector3(0.03, 0.036, -0.122), Vector3(-0.03, 0.036, -0.122)], 0.0095, Color("#0c0a0a"), false, Vector3(1, 0, -0.4))
	rescale(1.9, Vector3(0, 0.45, 0))
	return wild_finish("Ventwing Swift", {"head": b.head, "wings": b.wings, "tails": [b.tail]}, "ventwing_swift", "bird")


## Ashen Raven, from the common raven: big and glossy black with a blue-purple sheen, a large
## head with a heavy, arched bill whose base is hidden under bristly nasal feathers, shaggy
## throat hackles, long broad wings with deeply fingered tips and a long wedge-shaped tail.
## Hollowmourn touch: its feathers are edged in ash grey, its eyes glow a pale, ghostly blue,
## and wisps of grey smoke trail from its wing fingers.
func _ashen_raven() -> Node3D:
	var black := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#121016").lerp(Color("#2e2a48"), smoothstep(0.3, 0.9, n.y) * 0.55)
		return c.lerp(Color("#24283e"), smoothstep(0.2, 0.8, absf(n.x)) * 0.35)
	var feather_black := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#121016").lerp(Color("#2a2640"), smoothstep(0.3, 0.9, n.y) * 0.5)
		return c.lerp(Color("#8a8884"), smoothstep(0.86, 0.99, v) * 0.75)
	var b := flier({"coat": black, "flight": feather_black, "covert": feather_black, "tail_paint": feather_black, "arm": black,
		"body": [[Vector3(0, 0.0, 0.13), Vector3(0.025, 0.022, 0.022)], [Vector3(0, 0.0, 0.05), Vector3(0.06, 0.056, 0.062)], [Vector3(0, 0.005, -0.04), Vector3(0.07, 0.064, 0.074)], [Vector3(0, 0.022, -0.1), Vector3(0.056, 0.058, 0.064)]],
		"head_at": Vector3(0, 0.045, -0.12),
		"head": [[Vector3(0, 0.048, -0.1), Vector3(0.05, 0.05, 0.055)], [Vector3(0, 0.058, -0.14), Vector3(0.05, 0.048, 0.048)], [Vector3(0, 0.058, -0.17), Vector3(0.036, 0.036, 0.034)], [Vector3(0, 0.055, -0.185), Vector3(0.022, 0.026, 0.024)]],
		"bill": [Vector3(0, 0.056, -0.18), Vector3(0, 0.06, -0.215), Vector3(0, 0.052, -0.25), Vector3(0, 0.036, -0.272)], "bill_r": [0.022, 0.016, 0.009, 0.002], "bill_paint": func (p, n, v, w): return Color("#16141a").lerp(Color("#3a3848"), smoothstep(0.4, 0.9, n.y) * 0.5),
		"k": 1.6, "prim": 1.3, "chord": 1.25, "fingers": 1.0, "tail_n": 12, "tail_len": 0.16, "wedge": 0.45, "tail_spread": 0.3,
		"glass": glow_mat(Color("#b8b8c0"), 0.5, 0.35), "glass_from": 0.5, "glass_paint": func (p, n, v, w): return Color("#e0e0e8").lerp(Color("#80808a"), v)})
	var hs: Sculpt = b.head_sculpt
	var hk := hs.add_painter(func (p, n, v, w): return Color("#121016").lerp(Color("#6a6870"), smoothstep(0.7, 1.0, v) * 0.6))
	# Shaggy, pointed throat hackles hanging under the bill.
	for i in range(9):
		var x := (i - 4.0) * 0.011
		var at := Vector3(x, 0.03 - absf(x) * 0.3, -0.13 - (4.0 - absf(i - 4.0)) * 0.004)
		feather(hs, hk, at, Vector3(x * 3.0, -0.55, 0.8), 0.06, 0.009, Vector3(0, 0.2, -1).normalized(), 0.1)
	# Bristly nasal feathers lying forward over the base of the bill.
	for side: float in [-1.0, 1.0]:
		for i in range(4):
			var at := Vector3(side * (0.008 + i * 0.004), 0.072 - i * 0.004, -0.175)
			feather(hs, hk, at, Vector3(side * 0.15, -0.05, -1.0), 0.03, 0.005, Vector3.UP, -0.05)
	part(b.head, "Head", hs, shiny_mat(0.4))
	(root.get_node("Body") as MeshInstance3D).material_override = shiny_mat(0.4)
	var es := Sculpt.new(); var ep := es.add_painter(func (p, n, v, w): return Color("#c8e8ff"))
	for side: float in [-1.0, 1.0]: es.blob(Vector3(0.042 * side, 0.07, -0.152), Vector3.ONE * 0.0095, ep, {"lat": 4, "lon": 6})
	part(b.head, "GhostEyes", es, glow_mat(Color("#a8d8ff"), 2.0))
	rescale(2.5, Vector3(0, 0.5, 0))
	return wild_finish("Ashen Raven", {"head": b.head, "wings": b.wings, "tails": [b.tail]}, "ashen_raven", "bird")


## Gravemoss Snail, from the Roman snail: a big, rounded shell coiled in a low cone, its whorls
## swelling fast to a wide mouth with a pale lip, cream-brown with fine growth lines and soft
## darker bands; a long, wrinkled grey foot with a mottled skin, two long eye stalks and two
## short feelers. Hollowmourn touch: graveyard moss grows over the top of the shell, with
## little ghost-light mushrooms glowing pale blue in it.
func _gravemoss_snail() -> Node3D:
	var skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#9a9286").lerp(Color("#625a50"), clampf(n.y * 0.4 + 0.2, 0.0, 1.0))
		# A net of grooves between the skin's little tubercles.
		c = c.darkened(smoothstep(0.55, 0.8, absf(Sculpt.noise(p * 90.0))) * 0.35)
		return c.lerp(Color("#c8c0b0"), smoothstep(-0.2, -0.7, n.y) * 0.5)
	var foot := Sculpt.new(); var fp := foot.add_painter(skin)
	foot.loft([Vector3(0, 0.025, 0.38), Vector3(0, 0.035, 0.24), Vector3(0, 0.045, 0.04), Vector3(0, 0.06, -0.16), Vector3(0, 0.09, -0.3), Vector3(0, 0.125, -0.38), Vector3(0, 0.145, -0.42)],
		[Vector3(0.025, 0.012, 0.012), Vector3(0.075, 0.03, 0.03), Vector3(0.1, 0.045, 0.04), Vector3(0.095, 0.055, 0.045), Vector3(0.075, 0.06, 0.055), Vector3(0.06, 0.055, 0.055), Vector3(0.045, 0.045, 0.045)],
		fp, {"sides": 18, "per": 3, "shape": 2.3, "lump": 0.05, "lump_freq": 26.0})
	# The mantle collar where the body meets the shell.
	foot.loft([Vector3(0, 0.08, -0.12), Vector3(0, 0.1, -0.05), Vector3(0, 0.1, 0.06)], [Vector3(0.07, 0.04, 0.03), Vector3(0.09, 0.05, 0.04), Vector3(0.07, 0.04, 0.03)], fp, {"sides": 14, "per": 2})
	part(root, "Foot", foot)
	# The shell: a helicospiral, each whorl wider than the last and dropping down the axis,
	# which leans back and to the right.
	# Seen from the side the coil shows as a spiral: its axis points out to the left (tilted up a
	# little), the older whorls stepping out along it into a low spire, and the last whorl comes
	# over the top and down the front so the mouth opens downwards onto the foot.
	var axis := Vector3(-1.0, 0.28, 0.05).normalized()
	var U := (Vector3.UP - axis * axis.dot(Vector3.UP)).normalized()
	var F := axis.cross(U)
	var k := 0.13; var turns := 3.2; var theta_max := turns * TAU
	var r_end := 0.12
	var a0 := r_end / exp(k * theta_max)
	var centre := Vector3(0.035, 0.245, 0.05)
	var pts: Array = []; var rr: Array = []
	for i in range(70):
		var th := float(i) / 69.0 * theta_max
		var R := a0 * exp(k * th)
		var phi := th - theta_max + 2.2
		pts.append(centre + (U * cos(phi) + F * sin(phi)) * R + axis * (r_end - R) * 0.85)
		rr.append(R * 0.84)
	var shell := Sculpt.new()
	var shell_paint := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#d8b47a").lerp(Color("#9a6e3a"), clampf(Sculpt.fbm(p * 14.0) * 0.5 + 0.2, 0.0, 1.0))
		c = c.darkened(smoothstep(0.55, 0.95, sin(v * 520.0)) * 0.18)
		c = c.lerp(Color("#6a4a2a"), smoothstep(0.3, 0.9, w) * 0.35)
		# Two soft brown bands spiralling round with the whorls.
		c = c.lerp(Color("#7a5230"), smoothstep(0.55, 0.85, sin(w * TAU * 2.0 + 0.6)) * 0.4)
		var grow := smoothstep(0.62, 0.9, n.y + Sculpt.fbm(p * 9.0) * 0.45) * smoothstep(0.34, 0.42, p.y)
		return c.lerp(moss_color(p), grow)
	var sp := shell.add_painter(shell_paint)
	shell.tube(pts, rr, sp, {"sides": 16, "per": 1, "cap1": false, "ridges": 3, "ridge": 0.0, "cap_len": 0.6})
	# The pale, slightly flared lip round the mouth, and the dark inside.
	var end_dir: Vector3 = ((pts[-1] as Vector3) - (pts[-2] as Vector3)).normalized()
	var lip := shell.add_painter(func (p, n, v, w): return Color("#efe2c8"))
	var e1 := end_dir.cross(Vector3.UP).normalized(); var e2 := end_dir.cross(e1)
	var ring: Array = []; var ring_r: Array = []
	for i in range(17):
		var a := TAU * i / 16.0
		ring.append((pts[-1] as Vector3) + (e1 * cos(a) + e2 * sin(a)) * float(rr[-1]) * 1.02); ring_r.append(0.012)
	shell.tube(ring, ring_r, lip, {"sides": 6, "per": 1, "cap0": false, "cap1": false})
	shell.blob((pts[-1] as Vector3) - end_dir * float(rr[-1]) * 0.3, Vector3(rr[-1], rr[-1], 0.01) * 0.95, shell.add_painter(func (p, n, v, w): return Color("#3a2a1c")), {"lat": 4, "lon": 14, "basis": Basis.looking_at(end_dir, Vector3.FORWARD)})
	part(root, "Shell", shell)
	# Moss and ghost-light mushrooms on the crown of the shell.
	var top := Vector3(0, -9, 0)
	for p: Vector3 in pts: if p.y + 0.0 > top.y and pts.find(p) > 30: top = p
	top += Vector3(0, float(r_end) * 0.75, 0)
	var ms := Sculpt.new(); var mp := ms.add_painter(moss)
	moss_clump(ms, mp, top + Vector3(0.0, -0.02, 0.0), 0.055, 5)
	hanging(ms, ms.add_painter(func (p, n, v, w): return Color("#4c6a2a").lerp(Color("#7a9a44"), v)), [top + Vector3(0.07, -0.05, 0.03), top + Vector3(-0.06, -0.05, 0.05), top + Vector3(0.02, -0.06, -0.07)], 0.07, 0.009)
	part(root, "Moss", ms)
	var gs := Sculpt.new(); var stem := gs.add_painter(func (p, n, v, w): return Color("#c8d8e8")); var capp := gs.add_painter(func (p, n, v, w): return Color("#b8e0ff").lerp(Color("#ffffff"), clampf(n.y, 0.0, 1.0)))
	for m in [[Vector3(0.03, 0.0, 0.03), 0.06], [Vector3(-0.04, 0.0, -0.01), 0.045], [Vector3(0.0, 0.0, -0.05), 0.035]]:
		var at: Vector3 = top + (m[0] as Vector3) + Vector3(0, -0.01, 0); var size: float = m[1]
		gs.tube([at, at + Vector3(0, size * 0.75, 0)], [size * 0.12, size * 0.09], stem, {"sides": 5})
		mushroom_cap(gs, capp, at + Vector3(0, size * 0.75, 0), size * 0.9, Basis.IDENTITY)
	part(root, "GhostLights", gs, glow_mat(Color("#9ad0ff"), 1.4))
	var head := joint(root, "Head", Vector3(0, 0.13, -0.4))
	var hs := Sculpt.new(); var hp := hs.add_painter(skin)
	var eye := hs.add_painter(func (p, n, v, w): return Color("#141210"))
	for side: float in [-1.0, 1.0]:
		# Long eye stalks with a dark eye in each swollen tip, and short feelers below.
		hs.tube([Vector3(0.022 * side, 0.15, -0.4), Vector3(0.035 * side, 0.22, -0.44), Vector3(0.05 * side, 0.29, -0.46), Vector3(0.058 * side, 0.32, -0.465)], [0.011, 0.008, 0.0065, 0.009], hp, {"sides": 7, "per": 3})
		hs.blob(Vector3(0.06 * side, 0.327, -0.47), Vector3(0.008, 0.008, 0.008), eye, {"lat": 4, "lon": 6})
		hs.tube([Vector3(0.02 * side, 0.11, -0.43), Vector3(0.035 * side, 0.1, -0.48), Vector3(0.042 * side, 0.095, -0.5)], [0.009, 0.006, 0.005], hp, {"sides": 6, "per": 2})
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
		# Small black dots set in loose rows between the veins, like ermine fur.
		var cell := Vector2(fposmod(u * 7.0 + 0.5 + t * 0.6, 1.0) - 0.5, fposmod(t * 5.0, 1.0) - 0.5)
		var jitter := Sculpt.noise(Vector3(floorf(u * 7.0 + 0.5 + t * 0.6), floorf(t * 5.0), 3.0))
		return c.lerp(Color("#1a1818"), smoothstep(0.16, 0.11, cell.length()) * smoothstep(0.2, 0.35, t) * float(jitter > -0.35))
	var wm := StandardMaterial3D.new(); wm.vertex_color_use_as_albedo = true; wm.roughness = 0.9
	wm.emission_enabled = true; wm.emission = Color("#a8d0ff"); wm.emission_energy_multiplier = 0.2
	var m := moth(fur, dots, dots, wm, wm, true)
	rescale(2.0, Vector3(0, 0.42, 0))
	return wild_finish("Pallid Moth", {"head": m.head, "wings": m.wings, "wing_meshes": m.meshes}, "pallid_moth", "moth")


## Chimewing Manta, from the reef manta ray: a broad, thick-centred body that thins into long,
## swept, pointed wings with a curved leading edge; two rolled cephalic fins like horns either
## side of a wide, straight mouth at the very front; eyes on the sides of the head; a small
## dorsal fin and a thin whip tail; inky blue-black above with pale shoulder chevrons, white
## below. Prismere touch: crystal chimes hang on fine threads along the trailing edge of each
## wing and glow as they ring, and its back is speckled with tiny glinting facets.
func _chimewing_manta() -> Node3D:
	var skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#1c2432").lerp(Color("#30405a"), clampf(Sculpt.fbm(p * 8.0) * 0.6, 0.0, 1.0))
		# Pale shoulder chevrons angled back from the head.
		var chev := smoothstep(0.08, 0.03, absf((absf(p.x) - 0.14) * 0.8 - (p.z + 0.08) * 0.9)) * smoothstep(0.32, 0.12, absf(p.x)) * smoothstep(-0.2, -0.05, p.z) * smoothstep(0.15, -0.12, p.z)
		c = c.lerp(Color("#c8d0d8"), chev * smoothstep(0.2, 0.5, n.y) * 0.85)
		# Glinting crystal speckles over the back.
		c = c.lerp(Color("#b8e8ff"), smoothstep(0.86, 0.92, Sculpt.noise(p * 70.0)) * smoothstep(0.2, 0.6, n.y) * 0.7)
		var belly := Color("#e8ecf0").lerp(Color("#5a6470"), smoothstep(0.75, 0.82, Sculpt.noise(p * 26.0 + Vector3(3, 0, 1))) * 0.6)
		return c.lerp(belly, smoothstep(0.05, -0.25, n.y))
	var body := Sculpt.new(); var bp := body.add_painter(skin)
	body.loft([Vector3(0, 0.0, 0.26), Vector3(0, 0.005, 0.14), Vector3(0, 0.01, 0.0), Vector3(0, 0.008, -0.14), Vector3(0, 0.0, -0.24), Vector3(0, -0.005, -0.28)],
		[Vector3(0.05, 0.025, 0.02), Vector3(0.16, 0.05, 0.035), Vector3(0.2, 0.065, 0.045), Vector3(0.19, 0.055, 0.045), Vector3(0.14, 0.04, 0.035), Vector3(0.12, 0.028, 0.03)], bp, {"sides": 16, "per": 3, "shape": 2.3})
	# Small dorsal fin over the base of the tail.
	membrane(body, bp, [Vector3(0, 0.03, 0.17), Vector3(0, 0.025, 0.22)], [Vector3(0, 0.07, 0.23), Vector3(0, 0.035, 0.25)], 2, 0.004)
	var gill := body.add_painter(func (p, n, v, w): return Color("#9aa2ac"))
	for side: float in [-1.0, 1.0]:
		for i in range(5):
			body.blob(Vector3((0.1 + i * 0.008) * side, -0.04, -0.13 + i * 0.03), Vector3(0.028, 0.003, 0.004), gill, {"lat": 2, "lon": 5})
	part(root, "Body", body)
	var head := joint(root, "Head", Vector3(0, 0.0, -0.22))
	var hs := Sculpt.new(); var hp := hs.add_painter(skin)
	hs.loft([Vector3(0, -0.002, -0.2), Vector3(0, -0.005, -0.27), Vector3(0, -0.008, -0.3)], [Vector3(0.13, 0.034, 0.03), Vector3(0.12, 0.025, 0.022), Vector3(0.1, 0.016, 0.016)], hp, {"sides": 12, "per": 2, "shape": 2.6})
	# The wide, dark mouth across the front.
	hs.tube([Vector3(-0.085, -0.012, -0.29), Vector3(0, -0.014, -0.302), Vector3(0.085, -0.012, -0.29)], [0.006, 0.007, 0.006], hs.add_painter(func (p, n, v, w): return Color("#0e1218")), {"sides": 5, "per": 2})
	# Rolled cephalic fins: thin flaps curled into horns, pointing forward.
	var ce := hs.add_painter(skin)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(0.1 * side, -0.004, -0.29)
		hs.tube([at, at + Vector3(0.012 * side, 0.004, -0.04), at + Vector3(0.008 * side, 0.002, -0.08), at + Vector3(-0.004 * side, -0.004, -0.1)], [0.016, 0.013, 0.009, 0.003], ce, {"sides": 7, "per": 2, "flat": 0.55, "side": Vector3(side, 0.4, 0).normalized()})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.122, 0.006, -0.25), Vector3(-0.122, 0.006, -0.25)], 0.011, Color("#1a1e24"), false, Vector3(1, 0, -0.2))
	var wings: Array = []; var meshes: Array = []
	var chime := glow_mat(Color("#c8f0ff"), 1.4, 0.8)
	for side: float in [-1.0, 1.0]:
		var sh := Vector3(0.17 * side, 0.005, -0.04)
		var w := joint(root, "WingLeft" if side < 0 else "WingRight", sh)
		var ws := Sculpt.new(); var wp := ws.add_painter(skin)
		# Swept wing: the path bows forward then sweeps back to a sharp tip.
		var path := [sh + Vector3(-0.02 * side, 0, 0.04), sh + Vector3(0.16 * side, 0.015, 0.0), sh + Vector3(0.34 * side, 0.03, 0.06), sh + Vector3(0.5 * side, 0.03, 0.16), sh + Vector3(0.62 * side, 0.02, 0.27)]
		ws.tube(path, [0.19, 0.15, 0.1, 0.05, 0.004], wp, {"sides": 10, "per": 3, "flat": 0.1, "side": Vector3.UP, "cap1": false})
		meshes.append(part(w, "Wing", ws))
		var cs := Sculpt.new(); var cp := cs.add_painter(func (p, n, v, w2): return Color("#e8fcff").lerp(Color("#b8a8ff"), v))
		var th := cs.add_painter(func (p, n, v, w2): return Color("#e0f0ff"))
		for i in range(4):
			var t := 0.3 + i * 0.17
			var i0 := mini(int(t * 4.0), 3)
			var c: Vector3 = (path[i0] as Vector3).lerp(path[i0 + 1], t * 4.0 - i0)
			var edge := c + Vector3(0.0, -0.01, lerpf(0.15, 0.02, t))
			var drop := 0.04 + 0.02 * float(i % 2)
			cs.tube([edge, edge + Vector3(0, -drop, 0)], [0.0018, 0.0018], th, {"sides": 3, "per": 1})
			var hang := edge + Vector3(0, -drop, 0)
			cs.crystal(hang + Vector3(0, -0.075 + t * 0.025, 0), Vector3(0, 1, 0), 0.03, 0.013, cp, 6)
			cs.crystal(hang, Vector3(0, -1, 0.05), 0.15 - t * 0.05, 0.017, cp, 6)
		part(w, "Chimes", cs, chime)
		wings.append(w)
	var tail := joint(root, "Tail", Vector3(0, 0.0, 0.26))
	var ts := Sculpt.new(); var tp := ts.add_painter(skin)
	ts.tube([Vector3(0, 0.0, 0.26), Vector3(0, 0.01, 0.4), Vector3(0, 0.0, 0.58)], [0.014, 0.007, 0.0015], tp, {"sides": 5, "per": 2})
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


## Geode Tortoise, from the leopard tortoise: a tall, steep-sided dome of a shell built from
## raised, pyramid-like plates (five down the spine, four down each side, a ring of smaller
## ones round the rim), each with a pale centre and rings of growth around it; thick column
## legs armoured with big scales, a beaked head on a wrinkled neck and a stubby tail. Prismere
## touch: the shell is weathered stone, cracked open along the spine like a geode and lined
## with violet crystal points that glow from within; its plates are rimmed in faint violet.
func _geode_tortoise() -> Node3D:
	var skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#7a6a52").lerp(Color("#4a3e30"), clampf(Sculpt.noise(p * 70.0) * 0.6 + n.y * 0.3, 0.0, 1.0))
		# Big rounded scales on the limbs: a darker net between them.
		return c.darkened(smoothstep(0.5, 0.85, absf(Sculpt.noise(p * 45.0))) * 0.35)
	# The plates of the shell, as directions from the dome's centre.
	var C := Vector3(0, 0.15, 0.0); var R := Vector3(0.3, 0.3, 0.37)
	var centres: Array = []
	for i in range(5): centres.append(Vector3(0, cos(deg_to_rad(-58.0 + i * 29.0)), sin(deg_to_rad(-58.0 + i * 29.0))))
	for side: float in [-1.0, 1.0]:
		for i in range(4):
			var a := deg_to_rad(-48.0 + i * 32.0)
			centres.append(Vector3(side * 0.72, 0.62, 0.0).normalized().rotated(Vector3.RIGHT, -a))
		for i in range(11):
			var a := deg_to_rad(-80.0 + i * 16.0)
			centres.append(Vector3(side * cos(a), 0.12, sin(a)).normalized())
	centres.append(Vector3(0, 0.12, -1).normalized()); centres.append(Vector3(0, 0.12, 1).normalized())
	var cells := func (p: Vector3) -> Vector3:
		# Nearest and second-nearest plate (as distance on the unit dome) and which one.
		var d := ((p - C) / R).normalized()
		var d1 := 9.0; var d2 := 9.0; var best := 0
		for k in range(centres.size()):
			var dd: float = d.distance_to(centres[k])
			if dd < d1: d2 = d1; d1 = dd; best = k
			elif dd < d2: d2 = dd
		return Vector3(d1, d2, best)
	var stone := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c3: Vector3 = cells.call(p)
		var c := Color("#8a8070").lerp(Color("#55504a"), clampf(Sculpt.fbm(p * 9.0) * 0.7 + 0.15, 0.0, 1.0))
		# Growth rings round each plate's pale centre.
		c = c.darkened(smoothstep(0.55, 0.9, sin(c3.x * 95.0)) * 0.16)
		c = c.lerp(Color("#c8bca0"), smoothstep(0.12, 0.03, c3.x) * 0.6)
		var seam := smoothstep(0.03, 0.008, c3.y - c3.x)
		c = c.lerp(Color("#2a2622"), seam * 0.85)
		return c.lerp(Color("#6a58a0"), seam * smoothstep(0.6, 0.95, n.y) * 0.25)
	var claws := func (s: Sculpt, at: Vector3) -> void:
		var cp := s.add_painter(func (p, n, v, w): return Color("#3a3028"))
		for t in range(4): s.crystal(at + Vector3((t - 1.5) * 0.018, 0.0, -0.035), Vector3(0, -0.3, -1), 0.022, 0.008, cp, 4)
	var q := quad({"coat": skin, "torso": [[0.25, 0.2, 0.1, 0.18], [0.0, 0.22, 0.09, 0.22], [-0.25, 0.2, 0.1, 0.18]], "leg_up": Vector3.FORWARD,
		"neck": [[Vector3(0, 0.15, -0.3), Vector3(0.06, 0.055, 0.055)], [Vector3(0, 0.18, -0.4), Vector3(0.05, 0.048, 0.048)], [Vector3(0, 0.205, -0.46), Vector3(0.045, 0.045, 0.045)]],
		"head_at": Vector3(0, 0.21, -0.44),
		"head": [[Vector3(0, 0.215, -0.45), Vector3(0.05, 0.048, 0.048)], [Vector3(0, 0.222, -0.5), Vector3(0.055, 0.05, 0.05)], [Vector3(0, 0.205, -0.55), Vector3(0.035, 0.033, 0.034)], [Vector3(0, 0.19, -0.575), Vector3(0.02, 0.022, 0.02)]],
		"fore": [[Vector3(0.18, 0.17, -0.24), Vector3(0.062, 0.062, 0.062)], [Vector3(0.25, 0.11, -0.3), Vector3(0.058, 0.058, 0.058)], [Vector3(0.26, 0.03, -0.3), Vector3(0.054, 0.054, 0.054)]],
		"fore_knee": 1,
		"hind": [[Vector3(0.18, 0.17, 0.24), Vector3(0.068, 0.068, 0.068)], [Vector3(0.22, 0.1, 0.29), Vector3(0.064, 0.064, 0.064)], [Vector3(0.22, 0.03, 0.29), Vector3(0.058, 0.058, 0.058)]],
		"hind_knee": 1, "foot": claws})
	part(root, "Body", q.body)
	var shell := Sculpt.new(); var sp := shell.add_painter(stone)
	# A dome with a nearly flat underside: lofted front to back, each slice a half-ellipse.
	var dpts: Array = []; var dsec: Array = []
	for i in range(13):
		var t := lerpf(-0.97, 0.97, float(i) / 12.0)
		var f := sqrt(1.0 - t * t)
		dpts.append(C + Vector3(0, 0, t * R.z)); dsec.append(Vector3(R.x * f, R.y * pow(f, 0.8), 0.06 * f + 0.01))
	shell.loft(dpts, dsec, sp, {"sides": 24, "per": 2, "cap_len": 0.4})
	# Each plate stands up a little from the dome, steepest on the spine.
	for k in range(centres.size()):
		var d: Vector3 = centres[k]
		var at := C + d * R
		var nrm := (d / R).normalized()
		var tg := nrm.cross(Vector3.FORWARD if absf(nrm.z) < 0.9 else Vector3.RIGHT).normalized()
		var b := Basis(tg, nrm, tg.cross(nrm)).orthonormalized()
		var big := 1.0 if d.y > 0.3 else 0.62
		shell.blob(at - nrm * 0.02, Vector3(0.085 * big, 0.034 * big, 0.085 * big), sp, {"lat": 4, "lon": 8, "basis": b})
	# The flared rim where shell meets body, a little up-turned over the legs.
	var rim: Array = []; var rimr: Array = []
	for i in range(25):
		var a := TAU * i / 24.0
		var d := Vector3(sin(a), 0.1, -cos(a)).normalized()
		rim.append(C + d * R * 1.02 + Vector3(0, 0.01 + 0.015 * absf(cos(a)), 0)); rimr.append(0.032)
	shell.tube(rim, rimr, sp, {"sides": 6, "per": 1, "flat": 0.45, "side": Vector3.UP, "cap0": false, "cap1": false})
	shell.blob(Vector3(0, 0.1, 0.0), Vector3(0.27, 0.045, 0.34), shell.add_painter(func (p, n, v, w): return Color("#b8a888").darkened(smoothstep(0.6, 0.9, sin(p.z * 40.0)) * 0.25)), {"lat": 4, "lon": 16})
	part(root, "Shell", shell)
	# The geode: a crack along the spine, lined with violet crystal points.
	var gs := Sculpt.new(); var gp := gs.add_painter(func (p, n, v, w): return Color("#9a70f0").lerp(Color("#f4e8ff"), v))
	var rimp := gs.add_painter(func (p, n, v, w): return Color("#e8e0d8").lerp(Color("#b8a8d8"), smoothstep(0.4, -0.2, n.y)))
	gs.loft([Vector3(0, 0.43, -0.2), Vector3(0, 0.46, -0.08), Vector3(0, 0.47, 0.04), Vector3(0, 0.45, 0.16)], [Vector3(0.04, 0.02, 0.03), Vector3(0.08, 0.025, 0.03), Vector3(0.085, 0.025, 0.03), Vector3(0.045, 0.02, 0.03)], rimp, {"sides": 12, "per": 2})
	for i in range(22):
		var z := lerpf(-0.17, 0.14, float(i) / 21.0)
		var half := 0.06 * sin(PI * (z + 0.2) / 0.36)
		var x := Sculpt.noise(Vector3(i, 3, 0)) * half
		var dir := Vector3(x * 5.0 + Sculpt.noise(Vector3(i, 7, 1)) * 0.5, 1.0, Sculpt.noise(Vector3(i, 9, 2)) * 0.5).normalized()
		gs.crystal(Vector3(x, 0.455, z), dir, 0.07 + 0.07 * absf(Sculpt.noise(Vector3(i, 1, 4))), 0.017 + 0.008 * absf(Sculpt.noise(Vector3(i, 5, 5))), gp, 6)
	part(root, "Geode", gs, glass_mat(Color("#c8a8ff"), 0.85, 0.8))
	var head: Node3D = q.head
	var hs: Sculpt = q.head_sculpt
	var beak := hs.add_painter(func (p, n, v, w): return Color("#3a3028"))
	hs.tube([Vector3(-0.022, 0.19, -0.565), Vector3(0, 0.178, -0.585), Vector3(0.022, 0.19, -0.565)], [0.006, 0.008, 0.006], beak, {"sides": 5, "per": 2})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.04, 0.232, -0.52), Vector3(-0.04, 0.232, -0.52)], 0.011, Color("#2a1a0e"), false, Vector3(1, 0.1, -0.5))
	var tails := tail_chain([Vector3(0, 0.13, 0.37), Vector3(0, 0.1, 0.43), Vector3(0, 0.08, 0.46)], [0.025, 0.018, 0.005], skin, [[0, 2]], {"sides": 6})
	return wild_finish("Geode Tortoise", {"head": head, "legs": q.legs, "knees": q.knees, "tails": tails}, "geode_tortoise", "tortoise")


## Opaline Otter, from the Eurasian otter: a long, low, muscular body carried close to the
## ground, a thick neck barely narrower than the broad, flat head, a short blunt muzzle with
## big whisker pads, small round ears set low, eyes high on the head, short legs with big
## webbed feet, and a thick tail that tapers to a point; rich brown, the throat and chest pale
## cream. Prismere touch: its wet fur shimmers with opal colours along the back, and it carries
## a polished opal in its mouth.
func _opaline_otter() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#4a3020").lerp(Color("#2a1a10"), clampf(n.y * 0.5 + Sculpt.fbm(Vector3(p.x * 14.0, p.y * 14.0, p.z * 5.0)) * 0.45, 0.0, 1.0))
		# A faint opal play of colour along the wet back: teal, sky blue and a touch of gold.
		var shimmer := Sculpt.noise(p * 7.0 + n * 1.5) * 0.5 + 0.5
		var opal := Color("#3a8a8a").lerp(Color("#5a7ac8"), shimmer).lerp(Color("#c8a040"), smoothstep(0.75, 0.95, shimmer))
		c = c.lerp(opal, smoothstep(0.55, 0.95, n.y) * 0.22)
		var throat := smoothstep(-0.3, -0.7, n.y) * smoothstep(-0.18, -0.32, p.z)
		throat = maxf(throat, smoothstep(-0.1, -0.5, n.y) * smoothstep(-0.44, -0.5, p.z))
		return c.lerp(Color("#dcc8a8"), throat)
	var webbed := func (s: Sculpt, at: Vector3) -> void:
		var fp := s.add_painter(func (p, n, v, w): return Color("#3a2618").lerp(Color("#5a3e2a"), clampf(n.y, 0.0, 1.0) * 0.4))
		s.blob(at + Vector3(0, -0.004, -0.02), Vector3(0.03, 0.011, 0.036), fp, {"lat": 4, "lon": 9})
		for t in range(5):
			var a := (t - 2.0) * 0.32
			var dir := Vector3(sin(a), -0.05, -cos(a))
			s.tube([at + Vector3(0, -0.004, -0.02), at + Vector3(0, -0.006, -0.02) + dir * 0.042], [0.008, 0.005], fp, {"sides": 4, "per": 1})
	var T := [[0.36, 0.22, 0.12, 0.06], [0.28, 0.27, 0.08, 0.108], [0.18, 0.29, 0.075, 0.122], [0.04, 0.3, 0.07, 0.124], [-0.12, 0.295, 0.075, 0.118], [-0.25, 0.285, 0.095, 0.105], [-0.34, 0.275, 0.122, 0.09]]
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.roughness = 0.55; mat.metallic_specular = 0.6
	mat.albedo_texture = material.albedo_texture; mat.uv1_triplanar = true; mat.uv1_scale = material.uv1_scale
	var q := quad({"coat": coat, "torso": T, "material": mat,
		"neck": [[Vector3(0, 0.2, -0.3), Vector3(0.09, 0.085, 0.085)], [Vector3(0, 0.225, -0.38), Vector3(0.082, 0.072, 0.072)], [Vector3(0, 0.25, -0.43), Vector3(0.075, 0.065, 0.065)]],
		"head_at": Vector3(0, 0.26, -0.44),
		"head": [[Vector3(0, 0.255, -0.4), Vector3(0.06, 0.055, 0.055)], [Vector3(0, 0.27, -0.45), Vector3(0.078, 0.058, 0.058)], [Vector3(0, 0.27, -0.5), Vector3(0.074, 0.05, 0.05)], [Vector3(0, 0.258, -0.55), Vector3(0.056, 0.038, 0.04)], [Vector3(0, 0.25, -0.58), Vector3(0.045, 0.03, 0.033)]],
		"head_shape": 2.5,
		"fore": [[Vector3(0.07, 0.15, -0.24), Vector3(0.04, 0.045, 0.045)], [Vector3(0.082, 0.075, -0.25), Vector3(0.028, 0.03, 0.03)], [Vector3(0.088, 0.026, -0.27), Vector3(0.021, 0.021, 0.021)]],
		"fore_knee": 1,
		"hind": [[Vector3(0.072, 0.16, 0.22), Vector3(0.052, 0.07, 0.07)], [Vector3(0.09, 0.08, 0.17), Vector3(0.034, 0.036, 0.036)], [Vector3(0.095, 0.026, 0.23), Vector3(0.022, 0.022, 0.022)]],
		"hind_knee": 1, "foot": webbed})
	part(root, "Body", q.body, mat)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	# Whisker pads, the big dark nose, small round ears set low on the sides.
	for side: float in [-1.0, 1.0]:
		hs.blob(Vector3(0.03 * side, 0.245, -0.565), Vector3(0.03, 0.026, 0.028), hp, {"lat": 5, "lon": 8})
		hs.blob(Vector3(0.068 * side, 0.3, -0.44), Vector3(0.016, 0.014, 0.008), hp, {"lat": 4, "lon": 7})
	hs.blob(Vector3(0, 0.265, -0.595), Vector3(0.022, 0.014, 0.012), hs.add_painter(func (p, n, v, w): return Color("#141010")), {"lat": 4, "lon": 7})
	var wp := hs.add_painter(func (p, n, v, w): return Color(0.92, 0.9, 0.86))
	for side: float in [-1.0, 1.0]:
		for i in range(4):
			var at := Vector3(0.045 * side, 0.25 - i * 0.006, -0.57)
			hs.tube([at, at + Vector3(0.085 * side, 0.012 - i * 0.012, 0.03)], [0.0016, 0.0006], wp, {"sides": 3, "per": 1})
	part(head, "Head", hs, mat)
	eyes(head, [Vector3(0.048, 0.298, -0.5), Vector3(-0.048, 0.298, -0.5)], 0.012, Color("#120c0a"), false, Vector3(0.8, 0.4, -0.6))
	var os := Sculpt.new(); var op := os.add_painter(func (p, n, v, w): return Color.from_hsv(fposmod(Sculpt.noise(p * 80.0) * 0.6 + n.x * 0.4, 1.0), 0.45, 0.95))
	os.blob(Vector3(0, 0.235, -0.585), Vector3(0.026, 0.02, 0.022), op, {"lat": 6, "lon": 9})
	var om := shiny_mat(0.05); om.emission_enabled = true; om.emission = Color("#c8e8ff"); om.emission_energy_multiplier = 0.4
	part(head, "Opal", os, om)
	var tails := tail_chain([Vector3(0, 0.18, 0.33), Vector3(0, 0.15, 0.45), Vector3(0, 0.11, 0.57), Vector3(0, 0.07, 0.68), Vector3(0, 0.045, 0.77)], [0.058, 0.048, 0.035, 0.022, 0.006], coat, [[0, 2], [2, 4]], {"sides": 12})
	for t: Node3D in tails:
		for m in t.get_children(): if m is MeshInstance3D: m.mesh.surface_set_material(0, mat)
	return wild_finish("Opaline Otter", {"head": head, "legs": q.legs, "knees": q.knees, "tails": tails}, "opaline_otter", "otter")


## Prismhart, from the fallow deer: a rich rufous coat spotted white, a white rump outlined in
## black, a black-striped tail and broad palmate antlers. Prismere touch: the antlers are
## clear prism crystal that splits light into colours.
func _prismhart() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#9a5428").lerp(Color("#6a3618"), clampf(n.y * 0.45 + Sculpt.fbm(Vector3(p.x * 8.0, p.y * 8.0, p.z * 3.0)) * 0.4, 0.0, 1.0))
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
	# Prism antlers grown as crystal: each beam is a six-sided crystal column with a crystal
	# brow tine, crowned by a broad, palm-like fan of flat-faced crystal blades that splits
	# the light into rainbow colours from root to tip.
	var cs := Sculpt.new()
	var prism := cs.add_painter(func (p, n, v, w): return Color.from_hsv(fposmod(0.55 + v * 0.45 + n.x * 0.12 + n.z * 0.08, 1.0), 0.32 + v * 0.2, 1.0))
	for side: float in [-1.0, 1.0]:
		var b0 := Vector3(0.045 * side, 1.5, -0.68)
		cs.blob(b0 + Vector3(0, 0.015, 0), Vector3(0.03, 0.022, 0.03), prism, {"lat": 3, "lon": 6})
		var beam := Vector3(0.45 * side, 1.0, 0.18).normalized()
		cs.crystal(b0, beam, 0.2, 0.022, prism, 6, 0.3)
		cs.crystal(b0 + beam * 0.05, Vector3(0.25 * side, 0.55, -1.0).normalized(), 0.13, 0.013, prism, 6)
		var b1 := b0 + beam * 0.15
		# The palm: blades fanned out in a plane opening up and back from the beam.
		for i in range(7):
			var t := float(i) / 6.0
			var dir := Vector3(side * lerpf(0.75, 0.15, t), lerpf(0.5, 1.0, sin(PI * t * 0.8)), lerpf(-0.35, 0.95, t)).normalized()
			var length := lerpf(0.16, 0.24, sin(PI * t)) + 0.03 * Sculpt.noise(Vector3(i, side, 3))
			cs.crystal(b1 + dir * 0.01, dir, length, lerpf(0.024, 0.016, absf(t - 0.5) * 2.0), prism, 4, 0.785)
		for i in range(4):
			var t := float(i) / 3.0
			var dir := Vector3(side * lerpf(0.55, 0.3, t), 1.0, lerpf(0.0, 0.6, t)).normalized()
			cs.crystal(b1 + dir * 0.02, dir, 0.1, 0.012, prism, 6)
	part(head, "PrismAntlers", cs, glass_mat(Color("#e8f4ff"), 0.82, 0.6))
	var tails := tail_chain([Vector3(0, 0.95, 0.57), Vector3(0, 0.9, 0.63), Vector3(0, 0.82, 0.66)], [0.035, 0.032, 0.02], func (p, n, v, w): return Color("#f6efe2").lerp(Color("#1e1612"), smoothstep(0.0, 0.4, n.y + n.z * 0.4)), [[0, 2]], {"sides": 7})
	return wild_finish("Prismhart", {"head": head, "legs": q.legs, "knees": q.knees, "ears": ears, "tails": tails, "features": {"seedlit_antlers": head.get_node("PrismAntlers")}}, "prismhart", "deer")


## Quartz Hare, from the mountain hare in its winter coat: white all over but for the black
## tips of its shorter ears, round-headed and thick-furred, with broad furry hind feet for
## the snow. Prismere touch: clusters of clear quartz grow from its shoulders and the tips of
## its ears.
func _quartz_hare() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#f2f2f0").lerp(Color("#c8ccd4"), clampf(-n.y * 0.4 + Sculpt.fbm(p * 18.0) * 0.4, 0.0, 1.0))
		# A faint frost-blue cast over the back, as a mountain hare keeps into winter.
		return c.lerp(Color("#b8c4d8"), smoothstep(0.4, 0.95, n.y) * 0.3 * clampf(Sculpt.fbm(p * 9.0) + 0.6, 0.0, 1.0))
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
