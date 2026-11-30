extends "res://tools/sculpt_regional_wildlife.gd"
## Regional wildlife, batch 2: the Windbell Plains (open grassland where the wind rings the
## bells) and the Sunspire Dunes (desert, oasis and sun). Each is the real animal's anatomy
## with a touch of its region.


func build(variant: String) -> Node3D:
	root = Node3D.new()
	material.uv1_scale = Vector3.ONE * (4.0 if variant in ["goldmane_antelope", "shadeback_camel", "reedcrest_crane", "oasis_ibis"] else 7.0)
	match variant:
		"goldmane_antelope": return _goldmane_antelope()
		"meadowhopper": return _meadowhopper()
		"reedcrest_crane": return _reedcrest_crane()
		"streamback_turtle": return _streamback_turtle()
		"windtail_hare": return _windtail_hare()
		"amber_scarab": return _amber_scarab()
		"dune_jerboa": return _dune_jerboa()
		"oasis_ibis": return _oasis_ibis()
		"sandshell_lizard": return _sandshell_lizard()
		"shadeback_camel": return _shadeback_camel()
	return null


# ------------------------------------------------------------------ shared

func shiny_mat(roughness := 0.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = roughness; m.metallic_specular = 0.8
	return m


## An insect: six legs, each a femur and tibia on hip and knee joints. `legs` rows are
## [hip, knee, foot, femur radius, tibia radius] for the right side, front to back.
func insect_legs(rows: Array, paint: Callable) -> Array:
	var legs: Array = []; var knees: Array = []
	var names := ["Fore", "Mid", "Hind"]
	for i in range(rows.size()):
		for side: float in [-1.0, 1.0]:
			var r: Array = rows[i]
			var m := Vector3(side, 1, 1)
			var hip_at: Vector3 = (r[0] as Vector3) * m; var knee_at: Vector3 = (r[1] as Vector3) * m; var foot_at: Vector3 = (r[2] as Vector3) * m
			var hip := joint(root, names[i] + ("Left" if side < 0 else "Right") + "Leg", hip_at)
			var us := Sculpt.new(); var up := us.add_painter(paint)
			us.tube([hip_at, hip_at.lerp(knee_at, 0.5) + Vector3(0, float(r[3]) * 0.4, 0), knee_at], [float(r[3]) * 0.8, float(r[3]), float(r[3]) * 0.6], up, {"sides": 6, "per": 2})
			part(hip, "Femur", us)
			var knee := joint(hip, "Knee", knee_at)
			var ls := Sculpt.new(); var lp := ls.add_painter(paint)
			ls.tube([knee_at, knee_at.lerp(foot_at, 0.5), foot_at, foot_at + Vector3(0.012 * side, -0.004, -0.02)], [float(r[4]), float(r[4]) * 0.85, float(r[4]) * 0.6, float(r[4]) * 0.3], lp, {"sides": 5, "per": 2})
			part(knee, "Tibia", ls)
			legs.append(hip); knees.append(knee)
	return [legs, knees]


## A long-legged wading bird standing: body, a long S-neck, two stilt legs with the ankle
## as the folding joint, three toes forward and one back, and wings spread so the game can
## fold them along the body.
func wader(spec: Dictionary) -> Dictionary:
	var body := Sculpt.new(); var bp := body.add_painter(spec.coat)
	var bpts: Array = []; var bsec: Array = []
	for row in spec.body: bpts.append(row[0]); bsec.append(row[1])
	body.loft(bpts, bsec, bp, {"sides": 14, "per": 3, "cap_len": 0.7})
	var npts: Array = []; var nsec: Array = []
	for row in spec.neck: npts.append(row[0]); nsec.append(row[1])
	body.loft(npts, nsec, body.add_painter(spec.get("neck_paint", spec.coat)), {"sides": 10, "per": 3, "cap0": false, "cap_len": 0.4})
	var head := joint(root, "Head", spec.head_at)
	var hs := Sculpt.new(); var hp := hs.add_painter(spec.get("face", spec.coat))
	var hpts: Array = []; var hsec: Array = []
	for row in spec.head: hpts.append(row[0]); hsec.append(row[1])
	hs.loft(hpts, hsec, hp, {"sides": 12, "per": 3, "cap_len": 0.5})
	var bill := hs.add_painter(spec.bill_paint)
	hs.tube(spec.bill, spec.bill_r, bill, {"sides": 8, "per": 3, "flat": 0.8, "side": Vector3.UP, "cap1": false})
	var legs: Array = []; var knees: Array = []
	var lpaint: Callable = spec.leg_paint
	for side: float in [-1.0, 1.0]:
		var m := Vector3(side, 1, 1)
		var pts: Array = spec.leg.map(func (p): return (p as Vector3) * m)
		var hip := joint(root, ("Left" if side < 0 else "Right") + "Leg", pts[0])
		var us := Sculpt.new(); var up := us.add_painter(spec.get("thigh_paint", lpaint))
		us.tube(pts.slice(0, 2), spec.leg_r.slice(0, 2), up, {"sides": 8, "per": 3})
		part(hip, "Upper", us)
		var knee := joint(hip, "Knee", pts[1])
		var ls := Sculpt.new(); var lp := ls.add_painter(lpaint)
		ls.tube(pts.slice(1), spec.leg_r.slice(1), lp, {"sides": 6, "per": 2})
		var foot: Vector3 = pts[-1]
		var toe: float = spec.toe
		for a: float in [-0.5, 0.0, 0.5]:
			ls.tube([foot, foot + Vector3(sin(a), -0.01 / toe, -cos(a)) * toe], [0.008 * toe / 0.1, 0.004 * toe / 0.1], lp, {"sides": 4, "per": 1})
		ls.tube([foot, foot + Vector3(0, -0.005, 0.4) * toe], [0.006 * toe / 0.1, 0.003 * toe / 0.1], lp, {"sides": 4, "per": 1})
		part(knee, "Lower", ls)
		legs.append(hip); knees.append(knee)
	var wings: Array = []
	for side: float in [-1.0, 1.0]:
		wings.append(bird_wing(side, Vector3(0.1 * side, spec.wing_y, spec.wing_z), spec.wing_k, spec.flight, spec.covert, spec.coat))
	return {"body": body, "head": head, "head_sculpt": hs, "head_painter": hp, "legs": legs, "knees": knees, "wings": wings}


# ------------------------------------------------------------------ Windbell Plains

## Goldmane Antelope, from the impala: slender and long-legged, red-fawn above with a paler
## band along the flank, white belly, black stripes on the rump and tail, and (males) long
## ringed lyre-shaped horns. Windbell touch: a mane of golden hair along its neck that
## streams in the wind, and a glint of gold on the horn tips.
static func impala_coat(p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
	var c := Color("#b0703c").lerp(Color("#8c5430"), clampf(n.y * 0.5 + Sculpt.fbm(Vector3(p.x * 8.0, p.y * 8.0, p.z * 3.0)) * 0.4, 0.0, 1.0))
	c = c.lerp(Color("#d4a470"), smoothstep(0.25, 0.0, n.y) * smoothstep(-0.5, -0.2, n.y) * smoothstep(0.55, 0.75, p.y))
	c = c.lerp(Color("#f2ebde"), smoothstep(-0.45, -0.8, n.y))
	# Black stripes down the back of each thigh.
	c = c.lerp(Color("#1e1612"), smoothstep(0.012, 0.004, absf(absf(p.x) - 0.075)) * smoothstep(0.35, 0.6, n.z) * smoothstep(0.6, 0.75, p.y) * smoothstep(0.4, 0.5, p.z))
	return c.lerp(Color("#3a2618"), smoothstep(0.24, 0.1, p.y) * 0.5)


func _goldmane_antelope() -> Node3D:
	var coat := Callable(self, "impala_coat")
	var face := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := impala_coat(p, n, v, w)
		c = c.lerp(Color("#f2ebde"), smoothstep(1.34, 1.31, p.y) * smoothstep(-0.85, -0.9, p.z))
		return c.lerp(Color("#f0e6d6"), smoothstep(0.012, 0.0, absf(p.y - 1.44 + (p.z + 0.72) * 0.3)) * smoothstep(0.03, 0.05, absf(p.x)) * 0.7)
	var T := [[0.52, 0.93, 0.8, 0.06], [0.46, 0.96, 0.72, 0.13], [0.32, 0.97, 0.67, 0.16], [0.1, 0.95, 0.64, 0.17], [-0.12, 0.97, 0.6, 0.18], [-0.3, 1.02, 0.58, 0.17], [-0.43, 1.0, 0.64, 0.14], [-0.51, 0.93, 0.73, 0.08]]
	var q := quad({"coat": coat, "face": face, "torso": T,
		"neck": [[Vector3(0, 0.88, -0.36), Vector3(0.11, 0.18, 0.2)], [Vector3(0, 1.08, -0.5), Vector3(0.085, 0.11, 0.13)], [Vector3(0, 1.28, -0.6), Vector3(0.065, 0.07, 0.08)], [Vector3(0, 1.38, -0.64), Vector3(0.055, 0.055, 0.06)]],
		"head_at": Vector3(0, 1.4, -0.66),
		"head": [[Vector3(0, 1.44, -0.63), Vector3(0.05, 0.05, 0.05)], [Vector3(0, 1.44, -0.68), Vector3(0.065, 0.055, 0.06)], [Vector3(0, 1.41, -0.74), Vector3(0.058, 0.05, 0.058)], [Vector3(0, 1.36, -0.83), Vector3(0.04, 0.04, 0.045)], [Vector3(0, 1.32, -0.9), Vector3(0.032, 0.032, 0.035)], [Vector3(0, 1.31, -0.93), Vector3(0.025, 0.024, 0.025)]],
		"fore": [[Vector3(0.1, 0.9, -0.33), Vector3(0.055, 0.13, 0.1)], [Vector3(0.115, 0.66, -0.3), Vector3(0.045, 0.055, 0.065)], [Vector3(0.1, 0.5, -0.32), Vector3(0.03, 0.038, 0.035)], [Vector3(0.095, 0.36, -0.33), Vector3(0.026, 0.032, 0.028)], [Vector3(0.09, 0.22, -0.33), Vector3(0.017, 0.02, 0.018)], [Vector3(0.09, 0.1, -0.34), Vector3(0.021, 0.024, 0.024)], [Vector3(0.09, 0.055, -0.37), Vector3(0.019, 0.021, 0.021)]],
		"fore_knee": 3,
		"hind": [[Vector3(0.085, 0.86, 0.36), Vector3(0.065, 0.13, 0.15)], [Vector3(0.12, 0.66, 0.28), Vector3(0.055, 0.09, 0.1)], [Vector3(0.11, 0.55, 0.4), Vector3(0.036, 0.042, 0.065)], [Vector3(0.1, 0.46, 0.47), Vector3(0.024, 0.026, 0.05)], [Vector3(0.09, 0.26, 0.44), Vector3(0.017, 0.02, 0.019)], [Vector3(0.09, 0.1, 0.42), Vector3(0.021, 0.024, 0.024)], [Vector3(0.09, 0.055, 0.4), Vector3(0.019, 0.021, 0.021)]],
		"hind_knee": 3, "foot": hoof_foot(0.034)})
	part(root, "Body", q.body)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	hs.blob(Vector3(0, 1.315, -0.945), Vector3(0.025, 0.016, 0.01), hs.add_painter(func (p, n, v, w): return Color("#1a1412")), {"lat": 4, "lon": 7})
	# Ringed lyre horns: up and back, out, up again, and the tips turning forward.
	var hornp := hs.add_painter(func (p, n, v, w): return Color("#2a2018").lerp(Color("#6a5a48"), smoothstep(0.6, 0.9, v)).lerp(Color("#f0c860"), smoothstep(0.9, 0.98, v)))
	for side: float in [-1.0, 1.0]:
		var b0 := Vector3(0.033 * side, 1.47, -0.67)
		hs.tube([b0, b0 + Vector3(0.04 * side, 0.12, 0.08), b0 + Vector3(0.09 * side, 0.26, 0.1), b0 + Vector3(0.1 * side, 0.38, 0.06), b0 + Vector3(0.08 * side, 0.46, 0.0)], [0.024, 0.02, 0.016, 0.011, 0.003], hornp, {"sides": 7, "per": 3, "bands": 11, "band": 0.16, "cap0": false, "cap1": false})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.056, 1.445, -0.72), Vector3(-0.056, 1.445, -0.72)], 0.016, Color("#1a100a"), false, Vector3(1, 0.05, -0.3))
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var e := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.05 * side, 1.47, -0.65))
		var es := Sculpt.new(); var ep := es.add_painter(func (p, n, v, w): return Color("#a8683a").lerp(Color("#f0e2d0"), smoothstep(0.0, -0.5, n.z) * 0.8).lerp(Color("#1e1612"), smoothstep(0.85, 1.0, v)))
		es.tube([Vector3(0.05 * side, 1.47, -0.65), Vector3(0.11 * side, 1.52, -0.64), Vector3(0.17 * side, 1.56, -0.63)], [0.024, 0.036, 0.004], ep, {"sides": 7, "per": 2, "cap1": false, "flat": 0.35, "side": Vector3(0, 0.3, 1)})
		part(e, "Ear", es)
		ears.append(e)
	var tails := tail_chain([Vector3(0, 0.92, 0.5), Vector3(0, 0.88, 0.58), Vector3(0, 0.8, 0.62)], [0.03, 0.028, 0.02], func (p, n, v, w): return Color("#f2ebde").lerp(Color("#1e1612"), smoothstep(0.0, 0.5, n.y + n.z * 0.3)), [[0, 2]], {"sides": 7, "lump": 0.2})
	# The golden mane: locks along the crest of the neck, each on its own joint so the wind
	# can stream them.
	var gold := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#d89a2a").lerp(Color("#ffe08a"), v)
	var gm := shiny_mat(0.35); gm.emission_enabled = true; gm.emission = Color("#c88a20"); gm.emission_energy_multiplier = 0.25
	var locks: Array = []
	for i in range(9):
		var t := float(i) / 8.0
		var base: Vector3 = Vector3(0, 1.43, -0.63).lerp(Vector3(0, 1.0, -0.3), t) + Vector3(0, 0.0, 0.02)
		var j := joint(root if i > 1 else head, "ManeLock", base)
		var ms := Sculpt.new(); var mp := ms.add_painter(gold)
		for side: float in [-1.0, 1.0]:
			var dir := Vector3(side * 0.5, -0.15, 1.0).normalized()
			var l := 0.12 + 0.05 * sin(t * PI)
			ms.tube([base, base + dir * l * 0.5 + Vector3(0, 0.01, 0), base + dir * l + Vector3(side * 0.03, -0.04, 0)], [0.016, 0.013, 0.002], mp, {"sides": 5, "per": 2, "flat": 0.35, "side": Vector3(0, 1, 0), "cap1": false})
		part(j, "Mane", ms, gm)
		locks.append(j)
	return wild_finish("Goldmane Antelope", {"head": head, "legs": q.legs, "knees": q.knees, "ears": ears, "tails": tails, "features": {"fronds": locks}}, "goldmane_antelope", "antelope")


## Meadowhopper, from a band-winged grasshopper: a tall face with big compound eyes, long
## antennae, a saddle-shaped pronotum, leathery forewings folded along the back, and huge
## jumping hind legs with spined shins. Windbell touch: a tiny golden bell at the tip of each
## antenna, and a faint chiming gold edge on the wing covers.
func _meadowhopper() -> Node3D:
	var green := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#7a9a3a").lerp(Color("#4e6a26"), clampf(n.y * 0.4 + Sculpt.fbm(p * 18.0) * 0.5, 0.0, 1.0))
		return c.lerp(Color("#c8c070"), smoothstep(-0.3, -0.8, n.y))
	var body := Sculpt.new(); var bp := body.add_painter(green)
	body.loft([Vector3(0, 0.2, 0.52), Vector3(0, 0.22, 0.36), Vector3(0, 0.23, 0.16), Vector3(0, 0.23, 0.03)], [Vector3(0.03, 0.03, 0.03), Vector3(0.065, 0.055, 0.06), Vector3(0.085, 0.07, 0.07), Vector3(0.085, 0.07, 0.07)], bp, {"sides": 12, "per": 3})
	# The pronotum: a squarish saddle over the thorax.
	body.loft([Vector3(0, 0.245, 0.05), Vector3(0, 0.26, -0.1), Vector3(0, 0.26, -0.2)], [Vector3(0.085, 0.085, 0.075), Vector3(0.095, 0.095, 0.08), Vector3(0.088, 0.09, 0.075)], bp, {"sides": 12, "per": 2, "shape": 3.2})
	# Forewings folded along the back, edged in gold.
	var wing := body.add_painter(func (p, n, v, w): return Color("#8a8a4a").lerp(Color("#5a5a2e"), smoothstep(0.6, 0.8, Sculpt.noise(p * 50.0))).lerp(Color("#f0d070"), smoothstep(0.92, 1.0, absf(w))))
	for side: float in [-1.0, 1.0]:
		body.tube([Vector3(0.03 * side, 0.33, -0.12), Vector3(0.05 * side, 0.32, 0.15), Vector3(0.05 * side, 0.29, 0.42), Vector3(0.03 * side, 0.26, 0.58)], [0.035, 0.05, 0.045, 0.01], wing, {"sides": 6, "per": 3, "flat": 0.12, "side": Vector3(side * 0.4, 1, 0), "cap0": false})
	part(root, "Body", body)
	var head := joint(root, "Head", Vector3(0, 0.25, -0.24))
	var hs := Sculpt.new(); var hp := hs.add_painter(green)
	hs.loft([Vector3(0, 0.27, -0.21), Vector3(0, 0.265, -0.28), Vector3(0, 0.23, -0.34)], [Vector3(0.068, 0.072, 0.075), Vector3(0.072, 0.08, 0.09), Vector3(0.058, 0.07, 0.075)], hp, {"sides": 12, "per": 3})
	var mouth := hs.add_painter(func (p, n, v, w): return Color("#5a4a2a"))
	hs.blob(Vector3(0, 0.15, -0.33), Vector3(0.035, 0.03, 0.03), mouth, {"lat": 4, "lon": 7})
	var ap := hs.add_painter(func (p, n, v, w): return Color("#6a6a3a").lerp(Color("#3a3a22"), v))
	var tips: Array = []
	for side: float in [-1.0, 1.0]:
		var a0 := Vector3(0.022 * side, 0.31, -0.33)
		var pts := [a0, a0 + Vector3(0.04 * side, 0.1, -0.06), a0 + Vector3(0.1 * side, 0.2, -0.02), a0 + Vector3(0.16 * side, 0.26, 0.06)]
		hs.tube(pts, [0.006, 0.005, 0.004, 0.003], ap, {"sides": 4, "per": 3})
		tips.append(pts[-1])
	var gold := hs.add_painter(func (p, n, v, w): return Color("#e8b440").lerp(Color("#fff0b0"), clampf(n.y, 0.0, 1.0) * 0.6))
	for t: Vector3 in tips: tiny_bell(hs, gold, t + Vector3(0, -0.012, 0), 0.03)
	part(head, "Head", hs)
	var es := Sculpt.new(); var ep := es.add_painter(func (p, n, v, w): return Color("#3a3020").lerp(Color("#8a7a4a"), smoothstep(0.85, 0.94, Sculpt.noise(p * 160.0))))
	for side: float in [-1.0, 1.0]: es.blob(Vector3(0.062 * side, 0.29, -0.29), Vector3(0.028, 0.04, 0.035), ep, {"lat": 6, "lon": 8})
	part(head, "CompoundEyes", es, gloss)
	var lg := insect_legs([[Vector3(0.06, 0.2, -0.17), Vector3(0.12, 0.22, -0.25), Vector3(0.14, 0.02, -0.27), 0.016, 0.011],
		[Vector3(0.07, 0.2, -0.05), Vector3(0.15, 0.21, -0.08), Vector3(0.2, 0.02, -0.04), 0.016, 0.011],
		[Vector3(0.07, 0.2, 0.03), Vector3(0.15, 0.37, 0.33), Vector3(0.17, 0.02, 0.14), 0.04, 0.012]], green)
	return wild_finish("Meadowhopper", {"head": head, "legs": lg[0], "knees": lg[1]}, "meadowhopper", "hopper")


## Reedcrest Crane, from the grey crowned crane: grey body, white and gold wing coverts,
## a white cheek patch, a red throat wattle, a velvet-black forehead and a stiff crown of
## golden bristles; long black legs. Windbell touch: each crown bristle ends in a tiny
## glowing seed, like a reed head catching the light.
func _reedcrest_crane() -> Node3D:
	var grey := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#7a8088").lerp(Color("#5a6068"), clampf(n.y * 0.4 + Sculpt.fbm(p * 14.0) * 0.4, 0.0, 1.0)).lerp(Color("#9aa0a8"), smoothstep(-0.3, -0.8, n.y) * 0.5)
	var neck := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#5a6068").lerp(Color("#3a3e44"), smoothstep(0.0, 0.6, n.z * -1.0) * 0.4)
	var face := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#141414")
		c = c.lerp(Color("#f4f2ee"), smoothstep(0.02, 0.035, absf(p.x)) * smoothstep(1.43, 1.4, p.y) * smoothstep(-0.31, -0.35, p.z))
		return c.lerp(Color("#c8302a"), smoothstep(-0.4, -0.8, n.y) * smoothstep(-0.34, -0.38, p.z) * smoothstep(1.39, 1.37, p.y))
	var flight := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#3a3a3e").lerp(Color("#6a4a2a"), smoothstep(0.3, 0.0, v) * 0.6)
	var covert := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#f2f0ea").lerp(Color("#d8b468"), smoothstep(0.5, 0.95, v))
	var q := wader({"coat": grey, "neck_paint": neck, "face": face, "flight": flight, "covert": covert,
		"body": [[Vector3(0, 0.88, 0.32), Vector3(0.05, 0.05, 0.05)], [Vector3(0, 0.92, 0.18), Vector3(0.13, 0.12, 0.13)], [Vector3(0, 0.94, 0.0), Vector3(0.15, 0.15, 0.15)], [Vector3(0, 0.96, -0.14), Vector3(0.13, 0.13, 0.13)], [Vector3(0, 1.0, -0.24), Vector3(0.08, 0.08, 0.08)]],
		"neck": [[Vector3(0, 0.99, -0.22), Vector3(0.065, 0.065, 0.065)], [Vector3(0, 1.12, -0.3), Vector3(0.042, 0.042, 0.048)], [Vector3(0, 1.27, -0.31), Vector3(0.034, 0.034, 0.034)], [Vector3(0, 1.37, -0.33), Vector3(0.032, 0.032, 0.032)]],
		"head_at": Vector3(0, 1.39, -0.34),
		"head": [[Vector3(0, 1.41, -0.31), Vector3(0.034, 0.034, 0.034)], [Vector3(0, 1.415, -0.355), Vector3(0.042, 0.04, 0.04)], [Vector3(0, 1.395, -0.4), Vector3(0.028, 0.026, 0.028)]],
		"bill": [Vector3(0, 1.395, -0.41), Vector3(0, 1.38, -0.46), Vector3(0, 1.36, -0.5)], "bill_r": [0.02, 0.013, 0.003],
		"bill_paint": func (p, n, v, w): return Color("#2a2a2c").lerp(Color("#5a5a5c"), v),
		"leg": [Vector3(0.07, 0.86, 0.04), Vector3(0.075, 0.44, 0.09), Vector3(0.075, 0.04, 0.05)], "leg_r": [0.03, 0.014, 0.011],
		"leg_paint": func (p, n, v, w): return Color("#1e1e20"), "thigh_paint": grey, "toe": 0.09,
		"wing_y": 1.0, "wing_z": -0.12, "wing_k": 2.8})
	var body: Sculpt = q.body
	part(root, "Body", body)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt
	var wattle := hs.add_painter(func (p, n, v, w): return Color("#c8302a"))
	hs.blob(Vector3(0, 1.365, -0.39), Vector3(0.014, 0.022, 0.014), wattle, {"lat": 4, "lon": 6})
	# The crown: stiff golden bristles fanning up and back.
	var bristle := hs.add_painter(func (p, n, v, w): return Color("#c8a040").lerp(Color("#f8e098"), v))
	var seeds: Array = []
	for i in range(22):
		var a := lerpf(-1.4, 1.4, float(i % 11) / 10.0)
		var tilt := 0.35 + 0.35 * float(i / 11)
		var base := Vector3(sin(a) * 0.015, 1.44, -0.345 + cos(a) * 0.008)
		var dir := Vector3(sin(a) * 0.9, 1.0, 0.35 + tilt).normalized()
		var l := 0.09 + 0.02 * Sculpt.noise(Vector3(i, 1, 0))
		hs.tube([base, base + dir * l], [0.0035, 0.0015], bristle, {"sides": 3, "per": 1})
		seeds.append(base + dir * l)
	part(head, "Head", hs)
	var ss := Sculpt.new(); var sp := ss.add_painter(func (p, n, v, w): return Color("#fff0b0"))
	for s2: Vector3 in seeds: ss.blob(s2, Vector3.ONE * 0.006, sp, {"lat": 3, "lon": 4})
	part(head, "ReedSeeds", ss, glow_mat(Color("#ffe08a"), 1.6))
	eyes(head, [Vector3(0.032, 1.42, -0.37), Vector3(-0.032, 1.42, -0.37)], 0.008, Color("#f4f2ee"), false, Vector3(1, 0.1, -0.4))
	var tail := joint(root, "Tail", Vector3(0, 0.9, 0.28))
	var ts := Sculpt.new(); var tp := ts.add_painter(func (p, n, v, w): return Color("#4a4e54").lerp(Color("#2a2c30"), v))
	for i in range(7):
		var t := (i - 3.0) / 3.0
		feather(ts, tp, Vector3(t * 0.03, 0.9, 0.27), Vector3(t * 0.3, -0.45, 1.0), 0.16, 0.035, Vector3.UP, 0.05)
	part(tail, "Tail", ts, feather_mat)
	return wild_finish("Reedcrest Crane", {"head": head, "legs": q.legs, "knees": q.knees, "wings": q.wings, "tails": [tail]}, "reedcrest_crane", "crane")


## Streamback Turtle, from the red-eared slider: a low, smooth oval carapace in olive with
## fine yellow lines, a yellow-striped head with a red flash behind each eye, and webbed,
## clawed feet. Windbell touch: a thin stream of clear water runs down the ridge of its shell
## past a few pebbles and water plants, and spills off the back.
func _streamback_turtle() -> Node3D:
	var skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#4a5a2a").lerp(Color("#2e3a1a"), clampf(n.y * 0.4, 0.0, 1.0))
		return c.lerp(Color("#e8d060"), smoothstep(0.006, 0.0, absf(fposmod(p.y * 40.0 + p.x * 25.0, 1.0) - 0.5) * 0.04) * 0.0 + smoothstep(0.75, 0.9, sin((p.y + absf(p.x) * 0.6) * 140.0)) * 0.6)
	var carapace := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#4e5a30").lerp(Color("#33401e"), clampf(Sculpt.fbm(p * 8.0) * 0.6 + 0.2, 0.0, 1.0))
		var q := Vector2(p.x, p.z) / 0.12
		var cell := Vector2(roundf(q.x), roundf(q.y))
		c = c.lerp(Color("#22281a"), smoothstep(0.42, 0.5, maxf(absf(q.x - cell.x), absf(q.y - cell.y))))
		return c.lerp(Color("#d8c060"), smoothstep(0.84, 0.92, sin((p.x * 3.0 + p.z) * 60.0 + Sculpt.noise(p * 12.0) * 3.0)) * 0.45)
	var T := [[0.25, 0.18, 0.08, 0.15], [0.0, 0.2, 0.07, 0.22], [-0.25, 0.18, 0.08, 0.15]]
	var q := quad({"coat": skin, "torso": T, "leg_up": Vector3.UP,
		"neck": [[Vector3(0, 0.15, -0.28), Vector3(0.05, 0.045, 0.045)], [Vector3(0, 0.17, -0.38), Vector3(0.042, 0.04, 0.04)], [Vector3(0, 0.19, -0.44), Vector3(0.04, 0.038, 0.038)]],
		"head_at": Vector3(0, 0.2, -0.45),
		"head": [[Vector3(0, 0.2, -0.43), Vector3(0.045, 0.04, 0.04)], [Vector3(0, 0.205, -0.48), Vector3(0.048, 0.042, 0.04)], [Vector3(0, 0.195, -0.53), Vector3(0.034, 0.03, 0.032)], [Vector3(0, 0.19, -0.56), Vector3(0.02, 0.018, 0.02)]],
		"fore": [[Vector3(0.16, 0.12, -0.22), Vector3(0.035, 0.03, 0.03)], [Vector3(0.25, 0.08, -0.3), Vector3(0.03, 0.02, 0.022)], [Vector3(0.3, 0.03, -0.34), Vector3(0.028, 0.012, 0.016)]],
		"fore_knee": 1,
		"hind": [[Vector3(0.15, 0.11, 0.22), Vector3(0.04, 0.032, 0.032)], [Vector3(0.23, 0.07, 0.3), Vector3(0.032, 0.022, 0.024)], [Vector3(0.27, 0.03, 0.36), Vector3(0.028, 0.012, 0.016)]],
		"hind_knee": 1,
		"foot": func (s: Sculpt, at: Vector3) -> void:
			var cp := s.add_painter(func (p, n, v, w): return Color("#1e1a14"))
			for t in range(4): s.crystal(at + Vector3(signf(at.x) * 0.02, 0, (t - 1.5) * 0.012), Vector3(signf(at.x), -0.2, (t - 1.5) * 0.4), 0.025, 0.006, cp, 4)})
	var shell := q.body as Sculpt
	var sp := shell.add_painter(carapace)
	shell.blob(Vector3(0, 0.17, 0.0), Vector3(0.29, 0.13, 0.37), sp, {"lat": 9, "lon": 16})
	shell.tube([Vector3(0, 0.12, -0.37), Vector3(0.26, 0.12, -0.24), Vector3(0.31, 0.11, 0.02), Vector3(0.27, 0.11, 0.28), Vector3(0, 0.11, 0.4), Vector3(-0.27, 0.11, 0.28), Vector3(-0.31, 0.11, 0.02), Vector3(-0.26, 0.12, -0.24), Vector3(0, 0.12, -0.37)], [0.035, 0.035, 0.035, 0.035, 0.035, 0.035, 0.035, 0.035, 0.035], sp, {"sides": 6, "per": 3, "flat": 0.35, "side": Vector3.UP})
	var plas := shell.add_painter(func (p, n, v, w): return Color("#d8c070").lerp(Color("#3a3018"), smoothstep(0.7, 0.85, Sculpt.noise(p * 18.0))))
	shell.blob(Vector3(0, 0.09, 0.02), Vector3(0.25, 0.035, 0.33), plas, {"lat": 4, "lon": 12})
	# The stream: a clear ribbon of water down the ridge, pebbles and water plants beside it.
	var pebble := shell.add_painter(func (p, n, v, w): return Color("#8a8478").lerp(Color("#c8c0b0"), clampf(n.y, 0.0, 1.0) * 0.5))
	for pb in [Vector3(0.05, 0.295, -0.12), Vector3(-0.045, 0.3, 0.02), Vector3(0.04, 0.29, 0.14)]:
		shell.rock(pb, Vector3(0.022, 0.012, 0.02), pebble, {})
	part(root, "Shell", shell)
	var ws := Sculpt.new(); var wp := ws.add_painter(func (p, n, v, w): return Color("#bff0ff").lerp(Color("#5ac8e8"), v))
	var run: Array = []; var rr: Array = []
	for i in range(9):
		var t := float(i) / 8.0
		var z := lerpf(-0.3, 0.38, t)
		var top := 0.17 + 0.13 * sqrt(maxf(0.0, 1.0 - pow(z / 0.37, 2.0)))
		run.append(Vector3(sin(t * 9.0) * 0.012, top + 0.004, z)); rr.append(0.018)
	run.append(Vector3(0, 0.12, 0.43)); rr.append(0.014)
	run.append(Vector3(0, 0.03, 0.46)); rr.append(0.008)
	ws.tube(run, rr, wp, {"sides": 6, "per": 2, "flat": 0.3, "side": Vector3.UP})
	part(root, "Stream", ws, glass_mat(Color("#8ae6ff"), 0.55, 0.4))
	var reeds := [fern(root, "WaterPlant", Vector3(-0.05, 0.29, -0.1), Vector3(-0.3, 1.0, 0.2), 0.1, Vector3(-1, 0, 0), 5), fern(root, "WaterPlantBack", Vector3(0.05, 0.27, 0.2), Vector3(0.3, 1.0, 0.3), 0.08, Vector3(1, 0, 0), 4)]
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt
	var red := hs.add_painter(func (p, n, v, w): return Color("#c83020"))
	for side: float in [-1.0, 1.0]: hs.blob(Vector3(0.042 * side, 0.205, -0.46), Vector3(0.008, 0.01, 0.022), red, {"lat": 3, "lon": 6})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.033, 0.215, -0.5), Vector3(-0.033, 0.215, -0.5)], 0.01, Color("#c8a030"), false, Vector3(1, 0.1, -0.4))
	var tails := tail_chain([Vector3(0, 0.12, 0.36), Vector3(0, 0.1, 0.43), Vector3(0, 0.08, 0.47)], [0.022, 0.015, 0.004], skin, [[0, 2]], {"sides": 6})
	return wild_finish("Streamback Turtle", {"head": head, "legs": q.legs, "knees": q.knees, "tails": tails, "features": {"fronds": reeds}}, "streamback_turtle", "tortoise")


## Windtail Hare, from the black-tailed jackrabbit: a lean, long-legged hare of the open
## plains with enormous black-tipped ears and a pale golden coat. Windbell touch: its tail
## streams out in long ribbons of moving air, clear and faintly gold.
func _windtail_hare() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var tick := Sculpt.noise(p * 70.0)
		var c := Color("#c0a070").lerp(Color("#8a7048"), clampf(n.y * 0.55 + tick * 0.5 - 0.1, 0.0, 1.0))
		c = c.lerp(Color("#2a2018"), smoothstep(0.65, 0.82, tick) * smoothstep(0.2, 0.6, n.y) * 0.5)
		return c.lerp(Color("#f0e8d8"), smoothstep(-0.35, -0.7, n.y) * smoothstep(0.32, 0.24, p.y))
	var T := [[0.26, 0.33, 0.21, 0.05], [0.2, 0.42, 0.16, 0.1], [0.08, 0.45, 0.16, 0.11], [-0.04, 0.43, 0.18, 0.095], [-0.14, 0.39, 0.21, 0.082], [-0.21, 0.36, 0.235, 0.062]]
	var paw := func (s: Sculpt, at: Vector3) -> void:
		s.blob(at + Vector3(0, 0, -0.012), Vector3(0.019, 0.013, 0.03), s.add_painter(coat), {"lat": 4, "lon": 7})
	var q := quad({"coat": coat, "torso": T,
		"neck": [[Vector3(0, 0.34, -0.17), Vector3(0.06, 0.07, 0.075)], [Vector3(0, 0.43, -0.23), Vector3(0.048, 0.055, 0.058)], [Vector3(0, 0.47, -0.25), Vector3(0.043, 0.045, 0.045)]],
		"head_at": Vector3(0, 0.49, -0.27),
		"head": [[Vector3(0, 0.51, -0.225), Vector3(0.043, 0.043, 0.043)], [Vector3(0, 0.512, -0.265), Vector3(0.053, 0.055, 0.053)], [Vector3(0, 0.5, -0.31), Vector3(0.049, 0.047, 0.049)], [Vector3(0, 0.478, -0.355), Vector3(0.034, 0.032, 0.035)], [Vector3(0, 0.468, -0.382), Vector3(0.02, 0.02, 0.02)]],
		"fore": [[Vector3(0.043, 0.29, -0.16), Vector3(0.033, 0.048, 0.043)], [Vector3(0.048, 0.18, -0.18), Vector3(0.02, 0.025, 0.024)], [Vector3(0.046, 0.07, -0.2), Vector3(0.015, 0.017, 0.017)], [Vector3(0.046, 0.022, -0.22), Vector3(0.013, 0.015, 0.015)]],
		"fore_knee": 2,
		"hind": [[Vector3(0.06, 0.32, 0.12), Vector3(0.052, 0.11, 0.1)], [Vector3(0.085, 0.19, 0.0), Vector3(0.043, 0.058, 0.058)], [Vector3(0.085, 0.06, 0.16), Vector3(0.017, 0.021, 0.03)], [Vector3(0.085, 0.025, 0.04), Vector3(0.015, 0.017, 0.017)]],
		"hind_knee": 2, "foot": paw})
	part(root, "Body", q.body)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	for side: float in [-1.0, 1.0]: hs.blob(Vector3(0.025 * side, 0.475, -0.34), Vector3(0.026, 0.024, 0.03), hp, {"lat": 5, "lon": 8})
	hs.blob(Vector3(0, 0.474, -0.395), Vector3(0.01, 0.008, 0.006), hs.add_painter(func (p, n, v, w): return Color("#b88078")), {"lat": 4, "lon": 6})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.048, 0.512, -0.282), Vector3(-0.048, 0.512, -0.282)], 0.017, Color("#8a5a26"), false, Vector3(1, 0.15, -0.35))
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var ear := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.025 * side, 0.55, -0.25))
		var es := Sculpt.new(); var ep := es.add_painter(Callable(self, "hare_ear"))
		es.tube([Vector3(0.025 * side, 0.54, -0.25), Vector3(0.05 * side, 0.65, -0.225), Vector3(0.075 * side, 0.77, -0.2), Vector3(0.09 * side, 0.85, -0.18)], [0.024, 0.045, 0.04, 0.004], ep, {"sides": 8, "per": 2, "cap1": false, "flat": 0.3, "side": Vector3(1, 0, 0.35)})
		part(ear, "Ear", es)
		ears.append(ear)
	for i in [2, 3]:
		var side := -1.0 if i == 2 else 1.0
		var fs := Sculpt.new(); var fp := fs.add_painter(coat)
		var at := Vector3(0.085 * side, 0.025, 0.04)
		fs.tube([at + Vector3(0, 0, 0.12), at + Vector3(0, -0.002, 0.03), at + Vector3(0, -0.004, -0.04)], [0.023, 0.02, 0.016], fp, {"sides": 7, "per": 2, "flat": 0.9})
		part(q.knees[i], "Foot", fs)
	# The wind tail: a little black-topped tail, and ribbons of moving air streaming from it.
	var tails := tail_chain([Vector3(0, 0.33, 0.24), Vector3(0, 0.345, 0.29), Vector3(0, 0.34, 0.32)], [0.028, 0.03, 0.01], func (p, n, v, w): return Color("#f0ebe0").lerp(Color("#18120e"), smoothstep(-0.1, 0.4, n.y)), [[0, 2]], {"sides": 8, "lump": 0.2})
	var rs := Sculpt.new(); var rp := rs.add_painter(func (p, n, v, w): return Color("#fffbe8").lerp(Color("#f0d070"), v))
	for k in range(3):
		var a := (k - 1) * 0.5
		var pts: Array = []; var radii: Array = []
		for i in range(8):
			var t := float(i) / 7.0
			pts.append(Vector3(0.32, 0.345, 0.32).lerp(Vector3(0.32, 0.345, 0.32), 0.0) + Vector3(sin(a) * t * 0.18 + sin(t * 7.0 + k) * 0.03, cos(t * 5.0 + k * 2.0) * 0.04 + t * 0.06, t * 0.42) - Vector3(0.32, 0, 0))
			radii.append(0.022 * (1.0 - t * 0.8))
		rs.tube(pts, radii, rp, {"sides": 5, "per": 2, "flat": 0.2, "side": Vector3.UP, "twist": 2.0})
	part(tails[-1], "WindRibbons", rs, glass_mat(Color("#fff0b8"), 0.45, 0.5))
	return wild_finish("Windtail Hare", {"head": head, "legs": q.legs, "knees": q.knees, "ears": ears, "tails": tails, "features": {"mist_tail": tails[-1]}}, "windtail_hare", "hare")


# ------------------------------------------------------------------ Sunspire Dunes

## Amber Scarab, from the sacred scarab: a domed, glossy body, a broad shovel head edged
## with teeth, rake-toothed forelegs for digging and long spiny back legs. Sunspire touch:
## its wing cases are polished amber that glows from within, and a small sun-disk of light
## rests between the teeth of its head.
func _amber_scarab() -> Node3D:
	var black := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#1c1610").lerp(Color("#4a3a26"), clampf(n.y, 0.0, 1.0) * 0.4)
	var amber := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#e0901c").lerp(Color("#8a4a0c"), clampf(Sculpt.fbm(p * 10.0) * 0.7 + 0.2, 0.0, 1.0))
		# Fine lengthwise grooves down each wing case and a dark seam down the middle.
		c = c.darkened(smoothstep(0.7, 0.95, sin(absf(p.x) * 160.0)) * 0.25)
		return c.lerp(Color("#3a2008"), smoothstep(0.008, 0.0, absf(p.x)))
	var body := Sculpt.new(); var bp := body.add_painter(black)
	body.loft([Vector3(0, 0.16, 0.05), Vector3(0, 0.15, 0.38)], [Vector3(0.17, 0.04, 0.06), Vector3(0.08, 0.03, 0.04)], bp, {"sides": 12, "per": 2})
	# The pronotum, broad and rounded.
	body.loft([Vector3(0, 0.2, 0.02), Vector3(0, 0.22, -0.1), Vector3(0, 0.2, -0.22)], [Vector3(0.18, 0.08, 0.06), Vector3(0.2, 0.09, 0.07), Vector3(0.16, 0.07, 0.06)], bp, {"sides": 14, "per": 3})
	part(root, "Body", body)
	var ec := Sculpt.new(); var ap := ec.add_painter(amber)
	ec.loft([Vector3(0, 0.21, 0.0), Vector3(0, 0.25, 0.14), Vector3(0, 0.23, 0.32), Vector3(0, 0.18, 0.42)], [Vector3(0.19, 0.1, 0.06), Vector3(0.2, 0.12, 0.08), Vector3(0.17, 0.1, 0.08), Vector3(0.08, 0.05, 0.05)], ap, {"sides": 16, "per": 3})
	var am := shiny_mat(0.12); am.emission_enabled = true; am.emission = Color("#ff9a2a"); am.emission_energy_multiplier = 0.35
	part(root, "AmberElytra", ec, am)
	var head := joint(root, "Head", Vector3(0, 0.18, -0.25))
	var hs := Sculpt.new(); var hp := hs.add_painter(black)
	# The shovel head: flat, broad, its front edge cut into six teeth.
	hs.loft([Vector3(0, 0.19, -0.22), Vector3(0, 0.17, -0.3), Vector3(0, 0.14, -0.36)], [Vector3(0.12, 0.05, 0.04), Vector3(0.15, 0.035, 0.03), Vector3(0.14, 0.015, 0.015)], hp, {"sides": 12, "per": 2, "shape": 2.6})
	for i in range(6):
		var x := (i - 2.5) * 0.045
		hs.crystal(Vector3(x, 0.14, -0.37 + absf(x) * 0.3), Vector3(x * 0.6, 0.0, -1.0), 0.04, 0.012, hp, 4)
	part(head, "Head", hs)
	var sun := Sculpt.new(); var sunp := sun.add_painter(func (p, n, v, w): return Color("#ffd870"))
	sun.blob(Vector3(0, 0.25, -0.31), Vector3(0.035, 0.035, 0.008), sunp, {"lat": 5, "lon": 10})
	part(head, "SunDisk", sun, glow_mat(Color("#ffc040"), 2.0))
	eyes(head, [Vector3(0.1, 0.18, -0.27), Vector3(-0.1, 0.18, -0.27)], 0.014, Color("#2a1e14"), false, Vector3(1, 0.1, -0.3))
	var lg := insect_legs([[Vector3(0.1, 0.14, -0.2), Vector3(0.2, 0.12, -0.3), Vector3(0.26, 0.02, -0.34), 0.02, 0.018],
		[Vector3(0.12, 0.14, -0.04), Vector3(0.24, 0.16, -0.02), Vector3(0.3, 0.02, 0.06), 0.017, 0.012],
		[Vector3(0.1, 0.14, 0.12), Vector3(0.22, 0.16, 0.24), Vector3(0.26, 0.02, 0.38), 0.017, 0.011]], black)
	# Rake teeth on the forelegs.
	for i in [0, 1]:
		var side := -1.0 if i == 0 else 1.0
		var ts := Sculpt.new(); var tp := ts.add_painter(black)
		for t in range(4):
			var at := Vector3(0.2 * side, 0.12, -0.3).lerp(Vector3(0.26 * side, 0.02, -0.34), 0.25 + t * 0.2)
			ts.crystal(at, Vector3(side, 0.1, -0.3), 0.03, 0.007, tp, 4)
		part(lg[1][i], "Rake", ts)
	return wild_finish("Amber Scarab", {"head": head, "legs": lg[0], "knees": lg[1]}, "amber_scarab", "beetle")


## Dune Jerboa, from the long-eared jerboa: a tiny round body, enormous ears, huge dark eyes,
## little forepaws held up, and hind legs and feet far longer than its body; a very long
## tail ending in a black and white tuft. Sunspire touch: the tuft glows like a little lamp.
func _dune_jerboa() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#d0a868").lerp(Color("#a8804a"), clampf(n.y * 0.5 + Sculpt.fbm(p * 20.0) * 0.4, 0.0, 1.0))
		return c.lerp(Color("#f4ece0"), smoothstep(-0.2, -0.65, n.y))
	var paw := func (s: Sculpt, at: Vector3) -> void:
		s.blob(at + Vector3(0, 0, -0.008), Vector3(0.012, 0.008, 0.016), s.add_painter(func (p, n, v, w): return Color("#e8d8c8")), {"lat": 3, "lon": 6})
	var q := quad({"coat": coat, "torso": [[0.13, 0.25, 0.1, 0.05], [0.07, 0.29, 0.07, 0.09], [-0.05, 0.3, 0.08, 0.09], [-0.13, 0.29, 0.13, 0.07]],
		"neck": [[Vector3(0, 0.25, -0.12), Vector3(0.06, 0.06, 0.06)], [Vector3(0, 0.3, -0.17), Vector3(0.055, 0.05, 0.05)]],
		"head_at": Vector3(0, 0.32, -0.2),
		"head": [[Vector3(0, 0.335, -0.16), Vector3(0.058, 0.058, 0.058)], [Vector3(0, 0.335, -0.21), Vector3(0.066, 0.063, 0.06)], [Vector3(0, 0.315, -0.26), Vector3(0.048, 0.043, 0.046)], [Vector3(0, 0.3, -0.295), Vector3(0.024, 0.023, 0.024)]],
		"fore": [[Vector3(0.035, 0.2, -0.12), Vector3(0.02, 0.022, 0.02)], [Vector3(0.042, 0.15, -0.15), Vector3(0.012, 0.013, 0.013)], [Vector3(0.042, 0.12, -0.18), Vector3(0.01, 0.011, 0.011)]],
		"fore_knee": 1,
		"hind": [[Vector3(0.055, 0.19, 0.06), Vector3(0.048, 0.075, 0.075)], [Vector3(0.075, 0.12, -0.05), Vector3(0.036, 0.042, 0.042)], [Vector3(0.072, 0.045, 0.13), Vector3(0.014, 0.017, 0.024)], [Vector3(0.07, 0.016, 0.02), Vector3(0.012, 0.013, 0.013)]],
		"hind_knee": 2, "foot": paw})
	part(root, "Body", q.body)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt
	hs.blob(Vector3(0, 0.302, -0.307), Vector3(0.01, 0.008, 0.006), hs.add_painter(func (p, n, v, w): return Color("#d89090")), {"lat": 4, "lon": 6})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.05, 0.34, -0.23), Vector3(-0.05, 0.34, -0.23)], 0.022, Color("#0e0a08"), false, Vector3(1, 0.1, -0.35))
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var ear := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.035 * side, 0.38, -0.19))
		var es := Sculpt.new(); var ep := es.add_painter(func (p, n, v, w): return Color("#d8b088").lerp(Color("#f0c8b8"), smoothstep(0.0, -0.6, n.z) * 0.8))
		es.tube([Vector3(0.035 * side, 0.375, -0.19), Vector3(0.06 * side, 0.46, -0.18), Vector3(0.085 * side, 0.55, -0.16), Vector3(0.095 * side, 0.6, -0.15)], [0.022, 0.05, 0.045, 0.006], ep, {"sides": 8, "per": 2, "cap1": false, "flat": 0.25, "side": Vector3(1, 0, 0.4)})
		part(ear, "Ear", es)
		ears.append(ear)
	# The long feet.
	for i in [2, 3]:
		var side := -1.0 if i == 2 else 1.0
		var fs := Sculpt.new(); var fp := fs.add_painter(func (p, n, v, w): return Color("#e8d8c8"))
		var at := Vector3(0.07 * side, 0.016, 0.02)
		fs.tube([at + Vector3(0, 0, 0.11), at + Vector3(0, -0.002, 0.02), at + Vector3(0, -0.004, -0.06)], [0.016, 0.014, 0.01], fp, {"sides": 6, "per": 2, "flat": 0.8})
		part(q.knees[i], "Foot", fs)
	var tail_pts := [Vector3(0, 0.16, 0.13), Vector3(0, 0.14, 0.25), Vector3(0, 0.15, 0.4), Vector3(0, 0.2, 0.54), Vector3(0, 0.24, 0.64), Vector3(0, 0.25, 0.7)]
	var tails := tail_chain(tail_pts, [0.016, 0.011, 0.009, 0.008, 0.007, 0.006], coat, [[0, 2], [2, 3], [3, 5]], {"sides": 6})
	var tuft := Sculpt.new(); var tb := tuft.add_painter(func (p, n, v, w): return Color("#1e1814"))
	tuft.blob(Vector3(0, 0.25, 0.7), Vector3(0.028, 0.03, 0.045), tb, {"lat": 5, "lon": 8, "lump": 0.3})
	part(tails[-1], "Tuft", tuft)
	var lamp := Sculpt.new(); var lp := lamp.add_painter(func (p, n, v, w): return Color("#fff0c0"))
	lamp.blob(Vector3(0, 0.255, 0.74), Vector3(0.024, 0.026, 0.03), lp, {"lat": 5, "lon": 8, "lump": 0.3})
	part(tails[-1], "LampTip", lamp, glow_mat(Color("#ffd070"), 1.8))
	return wild_finish("Dune Jerboa", {"head": head, "legs": q.legs, "knees": q.knees, "ears": ears, "tails": tails}, "dune_jerboa", "rodent")


## Oasis Ibis, from the sacred ibis: white body, a bare black head and neck, a long down-
## curved black bill, black lacy plumes over the tail, black legs. Sunspire touch: its black
## plumes shimmer turquoise like oasis water.
func _oasis_ibis() -> Node3D:
	var white := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#f2f0ea").lerp(Color("#cfc8bc"), clampf(-n.y * 0.5 + Sculpt.fbm(p * 14.0) * 0.3, 0.0, 1.0))
	var black := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#1a1a1c").lerp(Color("#3a3a3e"), clampf(n.y, 0.0, 1.0) * 0.3)
	var flight := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#f2f0ea").lerp(Color("#1a1a1c"), smoothstep(0.75, 0.9, v))
	var q := wader({"coat": white, "neck_paint": black, "face": black, "flight": flight, "covert": white,
		"body": [[Vector3(0, 0.72, 0.3), Vector3(0.05, 0.05, 0.05)], [Vector3(0, 0.76, 0.16), Vector3(0.12, 0.11, 0.12)], [Vector3(0, 0.78, 0.0), Vector3(0.14, 0.13, 0.14)], [Vector3(0, 0.8, -0.13), Vector3(0.12, 0.12, 0.12)], [Vector3(0, 0.84, -0.22), Vector3(0.07, 0.07, 0.07)]],
		"neck": [[Vector3(0, 0.83, -0.2), Vector3(0.055, 0.055, 0.055)], [Vector3(0, 0.95, -0.28), Vector3(0.036, 0.036, 0.04)], [Vector3(0, 1.07, -0.28), Vector3(0.03, 0.03, 0.03)], [Vector3(0, 1.14, -0.3), Vector3(0.03, 0.03, 0.03)]],
		"head_at": Vector3(0, 1.16, -0.31),
		"head": [[Vector3(0, 1.17, -0.29), Vector3(0.03, 0.03, 0.03)], [Vector3(0, 1.175, -0.33), Vector3(0.036, 0.034, 0.034)], [Vector3(0, 1.165, -0.37), Vector3(0.024, 0.022, 0.024)]],
		"bill": [Vector3(0, 1.165, -0.375), Vector3(0, 1.15, -0.46), Vector3(0, 1.1, -0.55), Vector3(0, 1.02, -0.6)], "bill_r": [0.016, 0.011, 0.007, 0.003],
		"bill_paint": black,
		"leg": [Vector3(0.06, 0.72, 0.04), Vector3(0.065, 0.36, 0.08), Vector3(0.065, 0.035, 0.05)], "leg_r": [0.026, 0.012, 0.01],
		"leg_paint": black, "thigh_paint": white, "toe": 0.08,
		"wing_y": 0.84, "wing_z": -0.1, "wing_k": 2.4})
	part(root, "Body", q.body)
	var head: Node3D = q.head
	part(head, "Head", q.head_sculpt)
	eyes(head, [Vector3(0.026, 1.18, -0.345), Vector3(-0.026, 1.18, -0.345)], 0.008, Color("#5a2a1a"), false, Vector3(1, 0.1, -0.4))
	var tail := joint(root, "Tail", Vector3(0, 0.74, 0.26))
	var ts := Sculpt.new(); var tp := ts.add_painter(white)
	for i in range(6):
		var t := (i - 2.5) / 2.5
		feather(ts, tp, Vector3(t * 0.03, 0.74, 0.25), Vector3(t * 0.25, -0.35, 1.0), 0.13, 0.03, Vector3.UP, 0.04)
	part(tail, "Tail", ts, feather_mat)
	# The lacy plumes over the tail, black with a turquoise shimmer.
	var ps := Sculpt.new(); var pp := ps.add_painter(func (p, n, v, w): return Color("#14181c").lerp(Color("#2ac8c0"), smoothstep(0.3, 0.9, v) * 0.8))
	for i in range(8):
		var t := (i - 3.5) / 3.5
		var base := Vector3(t * 0.06, 0.82, 0.1)
		var dir := Vector3(t * 0.4, -0.6, 1.0).normalized()
		ps.tube([base, base + dir * 0.12 + Vector3(0, 0.03, 0), base + dir * 0.24], [0.012, 0.018, 0.003], pp, {"sides": 5, "per": 2, "flat": 0.3, "side": Vector3.UP, "lump": 0.3})
	var pm := shiny_mat(0.25); pm.emission_enabled = true; pm.emission = Color("#1aa8a0"); pm.emission_energy_multiplier = 0.35
	part(root, "OasisPlumes", ps, pm)
	return wild_finish("Oasis Ibis", {"head": head, "legs": q.legs, "knees": q.knees, "wings": q.wings, "tails": [tail]}, "oasis_ibis", "crane")


## Sandshell Lizard, from the shingleback skink: a heavy body armoured in big, rough,
## pine-cone scales, a broad triangular head, short legs, a fat stumpy tail shaped much like
## the head, and a blue tongue. Sunspire touch: its scales are pale shells ridged like
## seashells, banded in sunset colours.
func _sandshell_lizard() -> Node3D:
	var skin := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#5a3a26").lerp(Color("#3a2418"), clampf(n.y * 0.4 + Sculpt.fbm(p * 12.0) * 0.4, 0.0, 1.0))
		c = c.lerp(Color("#d8b88a"), smoothstep(0.6, 0.85, sin(p.z * 38.0)) * 0.6)
		return c.lerp(Color("#e0c8a0"), smoothstep(-0.3, -0.75, n.y))
	var T := [[0.4, 0.15, 0.05, 0.05], [0.3, 0.18, 0.03, 0.09], [0.15, 0.21, 0.03, 0.12], [0.0, 0.22, 0.025, 0.135], [-0.2, 0.21, 0.03, 0.125], [-0.32, 0.18, 0.05, 0.09]]
	var five_toes := func (s: Sculpt, at: Vector3) -> void:
		var tp := s.add_painter(skin)
		var side := signf(at.x)
		for t in range(5):
			var a := (t - 2.0) * 0.4
			var dir := Vector3(side * sin(a + 0.6), -0.1, -cos(a + 0.6))
			s.tube([at, at + dir * 0.04], [0.007, 0.003], tp, {"sides": 4, "per": 1})
	var q := quad({"coat": skin, "torso": T, "leg_up": Vector3.UP,
		"neck": [[Vector3(0, 0.1, -0.3), Vector3(0.09, 0.06, 0.06)], [Vector3(0, 0.11, -0.38), Vector3(0.08, 0.055, 0.05)]],
		"head_at": Vector3(0, 0.11, -0.4),
		"head": [[Vector3(0, 0.115, -0.37), Vector3(0.08, 0.055, 0.05)], [Vector3(0, 0.115, -0.44), Vector3(0.085, 0.05, 0.045)], [Vector3(0, 0.1, -0.52), Vector3(0.05, 0.035, 0.035)], [Vector3(0, 0.09, -0.56), Vector3(0.025, 0.02, 0.022)]],
		"head_shape": 2.6,
		"fore": [[Vector3(0.1, 0.09, -0.22), Vector3(0.03, 0.028, 0.028)], [Vector3(0.18, 0.08, -0.25), Vector3(0.022, 0.02, 0.02)], [Vector3(0.21, 0.02, -0.27), Vector3(0.016, 0.014, 0.014)]],
		"fore_knee": 1,
		"hind": [[Vector3(0.1, 0.09, 0.2), Vector3(0.034, 0.03, 0.03)], [Vector3(0.19, 0.08, 0.22), Vector3(0.024, 0.022, 0.022)], [Vector3(0.22, 0.02, 0.26), Vector3(0.016, 0.014, 0.014)]],
		"hind_knee": 1, "foot": five_toes})
	var body: Sculpt = q.body
	# The shell scales: rows of big rough scales over the back, each ridged like a seashell.
	for i in range(9):
		var z := lerpf(-0.3, 0.36, float(i) / 8.0)
		for k in range(5):
			var th := (k - 2.0) * 0.42 + (0.21 if i % 2 == 1 else 0.0)
			if absf(th) > 0.95: continue
			var at := torso_point(T, z, th, -0.004)
			var nrm := (at - Vector3(0, at.y - 0.05, z)).normalized()
			nrm = Vector3(sin(th), cos(th), 0.0).normalized()
			var tang := nrm.cross(Vector3.FORWARD).normalized()
			var b := Basis(tang, nrm, tang.cross(nrm)).orthonormalized()
			var sc := at
			var shellp := body.add_painter(func (p, n, v, w):
				var band := sin(((p - sc).length()) * 160.0)
				var c := Color("#f2dcb4").lerp(Color("#e08a5a"), clampf((sc.z + 0.3) / 0.66, 0.0, 1.0)).lerp(Color("#5a3a26"), float(i % 2) * 0.35)
				return c.darkened(smoothstep(0.6, 0.95, band) * 0.2))
			body.blob(at, Vector3(0.045, 0.02, 0.05), shellp, {"lat": 3, "lon": 7, "basis": b})
	part(root, "Body", body)
	# The stumpy tail, shaped like a second head.
	var tails := tail_chain([Vector3(0, 0.1, 0.36), Vector3(0, 0.1, 0.46), Vector3(0, 0.09, 0.56), Vector3(0, 0.08, 0.62)], [0.075, 0.085, 0.06, 0.02], skin, [[0, 3]], {"sides": 12})
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt
	var tongue := hs.add_painter(func (p, n, v, w): return Color("#3a50c8"))
	hs.tube([Vector3(0, 0.085, -0.55), Vector3(0, 0.08, -0.6), Vector3(0, 0.075, -0.63)], [0.012, 0.012, 0.006], tongue, {"sides": 6, "per": 2, "flat": 0.4, "side": Vector3.UP})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.058, 0.13, -0.47), Vector3(-0.058, 0.13, -0.47)], 0.011, Color("#6a3a1a"), false, Vector3(1, 0.1, -0.3))
	return wild_finish("Sandshell Lizard", {"head": head, "legs": q.legs, "knees": q.knees, "tails": tails}, "sandshell_lizard", "lizard")


## Shadeback Camel, from the dromedary: long legs with callused knees, a deep body with a
## single hump, a long neck that dips forward then rises, a head held level with heavy
## split lips, small ears, and broad two-toed padded feet. Sunspire touch: palm fronds grow
## from the top of its hump and shade its back, with a cluster of dates beneath.
func _shadeback_camel() -> Node3D:
	var coat := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var c := Color("#c49a64").lerp(Color("#9a7248"), clampf(n.y * 0.4 + Sculpt.fbm(Vector3(p.x * 6.0, p.y * 6.0, p.z * 3.0)) * 0.45, 0.0, 1.0))
		return c.lerp(Color("#e0c8a0"), smoothstep(-0.3, -0.8, n.y) * 0.5)
	var pad := func (s: Sculpt, at: Vector3) -> void:
		var pp := s.add_painter(func (p, n, v, w): return Color("#7a6248"))
		var np := s.add_painter(func (p, n, v, w): return Color("#2a221c"))
		s.blob(at + Vector3(0, -0.01, -0.02), Vector3(0.05, 0.022, 0.07), pp, {"lat": 4, "lon": 9})
		for t: float in [-1.0, 1.0]: s.blob(at + Vector3(t * 0.022, -0.01, -0.085), Vector3(0.014, 0.01, 0.012), np, {"lat": 3, "lon": 5})
	var T := [[0.55, 1.02, 0.85, 0.06], [0.48, 1.08, 0.75, 0.15], [0.3, 1.12, 0.7, 0.19], [0.05, 1.12, 0.66, 0.21], [-0.2, 1.1, 0.66, 0.21], [-0.38, 1.08, 0.72, 0.17], [-0.5, 1.0, 0.8, 0.1]]
	var q := quad({"coat": coat, "torso": T,
		"neck": [[Vector3(0, 0.95, -0.4), Vector3(0.13, 0.18, 0.19)], [Vector3(0, 0.9, -0.64), Vector3(0.09, 0.11, 0.13)], [Vector3(0, 1.02, -0.84), Vector3(0.075, 0.08, 0.09)], [Vector3(0, 1.28, -0.95), Vector3(0.065, 0.065, 0.07)], [Vector3(0, 1.42, -0.97), Vector3(0.06, 0.06, 0.06)]],
		"head_at": Vector3(0, 1.44, -0.99),
		"head": [[Vector3(0, 1.48, -0.95), Vector3(0.06, 0.06, 0.06)], [Vector3(0, 1.49, -1.02), Vector3(0.078, 0.072, 0.072)], [Vector3(0, 1.47, -1.11), Vector3(0.066, 0.06, 0.066)], [Vector3(0, 1.44, -1.21), Vector3(0.053, 0.05, 0.063)], [Vector3(0, 1.42, -1.28), Vector3(0.048, 0.044, 0.06)]],
		"fore": [[Vector3(0.12, 1.0, -0.33), Vector3(0.07, 0.15, 0.12)], [Vector3(0.14, 0.72, -0.3), Vector3(0.055, 0.07, 0.08)], [Vector3(0.12, 0.5, -0.32), Vector3(0.035, 0.04, 0.04)], [Vector3(0.115, 0.38, -0.33), Vector3(0.035, 0.042, 0.038)], [Vector3(0.11, 0.2, -0.33), Vector3(0.022, 0.025, 0.024)], [Vector3(0.11, 0.08, -0.34), Vector3(0.026, 0.028, 0.028)]],
		"fore_knee": 3,
		"hind": [[Vector3(0.1, 0.98, 0.4), Vector3(0.08, 0.15, 0.17)], [Vector3(0.14, 0.75, 0.33), Vector3(0.06, 0.09, 0.1)], [Vector3(0.12, 0.6, 0.45), Vector3(0.036, 0.04, 0.06)], [Vector3(0.11, 0.48, 0.5), Vector3(0.026, 0.028, 0.045)], [Vector3(0.11, 0.25, 0.47), Vector3(0.022, 0.025, 0.024)], [Vector3(0.11, 0.08, 0.45), Vector3(0.026, 0.028, 0.028)]],
		"hind_knee": 3, "foot": pad})
	var body: Sculpt = q.body
	var bp := body.add_painter(coat)
	body.loft([Vector3(0, 1.02, 0.4), Vector3(0, 1.12, 0.24), Vector3(0, 1.2, 0.04), Vector3(0, 1.13, -0.16), Vector3(0, 1.02, -0.3)], [Vector3(0.1, 0.04, 0.04), Vector3(0.17, 0.15, 0.12), Vector3(0.18, 0.19, 0.15), Vector3(0.16, 0.12, 0.1), Vector3(0.1, 0.04, 0.04)], bp, {"sides": 14, "per": 3})
	part(root, "Body", body)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	var lip := hs.add_painter(func (p, n, v, w): return Color("#a88058").darkened(smoothstep(-0.2, -0.8, n.y) * 0.3))
	for side: float in [-1.0, 1.0]:
		hs.blob(Vector3(0.024 * side, 1.385, -1.27), Vector3(0.028, 0.024, 0.032), lip, {"lat": 4, "lon": 7})
		hs.blob(Vector3(0.032 * side, 1.45, -1.29), Vector3(0.006, 0.012, 0.006), hs.add_painter(func (p, n, v, w): return Color("#2a1e16")), {"lat": 3, "lon": 5})
		hs.tube([Vector3(0.048 * side, 1.53, -0.97), Vector3(0.068 * side, 1.57, -0.96), Vector3(0.078 * side, 1.59, -0.95)], [0.018, 0.016, 0.003], hp, {"sides": 6, "per": 2, "cap1": false})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.066, 1.51, -1.06), Vector3(-0.066, 1.51, -1.06)], 0.017, Color("#2a1a0e"), false, Vector3(1, 0.05, -0.3))
	var tails := tail_chain([Vector3(0, 0.98, 0.54), Vector3(0, 0.88, 0.6), Vector3(0, 0.72, 0.62)], [0.025, 0.02, 0.03], func (p, n, v, w): return Color("#9a7248").darkened(v * 0.4), [[0, 2]], {"sides": 6, "lump": 0.25})
	# Palm fronds fanning from the top of the hump, shading its back; dates hang below them.
	var fronds: Array = []
	var top := Vector3(0, 1.4, 0.03)
	for k in range(5):
		var a := TAU * k / 5.0 + 0.3
		var dir := Vector3(cos(a) * 0.9, 0.5, sin(a) * 0.9 - 0.1).normalized()
		fronds.append(palm_frond(root, "PalmFrond", top, dir, 0.55))
	var ds := Sculpt.new()
	var trunk := ds.add_painter(func (p, n, v, w): return Color("#6a5236").lerp(Color("#8a7050"), smoothstep(0.6, 0.9, sin(p.y * 160.0))))
	ds.tube([Vector3(0, 1.22, 0.03), Vector3(0, 1.32, 0.03), top], [0.035, 0.03, 0.025], trunk, {"sides": 7, "per": 1})
	var date := ds.add_painter(func (p, n, v, w): return Color("#8a3a14").lerp(Color("#c86a28"), clampf(n.y, 0.0, 1.0) * 0.5))
	for i in range(9):
		var at := top + Vector3(0.04 + Sculpt.noise(Vector3(i, 1, 0)) * 0.03, -0.04 - float(i % 3) * 0.02, Sculpt.noise(Vector3(i, 3, 2)) * 0.04)
		ds.blob(at, Vector3(0.012, 0.016, 0.012), date, {"lat": 3, "lon": 5})
	part(root, "PalmHeart", ds, shiny_mat(0.35))
	return wild_finish("Shadeback Camel", {"head": head, "legs": q.legs, "knees": q.knees, "tails": tails, "features": {"fronds": fronds}}, "shadeback_camel", "camel")


## A palm frond on its own joint: an arching midrib with long narrow leaflets hanging from
## both sides.
func palm_frond(parent: Node3D, name: String, base: Vector3, dir: Vector3, length: float) -> Node3D:
	var j := joint(parent, name, base)
	var s := Sculpt.new()
	var rib := s.add_painter(func (p, n, v, w): return Color("#7a8a3a"))
	var leaf := s.add_painter(func (p, n, v, w): return Color("#4e7a2a").lerp(Color("#8ab048"), clampf(n.y * 0.5 + 0.4, 0.0, 1.0)))
	var d := dir.normalized()
	var side := d.cross(Vector3.UP).normalized()
	var pts: Array = []
	for i in range(6):
		var t := float(i) / 5.0
		pts.append(base + d * length * t + Vector3(0, -length * 0.55 * t * t, 0))
	s.tube(pts, [0.012, 0.01, 0.008, 0.006, 0.004, 0.002], rib, {"sides": 4, "per": 2})
	for i in range(1, 9):
		var t := float(i) / 9.0
		var at: Vector3 = base + d * length * t + Vector3(0, -length * 0.55 * t * t, 0)
		var l := length * 0.32 * sin(PI * (0.15 + t * 0.85))
		for f: float in [-1.0, 1.0]:
			var ld := (side * f * 0.9 + d * 0.35 + Vector3(0, -0.45, 0)).normalized()
			s.tube([at, at + ld * l * 0.5 + Vector3(0, 0.01, 0), at + ld * l], [0.012, 0.01, 0.001], leaf, {"sides": 3, "per": 1, "flat": 0.2, "side": ld.cross(Vector3.UP).normalized()})
	part(j, "Frond", s)
	return j
