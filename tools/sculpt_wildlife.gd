extends "res://tools/sculpt_kiteclaw_raptor.gd"
## The six everyday animals of the first lands, re-sculpted from the real animals they are
## based on: Mistrunner Fox (red fox), Fernhare (brown hare), Glimmerstag (red deer stag),
## Mossbrow Boar (wild boar), Dawnbell Songbird (robin) and Starwing Moth (a tailed silk moth).
## Each is built on the wildlife rig: head, legs and knees, ears, tail chain, wings.

const NOSE := Color("#16110f")
const EYE_DARK := Color("#0b0807")


func _init() -> void:
	super()
	# A soft, low-contrast fur grain instead of the striped detail.
	material.albedo_texture = load("res://assets/cast/fur_detail_soft.png")


func build(variant: String) -> Node3D:
	root = Node3D.new()
	# Fine fur grain: the detail texture repeats small on these small animals.
	material.uv1_scale = Vector3.ONE * (4.0 if variant in ["deer", "boar"] else 7.0)
	match variant:
		"fox": return _fox()
		"hare": return _hare()
		"deer": return _deer()
		"boar": return _boar_wild()
		"bird": return _songbird()
		"moth": return _moth_wild()
	return null


# ------------------------------------------------------------------ shared pieces

## A leg on two joints: the hip (or shoulder) where it swings and the knee (hock, or wrist on
## a foreleg) where it folds. `pts` runs from the top of the limb down to the foot; the knee
## is pts[k]. `foot` adds the hoof or paw to the lower sculpt.
func leg(label: String, pts: Array, radii: Array, k: int, skin: Callable, foot: Callable, sides := 8) -> Array:
	var hip := joint(root, label, pts[0])
	var us := Sculpt.new(); var up := us.add_painter(skin)
	us.tube(pts.slice(0, k + 1), radii.slice(0, k + 1), up, {"sides": sides, "per": 2, "cap1": false})
	part(hip, "Upper", us)
	var knee := joint(hip, "Knee", pts[k])
	var ls := Sculpt.new(); var lp := ls.add_painter(skin)
	ls.tube(pts.slice(k), radii.slice(k), lp, {"sides": sides, "per": 2, "cap_rings": 2})
	foot.call(ls, pts[-1])
	part(knee, "Lower", ls)
	return [hip, knee]


## A cloven hoof: two dark toes and the little dewclaws behind.
func hoof_foot(size: float, dew := true) -> Callable:
	return func (s: Sculpt, at: Vector3) -> void:
		var hp := s.add_painter(func (p, n, v, w): return Color("#1e1a17").lightened(clampf(n.y, 0.0, 1.0) * 0.18))
		for t: float in [-1.0, 1.0]:
			s.blob(at + Vector3(t * size * 0.42, -size * 0.3, -size * 0.35), Vector3(size * 0.5, size * 0.75, size * 0.8), hp, {"lat": 5, "lon": 7})
			if dew: s.blob(at + Vector3(t * size * 0.45, size * 0.55, size * 0.75), Vector3(size * 0.22, size * 0.3, size * 0.3), hp, {"lat": 4, "lon": 5})


## A dog's (or fox's) paw: a soft pad of fur with four toes and dark claws.
func paw_foot(size: float, fur: Callable) -> Callable:
	return func (s: Sculpt, at: Vector3) -> void:
		var fp := s.add_painter(fur)
		var cp := s.add_painter(func (p, n, v, w): return Color("#2a2420"))
		s.blob(at + Vector3(0, 0, -size * 0.35), Vector3(size * 0.9, size * 0.6, size * 1.2), fp, {"lat": 5, "lon": 8})
		for c in range(4):
			var x := (c - 1.5) * size * 0.45
			s.crystal(at + Vector3(x, -size * 0.25, -size * 1.3), Vector3(x * 0.8, -0.5, -1.0), size * 0.5, size * 0.12, cp, 4)


## Eyes on their own glossy mesh: a coloured iris, a pupil and a white catch-light.
func eyes(head: Node3D, spots: Array, r: float, iris: Color, slit := false, look := Vector3(1, 0, -0.4), wide := false) -> void:
	var es := Sculpt.new()
	var ip := es.add_painter(func (p, n, v, w): return iris.darkened(clampf(n.y, 0.0, 1.0) * 0.3))
	var pp := es.add_painter(func (p, n, v, w): return EYE_DARK)
	var lp := es.add_painter(func (p, n, v, w): return Color.WHITE)
	for e: Vector3 in spots:
		var side := signf(e.x)
		var out := Vector3(look.x * side, look.y, look.z).normalized()
		var b := Basis.looking_at(out, Vector3.UP)
		es.blob(e, Vector3.ONE * r, ip, {"lat": 6, "lon": 9})
		var ps := Vector3(r * 0.2, r * 0.75, r * 0.2) if slit else Vector3(r * 0.66, r * 0.66, r * 0.22)
		if wide: ps = Vector3(r * 0.72, r * 0.26, r * 0.22)
		es.blob(e + out * r * 0.86, ps, pp, {"lat": 4, "lon": 7, "basis": b})
		es.blob(e + out * r * 0.92 + Vector3(0, r * 0.35, 0) + b.x * r * 0.25, Vector3.ONE * r * 0.2, lp, {"lat": 3, "lon": 5})
	part(head, "Eyes", es, gloss)


## A tail as a chain of joints so it can sway: each segment gets its own sculpt.
func tail_chain(at: Array, radii: Array, skin: Callable, segments: Array, opts := {}) -> Array:
	var tails: Array = []
	var parent := root
	for i in range(segments.size()):
		var a: int = segments[i][0]; var b: int = segments[i][1]
		var j := joint(parent, "Tail" if i == 0 else "TailSegment", at[a])
		var s := Sculpt.new(); var tp := s.add_painter(skin)
		var o := {"sides": 10, "per": 3, "cap_len": 0.5}
		o.merge(opts, true)
		var pts: Array = at.slice(a, b + 1); var rr: Array = radii.slice(a, b + 1)
		# Each later segment starts a little inside the one before, so the joint shows no seam
		# as the tail bends.
		if i > 0:
			var back: Vector3 = ((at[a - 1] as Vector3) - (at[a] as Vector3)).normalized()
			pts.push_front((at[a] as Vector3) + back * float(radii[a]) * 0.8); rr.push_front(float(radii[a]) * 0.98)
		s.tube(pts, rr, tp, o)
		part(j, "Fur", s)
		tails.append(j); parent = j
	return tails


## A glowing material; with alpha below 1 it is a soft, see-through glow (mist, wisps).
func glow_mat(c: Color, energy := 1.2, alpha := 1.0) -> StandardMaterial3D:
	# Unshaded, so the colour shows as itself in any light; a little emission lets it bloom.
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = energy * 0.25
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


## A fern frond on its own joint so it can sway: a curving stem with paired leaflets that
## shorten to the tip, ending in a curled fiddlehead. `dew` adds a glowing drop at the curl.
func fern(parent: Node3D, name: String, base: Vector3, dir: Vector3, length: float, out: Vector3, pinnae := 7, dew: Material = null) -> Node3D:
	var j := joint(parent, name, base)
	var s := Sculpt.new()
	var sp := s.add_painter(func (p, n, v, w): return Color("#4e6e2a").lerp(Color("#6f8f34"), v))
	var lp := s.add_painter(func (p, n, v, w): return Color("#5f8f2e").lerp(Color("#a8cf5a"), clampf(n.y * 0.5 + 0.3 + Sculpt.noise(p * 40.0) * 0.3, 0.0, 1.0)))
	var d := dir.normalized()
	var side := d.cross(out).normalized()
	var up := side.cross(d).normalized()
	var tip := base + d * length * 0.9 + up * length * 0.16
	var pts := [base, base + d * length * 0.45 + up * length * 0.04, base + d * length * 0.82 + up * length * 0.1, tip, tip - d * length * 0.06 + up * length * 0.05]
	s.tube(pts, [length * 0.035, length * 0.028, length * 0.02, length * 0.016, length * 0.012], sp, {"sides": 4, "per": 2})
	for k in range(pinnae):
		var t := 0.12 + 0.68 * float(k) / maxf(1.0, pinnae - 1)
		var at := base.lerp(base + d * length * 0.82 + up * length * 0.1, t)
		var l := length * 0.22 * (1.0 - t * 0.75)
		for f: float in [-1.0, 1.0]:
			var leaf_dir := (side * f + d * 0.35).normalized()
			s.blob(at + leaf_dir * l * 0.5, Vector3(l * 0.5, l * 0.06, l * 0.16), lp, {"lat": 2, "lon": 5, "basis": Basis(leaf_dir, up, leaf_dir.cross(up)).orthonormalized()})
	part(j, "Frond", s)
	if dew != null:
		var ds := Sculpt.new(); var dp := ds.add_painter(func (p, n, v, w): return Color("#d4ff96"))
		ds.blob(pts[4], Vector3.ONE * length * 0.04, dp, {"lat": 4, "lon": 6})
		part(j, "Dew", ds, dew)
	return j


## A little hanging church bell, mouth down: for the Dawnbell's plumes.
func tiny_bell(s: Sculpt, painter: int, at: Vector3, size: float) -> void:
	var profile: Array = []
	for pr in [Vector2(0, 0.5), Vector2(0.16, 0.48), Vector2(0.24, 0.34), Vector2(0.27, 0.1), Vector2(0.33, -0.2), Vector2(0.44, -0.38), Vector2(0.42, -0.44), Vector2(0.3, -0.36), Vector2(0, -0.3)]:
		profile.append(pr * size)
	s.lathe(at, profile, painter, {"sides": 10})


## A four-legged animal built the way a real one is shaped: the torso and neck as one smooth
## loft whose back line and belly line follow their own curves (deep chest, tucked waist,
## rounded rump), the head as a loft from skull to nose, and each leg as a muscled loft that
## starts deep inside the body (shoulder blade, haunch) and narrows to knobby joints and slim
## cannons. `spec` holds the measurements:
##   torso: [z, top, bottom, half_width] rows from the tail end to the chest
##   neck, head, jaw: [point, Vector3(half_width, up, down)] rows
##   fore, hind: [point on the right side, Vector3(half_width, front, back)] rows, top to foot
##   fore_knee, hind_knee: which row is the joint the lower leg folds at
##   coat, face, legs (painters), foot (Callable(sculpt, end_point))
func quad(spec: Dictionary) -> Dictionary:
	var coat: Callable = spec.coat
	var body := Sculpt.new(); var bp := body.add_painter(coat)
	var pts: Array = []; var secs: Array = []
	for row in spec.torso:
		var half: float = (float(row[1]) - float(row[2])) * 0.5
		pts.append(Vector3(0, (float(row[1]) + float(row[2])) * 0.5, float(row[0]))); secs.append(Vector3(float(row[3]), half, half))
	body.loft(pts, secs, bp, {"sides": int(spec.get("sides", 16)), "per": 3, "lump": float(spec.get("lump", 0.0)), "lump_freq": float(spec.get("lump_freq", 3.1)), "cap_len": 0.8})
	if spec.has("neck"):
		var np: Array = []; var ns: Array = []
		for row in spec.neck: np.append(row[0]); ns.append(row[1])
		body.loft(np, ns, bp, {"sides": 14, "per": 3, "cap0": false, "cap_len": 0.5})
	var head := joint(root, "Head", spec.head_at)
	var hs := Sculpt.new(); var hp := hs.add_painter(spec.get("face", coat))
	var hpts: Array = []; var hsecs: Array = []
	for row in spec.head: hpts.append(row[0]); hsecs.append(row[1])
	hs.loft(hpts, hsecs, hp, {"sides": 14, "per": 3, "cap_len": 0.6, "shape": float(spec.get("head_shape", 2.2))})
	if spec.has("jaw"):
		var jp: Array = []; var js: Array = []
		for row in spec.jaw: jp.append(row[0]); js.append(row[1])
		hs.loft(jp, js, hp, {"sides": 10, "per": 2, "cap_len": 0.5})
	var leg_paint: Callable = spec.get("legs", coat)
	var legs: Array = []; var knees: Array = []
	for limb in [["Front", spec.fore, int(spec.fore_knee)], ["Hind", spec.hind, int(spec.hind_knee)]]:
		for side: float in [-1.0, 1.0]:
			var lp: Array = []; var ls: Array = []
			for row in limb[1]:
				var p: Vector3 = row[0]
				lp.append(Vector3(p.x * side, p.y, p.z)); ls.append(row[1])
			var k: int = limb[2]
			var hip := joint(root, limb[0] + ("Left" if side < 0 else "Right") + "Leg", lp[0])
			var us := Sculpt.new(); var up := us.add_painter(leg_paint)
			var leg_up: Vector3 = spec.get("leg_up", Vector3.FORWARD)
			us.loft(lp.slice(0, k + 1), ls.slice(0, k + 1), up, {"sides": 10, "per": 3, "up": leg_up, "cap_len": 0.6})
			part(hip, "Upper", us, spec.get("material", null))
			var knee := joint(hip, "Knee", lp[k])
			var lsc := Sculpt.new(); var lpp := lsc.add_painter(leg_paint)
			lsc.loft(lp.slice(k), ls.slice(k), lpp, {"sides": 9, "per": 2, "up": leg_up, "cap_len": 0.4})
			(spec.foot as Callable).call(lsc, lp[-1])
			part(knee, "Lower", lsc, spec.get("material", null))
			legs.append(hip); knees.append(knee)
	return {"body": body, "head": head, "head_sculpt": hs, "head_painter": hp, "legs": legs, "knees": knees, "spec": spec}


## A point on the torso loft's surface at length z, `th` radians round from the top line
## (positive to the right side), lifted `lift` off the skin.
static func torso_point(torso: Array, z: float, th: float, lift := 0.0) -> Vector3:
	var rows := torso.duplicate(); rows.sort_custom(func (a, b): return float(a[0]) < float(b[0]))
	var a: Array = rows[0]; var b: Array = rows[-1]
	for i in range(rows.size() - 1):
		if z >= float(rows[i][0]) and z <= float(rows[i + 1][0]): a = rows[i]; b = rows[i + 1]
	var t := clampf((z - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0)
	var top := lerpf(float(a[1]), float(b[1]), t); var bottom := lerpf(float(a[2]), float(b[2]), t); var w := lerpf(float(a[3]), float(b[3]), t)
	var c := (top + bottom) * 0.5; var h := (top - bottom) * 0.5
	return Vector3(sin(th) * (w + lift), c + cos(th) * (h + lift), z)


## Saves the wildlife rig (paths from the root) and the meta the game reads.
func wild_finish(name: String, rig: Dictionary, species := "", anatomy := "") -> Node3D:
	root.name = name
	if species != "": root.set_meta("species", species); root.set_meta("anatomy", anatomy)
	var full := {"head": null, "legs": [], "knees": [], "ears": [], "tails": [], "wings": [], "wing_meshes": [], "features": {}}
	full.merge(rig, true)
	var paths := {}
	for key in full:
		var v = full[key]
		if v is Node: paths[key] = root.get_path_to(v)
		elif v is Array: paths[key] = v.map(func (n): return root.get_path_to(n))
		elif v is Dictionary:
			var f := {}
			for fk in v:
				var item = v[fk]
				f[fk] = item.map(func (n): return root.get_path_to(n)) if item is Array else root.get_path_to(item)
			paths[key] = f
		else: paths[key] = null
	root.set_meta("rig_bindings", paths)
	root.set_meta("actor_properties", {})
	root.set_meta("geometry_revision", "sculpted-1")
	root.set_meta("sculpt_triangles", triangles(root))
	_own(root, root)
	return root


# ------------------------------------------------------------------ fox

## Red fox: rusty orange coat, white chin, cheeks, throat and belly, black "stockings" on the
## legs, black backs to its big ears, and a huge brush of a tail with a white tip.
const FOX_RED := Color("#c65a1e")
const FOX_DEEP := Color("#9c3f17")
const FOX_WHITE := Color("#ece4d6")
const FOX_BLACK := Color("#231914")


static func fox_coat(p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
	var c := FOX_RED.lerp(FOX_DEEP, clampf(n.y * 0.55 + Sculpt.fbm(Vector3(p.x * 12.0, p.y * 12.0, p.z * 4.0)) * 0.5, 0.0, 1.0))
	c = c.lerp(Color("#d9935a"), clampf(-n.y * 0.5, 0.0, 0.4))
	# Grizzled grey across the back and haunches.
	c = c.lerp(Color("#8a7466"), smoothstep(0.62, 0.95, n.y) * smoothstep(-0.1, 0.25, p.z) * 0.35)
	var white := smoothstep(-0.25, -0.6, n.y) * smoothstep(0.5, 0.42, p.y) * smoothstep(0.3, 0.1, p.z)
	# Throat and chest: the front of the neck, down to between the forelegs.
	white = maxf(white, smoothstep(-0.28, -0.38, p.z) * smoothstep(0.1, -0.35, n.y + n.z * 0.4) * smoothstep(0.7, 0.62, p.y) * smoothstep(0.32, 0.38, p.y))
	# Black stockings running up the front of the legs.
	var stocking := smoothstep(0.3, 0.2, p.y + n.z * 0.04) * smoothstep(0.43, 0.38, p.y)
	stocking = maxf(stocking, smoothstep(0.3, 0.22, p.y))
	c = c.lerp(FOX_WHITE.darkened(Sculpt.noise(p * 30.0) * 0.06), white)
	return c.lerp(FOX_BLACK.lightened(Sculpt.noise(p * 25.0) * 0.1), stocking * smoothstep(0.34, 0.3, absf(p.z) * 0.0 + p.y))


static func fox_face(p: Vector3, n: Vector3, v: float, w: float) -> Color:
	var c := fox_coat(p, n, v, w)
	# White cheeks, lips and chin; a dark line from the eye down to the muzzle.
	var white := smoothstep(0.688, 0.665, p.y) * smoothstep(-0.48, -0.53, p.z)
	white = maxf(white, smoothstep(0.045, 0.075, absf(p.x)) * smoothstep(0.7, 0.672, p.y) * smoothstep(-0.46, -0.52, p.z) * smoothstep(-0.64, -0.6, p.z))
	c = c.lerp(FOX_WHITE, white)
	var tear := smoothstep(0.012, 0.0, absf(p.y - (0.712 - (-0.56 - p.z) * 0.5))) * smoothstep(-0.55, -0.58, p.z) * smoothstep(-0.66, -0.62, p.z) * smoothstep(0.02, 0.035, absf(p.x))
	return c.lerp(Color("#3a2218"), tear * 0.8)


static func fox_ear(p: Vector3, n: Vector3, v: float, _w: float) -> Color:
	# Black on the back, pale furred inside, a rusty base.
	var back := smoothstep(-0.1, 0.35, n.z)
	var c := Color("#e8d6c0").lerp(Color("#c99a80"), v * 0.4)
	c = c.lerp(FOX_BLACK, back * smoothstep(0.15, 0.4, v))
	return c.lerp(FOX_RED, smoothstep(0.28, 0.1, v) * back)


static func fox_tail(p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
	var c := FOX_RED.lerp(FOX_DEEP, clampf(n.y * 0.4 + Sculpt.fbm(p * 14.0) * 0.6, 0.0, 1.0))
	c = c.lerp(Color("#4a2e22"), smoothstep(0.55, 0.9, n.y) * 0.45)
	c = c.lerp(Color("#e4c9a8"), smoothstep(-0.4, -0.85, n.y) * 0.35)
	# The tip pales into mist.
	return c.lerp(Color("#d6f4ee").darkened(Sculpt.noise(p * 30.0) * 0.08), smoothstep(0.88, 1.0, p.z + Sculpt.noise(p * 12.0) * 0.04))


func _fox() -> Node3D:
	var coat := Callable(self, "fox_coat")
	# Red fox: a slim, deep-chested body on long fine legs; a narrow, pointed muzzle.
	var q := quad({"coat": coat, "face": Callable(self, "fox_face"),
		"torso": [[0.37, 0.55, 0.45, 0.055], [0.31, 0.585, 0.4, 0.09], [0.18, 0.585, 0.415, 0.098], [0.02, 0.575, 0.44, 0.09], [-0.14, 0.595, 0.39, 0.105], [-0.27, 0.61, 0.37, 0.11], [-0.37, 0.6, 0.4, 0.095], [-0.43, 0.57, 0.46, 0.055]],
		"neck": [[Vector3(0, 0.54, -0.33), Vector3(0.075, 0.085, 0.09)], [Vector3(0, 0.61, -0.44), Vector3(0.062, 0.065, 0.075)], [Vector3(0, 0.68, -0.5), Vector3(0.055, 0.055, 0.055)]],
		"head_at": Vector3(0, 0.7, -0.52),
		"head": [[Vector3(0, 0.72, -0.465), Vector3(0.05, 0.05, 0.05)], [Vector3(0, 0.73, -0.515), Vector3(0.074, 0.058, 0.058)], [Vector3(0, 0.716, -0.57), Vector3(0.076, 0.046, 0.058)], [Vector3(0, 0.694, -0.625), Vector3(0.04, 0.034, 0.04)], [Vector3(0, 0.682, -0.685), Vector3(0.025, 0.022, 0.027)], [Vector3(0, 0.678, -0.73), Vector3(0.014, 0.014, 0.015)]],
		"fore": [[Vector3(0.065, 0.53, -0.27), Vector3(0.04, 0.07, 0.065)], [Vector3(0.082, 0.39, -0.255), Vector3(0.03, 0.04, 0.045)], [Vector3(0.08, 0.26, -0.262), Vector3(0.021, 0.024, 0.024)], [Vector3(0.078, 0.12, -0.27), Vector3(0.017, 0.02, 0.019)], [Vector3(0.078, 0.05, -0.28), Vector3(0.015, 0.017, 0.017)]],
		"fore_knee": 3,
		"hind": [[Vector3(0.06, 0.52, 0.25), Vector3(0.045, 0.075, 0.08)], [Vector3(0.088, 0.39, 0.2), Vector3(0.042, 0.06, 0.065)], [Vector3(0.084, 0.27, 0.285), Vector3(0.024, 0.03, 0.04)], [Vector3(0.08, 0.16, 0.33), Vector3(0.016, 0.017, 0.026)], [Vector3(0.078, 0.07, 0.31), Vector3(0.015, 0.017, 0.017)]],
		"hind_knee": 3,
		"foot": paw_foot(0.024, coat)})
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	var np := hs.add_painter(func (p, n, v, w): return NOSE.lightened(clampf(n.y, 0.0, 1.0) * 0.25))
	hs.blob(Vector3(0, 0.683, -0.738), Vector3(0.015, 0.012, 0.01), np, {"lat": 4, "lon": 7})
	# Cheek ruffs flaring out below the ears, and the throat ruff.
	for side: float in [-1.0, 1.0]:
		hs.blob(Vector3(0.06 * side, 0.685, -0.51), Vector3(0.035, 0.035, 0.045), hp, {"lat": 5, "lon": 7, "lump": 0.3})
	part(head, "Head", hs)
	part(root, "Body", q.body)
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var ear := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.045 * side, 0.775, -0.505))
		var es := Sculpt.new(); var ep := es.add_painter(Callable(self, "fox_ear"))
		es.tube([Vector3(0.045 * side, 0.76, -0.505), Vector3(0.064 * side, 0.83, -0.5), Vector3(0.08 * side, 0.9, -0.495)], [0.048, 0.034, 0.002], ep, {"sides": 7, "per": 2, "cap1": false, "flat": 0.38, "side": Vector3.BACK})
		part(ear, "Ear", es)
		ears.append(ear)
	eyes(head, [Vector3(0.056, 0.726, -0.57), Vector3(-0.056, 0.726, -0.57)], 0.016, Color("#8ff0dc"), true, Vector3(0.6, 0.1, -0.8))

	var legs: Array = q.legs; var knees: Array = q.knees

	var tail_pts := [Vector3(0, 0.53, 0.35), Vector3(0, 0.47, 0.5), Vector3(0, 0.4, 0.66), Vector3(0, 0.33, 0.82), Vector3(0, 0.28, 0.95), Vector3(0, 0.26, 1.03)]
	var tails := tail_chain(tail_pts, [0.045, 0.1, 0.125, 0.12, 0.09, 0.025], Callable(self, "fox_tail"), [[0, 2], [2, 3], [3, 5]], {"lump": 0.18, "sides": 10})
	# The Mistrunner leaves mist behind it: wisps curl off the tail tip and trail from its paws,
	# and a pale crescent glows on its brow.
	var mist := glow_mat(Color("#c4f6ee"), 0.8, 0.38)
	var wp := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#e6fffb").lerp(Color("#86d8d0"), v)
	var ms := Sculpt.new(); var mp := ms.add_painter(wp)
	var tip: Vector3 = tail_pts[4]
	# The tail tip breaks up into puffs of mist that curl up and away behind it.
	for k in range(9):
		var t := float(k) / 8.0
		var at := tip + Vector3(sin(t * 5.0) * 0.06, 0.01 + t * t * 0.25, 0.02 + t * 0.32)
		var r := 0.1 * (1.0 - t * 0.65)
		ms.blob(at, Vector3(r, r * 0.8, r * 1.1), mp, {"lat": 5, "lon": 8, "lump": 0.45})
	part(tails[-1], "MistWisps", ms, mist)
	for i in range(knees.size()):
		var paw_at: Vector3 = Vector3(0.08 * (-1.0 if i % 2 == 0 else 1.0), 0.03, -0.29 if i < 2 else 0.29)
		var fs := Sculpt.new(); var fp := fs.add_painter(wp)
		for k in range(4):
			var r := 0.06 - k * 0.011
			fs.blob(paw_at + Vector3(0, 0.015 + k * 0.022, 0.02 + k * 0.06), Vector3(r * 1.2, r * 0.6, r * 1.3), fp, {"lat": 4, "lon": 7, "lump": 0.4})
		part(knees[i], "MistTrail", fs, mist)
	var cs := Sculpt.new(); var cp := cs.add_painter(func (p, n, v, w): return Color("#b8fff2"))
	var arc: Array = []; var arc_r: Array = []
	for k in range(7):
		var x := (k - 3) * 0.011
		arc.append(Vector3(x, 0.774 - x * x * 6.0, -0.535 + absf(x) * 0.3)); arc_r.append(0.0045 * (1.0 - absf(k - 3) / 4.0))
	cs.tube(arc, arc_r, cp, {"sides": 4, "per": 1})
	part(head, "BrowCrescent", cs, glow_mat(Color("#a8fff0"), 2.0))
	return wild_finish("Mistrunner Fox", {"head": head, "legs": legs, "knees": knees, "ears": ears, "tails": tails, "features": {"mist_tail": tails[-1]}})


# ------------------------------------------------------------------ hare

## Brown hare: long legs and longer ears than a rabbit, black-tipped; big amber eyes set high
## on the side of the head; tawny, black-flecked coat, white belly; tail black on top.
static func hare_coat(p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
	var tick := Sculpt.noise(p * 70.0)
	var c := Color("#a87a48").lerp(Color("#6e4e30"), clampf(n.y * 0.6 + tick * 0.55 - 0.1, 0.0, 1.0))
	c = c.lerp(Color("#1e1610"), smoothstep(0.62, 0.8, tick) * smoothstep(0.1, 0.6, n.y) * 0.6)
	c = c.lerp(Color("#c28a52"), smoothstep(0.15, -0.3, n.y) * 0.5)
	var white := smoothstep(-0.35, -0.7, n.y) * smoothstep(0.32, 0.24, p.y)
	return c.lerp(Color("#eee6d8"), white)


static func hare_face(p: Vector3, n: Vector3, v: float, w: float) -> Color:
	var c := hare_coat(p, n, v, w)
	var ring := 0.0
	for side: float in [-1.0, 1.0]:
		var d := Vector2(p.y - 0.475, p.z + 0.27).length() if signf(p.x) == side else 9.0
		ring = maxf(ring, smoothstep(0.036, 0.028, d) * smoothstep(0.018, 0.024, d))
	c = c.lerp(Color("#c9a77a"), ring * 0.5)
	# Soft cream muzzle and chin.
	c = c.lerp(Color("#d9c2a0"), smoothstep(0.43, 0.41, p.y) * smoothstep(-0.3, -0.33, p.z) * 0.8)
	return c


static func hare_ear(_p: Vector3, n: Vector3, v: float, _w: float) -> Color:
	var c := Color("#a27a50").lerp(Color("#8a6644"), clampf(n.z, 0.0, 1.0))
	c = c.lerp(Color("#d6b8a0"), smoothstep(-0.2, -0.6, n.x * signf(_p.x)) * 0.0)
	c = c.lerp(Color("#e3cdb4"), smoothstep(0.3, 0.7, -n.z) * 0.5)
	return c.lerp(Color("#15100c"), smoothstep(0.8, 0.86, v))


func _hare() -> Node3D:
	var coat := Callable(self, "hare_coat")
	# Brown hare, crouched: the back arching up to high haunches, long hind legs folded with
	# the long feet flat on the ground, slim forelegs, a short neck and a blunt head.
	var T := [[0.25, 0.32, 0.2, 0.05], [0.19, 0.4, 0.15, 0.105], [0.08, 0.43, 0.15, 0.115], [-0.04, 0.41, 0.17, 0.1], [-0.13, 0.37, 0.19, 0.088], [-0.2, 0.34, 0.215, 0.068]]
	var front_paw := func (s: Sculpt, at: Vector3) -> void:
		s.blob(at + Vector3(0, 0, -0.012), Vector3(0.02, 0.014, 0.03), s.add_painter(coat), {"lat": 4, "lon": 7})
	var q := quad({"coat": coat, "face": Callable(self, "hare_face"), "torso": T,
		"neck": [[Vector3(0, 0.32, -0.16), Vector3(0.065, 0.07, 0.075)], [Vector3(0, 0.4, -0.22), Vector3(0.05, 0.055, 0.06)], [Vector3(0, 0.44, -0.24), Vector3(0.045, 0.045, 0.045)]],
		"head_at": Vector3(0, 0.46, -0.26),
		"head": [[Vector3(0, 0.48, -0.215), Vector3(0.045, 0.045, 0.045)], [Vector3(0, 0.482, -0.255), Vector3(0.056, 0.058, 0.056)], [Vector3(0, 0.47, -0.3), Vector3(0.052, 0.05, 0.052)], [Vector3(0, 0.448, -0.345), Vector3(0.036, 0.034, 0.037)], [Vector3(0, 0.438, -0.372), Vector3(0.022, 0.022, 0.022)]],
		"fore": [[Vector3(0.045, 0.27, -0.15), Vector3(0.035, 0.05, 0.045)], [Vector3(0.05, 0.17, -0.17), Vector3(0.022, 0.027, 0.026)], [Vector3(0.048, 0.07, -0.19), Vector3(0.016, 0.018, 0.018)], [Vector3(0.048, 0.022, -0.21), Vector3(0.014, 0.016, 0.016)]],
		"fore_knee": 2,
		"hind": [[Vector3(0.062, 0.3, 0.12), Vector3(0.055, 0.11, 0.1)], [Vector3(0.088, 0.18, 0.0), Vector3(0.045, 0.06, 0.06)], [Vector3(0.088, 0.06, 0.15), Vector3(0.018, 0.022, 0.032)], [Vector3(0.088, 0.025, 0.04), Vector3(0.016, 0.018, 0.018)]],
		"hind_knee": 2, "foot": front_paw})
	part(root, "Body", q.body)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	for side: float in [-1.0, 1.0]:
		hs.blob(Vector3(0.026 * side, 0.445, -0.33), Vector3(0.028, 0.026, 0.032), hp, {"lat": 5, "lon": 8})
	hs.blob(Vector3(0, 0.445, -0.385), Vector3(0.011, 0.008, 0.006), hs.add_painter(func (p, n, v, w): return Color("#c48a86")), {"lat": 4, "lon": 6})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.05, 0.482, -0.272), Vector3(-0.05, 0.482, -0.272)], 0.018, Color("#8a5a26"), false, Vector3(1, 0.15, -0.35))
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var ear := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.025 * side, 0.52, -0.24))
		var es := Sculpt.new(); var ep := es.add_painter(Callable(self, "hare_ear"))
		es.tube([Vector3(0.025 * side, 0.51, -0.24), Vector3(0.04 * side, 0.61, -0.215), Vector3(0.055 * side, 0.71, -0.19), Vector3(0.065 * side, 0.78, -0.17)], [0.022, 0.034, 0.03, 0.004], ep, {"sides": 8, "per": 2, "cap1": false, "flat": 0.35, "side": Vector3(1, 0, 0.35)})
		part(ear, "Ear", es)
		ears.append(ear)
	var legs: Array = q.legs; var knees: Array = q.knees
	# The long hind feet rest flat on the ground from the hock forward.
	for i in [2, 3]:
		var side := -1.0 if i == 2 else 1.0
		var fs := Sculpt.new(); var fp := fs.add_painter(coat)
		var at := Vector3(0.088 * side, 0.025, 0.04)
		fs.tube([at + Vector3(0, 0, 0.11), at + Vector3(0, -0.002, 0.03), at + Vector3(0, -0.004, -0.04)], [0.024, 0.021, 0.017], fp, {"sides": 7, "per": 2, "flat": 0.9})
		part(knees[i], "Foot", fs)
	var tail_paint := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#eeeae2").lerp(Color("#18120e"), smoothstep(-0.1, 0.4, n.y - n.z * 0.4))
	var tails := tail_chain([Vector3(0, 0.3, 0.22), Vector3(0, 0.31, 0.27), Vector3(0, 0.3, 0.3)], [0.03, 0.033, 0.012], tail_paint, [[0, 2]], {"sides": 8, "lump": 0.2})
	# Ferns grow up the backs of its ears and sprout from its shoulders and rump, each curled
	# tip holding a glowing drop of dew.
	var dew := glow_mat(Color("#c8ff8a"), 1.8)
	var fronds: Array = []
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var ear: Node3D = ears[i]
		fronds.append(fern(ear, "EarFern", Vector3(0.04 * side, 0.54, -0.2), Vector3(0.25 * side, 1.0, 0.45), 0.3, Vector3(side, 0.3, 0.0), 9, dew))
		fronds.append(fern(ear, "EarFernSmall", Vector3(0.035 * side, 0.53, -0.205), Vector3(0.7 * side, 0.6, 0.35), 0.17, Vector3(0, 1, 0), 6, dew))
		fronds.append(fern(root, "ShoulderFern", torso_point(T, -0.1, side * 0.4, -0.01), Vector3(0.45 * side, 0.7, 0.6), 0.2, Vector3(side, 0.5, 0), 7, dew))
	fronds.append(fern(root, "RumpFern", torso_point(T, 0.08, 0.0, -0.01), Vector3(0.1, 0.9, 0.5), 0.17, Vector3(1, 0, 0), 6, dew))
	var ms := Sculpt.new(); var mp := ms.add_painter(moss)
	moss_clump(ms, mp, torso_point(T, 0.06, 0.0, -0.01), 0.055, 4)
	part(root, "Moss", ms)
	return wild_finish("Fernhare", {"head": head, "legs": legs, "knees": knees, "ears": ears, "tails": tails, "features": {"fronds": fronds}})

# ------------------------------------------------------------------ deer

## Red deer stag: a big, long-legged deer, red-brown with a darker, shaggy mane on its neck,
## a pale cream rump patch and a short tail, and a full head of branching antlers: brow,
## bez and trez tines reaching forward and a crown of tines at the top. The crown tips
## glimmer faintly, which is how the Glimmerstag got its name.
static func deer_coat(p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
	var c := Color("#8c5230").lerp(Color("#6a3c22"), clampf(n.y * 0.5 + Sculpt.fbm(Vector3(p.x * 8.0, p.y * 8.0, p.z * 3.0)) * 0.5, 0.0, 1.0))
	c = c.lerp(Color("#b08a64"), smoothstep(-0.3, -0.8, n.y) * 0.6)
	# The darker, greyer neck and mane.
	c = c.lerp(Color("#4e3828").lerp(Color("#6b5340"), Sculpt.fbm(p * 10.0)), smoothstep(-0.4, -0.5, p.z) * smoothstep(0.9, 1.0, p.y) * 0.85)
	# Pale rump patch round the tail.
	var rump := smoothstep(0.42, 0.55, p.z) * smoothstep(0.1, 0.5, n.z) * smoothstep(0.65, 0.78, p.y)
	c = c.lerp(Color("#dcc7a0"), rump)
	# Legs darken towards the hooves.
	return c.lerp(Color("#4a3020"), smoothstep(0.6, 0.25, p.y) * 0.6)


static func deer_face(p: Vector3, n: Vector3, v: float, w: float) -> Color:
	var c := deer_coat(p, n, v, w)
	c = c.lerp(Color("#5a3a26"), smoothstep(-0.85, -0.95, p.z) * 0.6)
	# Pale chin and lips.
	c = c.lerp(Color("#d8c8b0"), smoothstep(1.47, 1.44, p.y) * smoothstep(-0.88, -0.95, p.z))
	# Dark tear gland in front of each eye.
	for side: float in [-1.0, 1.0]:
		c = c.lerp(Color("#2a1a12"), smoothstep(0.022, 0.012, Vector3(p.x - 0.07 * side, p.y - 1.53, p.z + 0.86).length()) * 0.8)
	return c


static func antler_paint(p: Vector3, _n: Vector3, v: float, _w: float) -> Color:
	var c := Color("#5e4632").lerp(Color("#8a6e50"), clampf(Sculpt.noise(p * 40.0) * 0.6 + 0.2, 0.0, 1.0))
	return c.lerp(Color("#efe4cc"), smoothstep(0.55, 0.95, v))


func tine(s: Sculpt, ap: int, from: Vector3, dir: Vector3, length: float, r: float, curl := Vector3(0, 0.3, 0)) -> Vector3:
	var d := dir.normalized()
	var tip := from + d * length + curl * length * 0.4
	s.tube([from, from + d * length * 0.55 + curl * length * 0.08, tip], [r, r * 0.68, r * 0.2], ap, {"sides": 6, "per": 2, "cap0": false, "cap_rings": 1})
	return tip


func _deer() -> Node3D:
	var coat := Callable(self, "deer_coat")
	# Red deer stag: a long, deep body with high withers, a heavy maned neck carried upright,
	# long slender legs with knobby knees and hocks, a long face.
	var q := quad({"coat": coat, "face": Callable(self, "deer_face"),
		"torso": [[0.63, 1.03, 0.88, 0.07], [0.56, 1.08, 0.79, 0.15], [0.4, 1.1, 0.74, 0.18], [0.15, 1.07, 0.7, 0.2], [-0.1, 1.09, 0.63, 0.21], [-0.3, 1.15, 0.6, 0.2], [-0.45, 1.12, 0.68, 0.16], [-0.55, 1.03, 0.8, 0.1]],
		"neck": [[Vector3(0, 0.93, -0.38), Vector3(0.14, 0.22, 0.24)], [Vector3(0, 1.17, -0.56), Vector3(0.11, 0.14, 0.18)], [Vector3(0, 1.4, -0.68), Vector3(0.085, 0.09, 0.11)], [Vector3(0, 1.53, -0.73), Vector3(0.07, 0.07, 0.075)]],
		"head_at": Vector3(0, 1.55, -0.74),
		"head": [[Vector3(0, 1.59, -0.71), Vector3(0.06, 0.055, 0.06)], [Vector3(0, 1.59, -0.77), Vector3(0.08, 0.065, 0.07)], [Vector3(0, 1.56, -0.84), Vector3(0.072, 0.058, 0.068)], [Vector3(0, 1.51, -0.94), Vector3(0.05, 0.048, 0.055)], [Vector3(0, 1.47, -1.02), Vector3(0.04, 0.038, 0.045)], [Vector3(0, 1.45, -1.065), Vector3(0.032, 0.03, 0.034)]],
		"fore": [[Vector3(0.11, 0.97, -0.36), Vector3(0.065, 0.15, 0.12)], [Vector3(0.135, 0.75, -0.33), Vector3(0.055, 0.07, 0.08)], [Vector3(0.12, 0.58, -0.35), Vector3(0.038, 0.048, 0.044)], [Vector3(0.115, 0.42, -0.36), Vector3(0.032, 0.04, 0.034)], [Vector3(0.11, 0.26, -0.36), Vector3(0.021, 0.025, 0.023)], [Vector3(0.11, 0.12, -0.37), Vector3(0.026, 0.03, 0.03)], [Vector3(0.11, 0.07, -0.4), Vector3(0.024, 0.026, 0.026)]],
		"fore_knee": 3,
		"hind": [[Vector3(0.1, 0.94, 0.42), Vector3(0.075, 0.15, 0.17)], [Vector3(0.14, 0.75, 0.33), Vector3(0.065, 0.1, 0.11)], [Vector3(0.13, 0.62, 0.46), Vector3(0.045, 0.05, 0.08)], [Vector3(0.12, 0.52, 0.54), Vector3(0.03, 0.03, 0.06)], [Vector3(0.11, 0.3, 0.5), Vector3(0.021, 0.025, 0.025)], [Vector3(0.11, 0.12, 0.48), Vector3(0.026, 0.03, 0.03)], [Vector3(0.11, 0.07, 0.45), Vector3(0.024, 0.026, 0.026)]],
		"hind_knee": 3,
		"foot": hoof_foot(0.045)})
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	var np := hs.add_painter(func (p, n, v, w): return NOSE.lightened(clampf(n.y, 0.0, 1.0) * 0.3))
	hs.blob(Vector3(0, 1.462, -1.08), Vector3(0.036, 0.024, 0.016), np, {"lat": 4, "lon": 8})
	# A shaggy mane hangs beneath the neck.
	var body: Sculpt = q.body
	body.tube([Vector3(0, 0.95, -0.5), Vector3(0, 1.08, -0.62), Vector3(0, 1.26, -0.7), Vector3(0, 1.4, -0.74)], [0.1, 0.1, 0.08, 0.05], body.add_painter(coat), {"sides": 9, "per": 3, "lump": 0.45, "flat": 0.7})
	part(root, "Body", body)
	var ap := hs.add_painter(Callable(self, "antler_paint"))
	var bur := hs.add_painter(func (p, n, v, w): return Color("#6a5038").darkened(Sculpt.noise(p * 50.0) * 0.3))
	var tips: Array = []
	var lichen := hs.add_painter(func (p, n, v, w): return Color("#a9b88a").lerp(Color("#d6e0b8"), v))
	for side: float in [-1.0, 1.0]:
		var b0 := Vector3(0.05 * side, 1.64, -0.75)
		hs.blob(b0, Vector3(0.035, 0.02, 0.035), bur, {"lat": 4, "lon": 7, "lump": 0.4})
		# The main beam sweeps up, out and back, then curves forward into the crown.
		var beam := [b0, b0 + Vector3(0.1 * side, 0.1, 0.07), b0 + Vector3(0.22 * side, 0.27, 0.13), b0 + Vector3(0.3 * side, 0.45, 0.12), b0 + Vector3(0.3 * side, 0.6, 0.04)]
		hs.tube(beam, [0.036, 0.032, 0.027, 0.022, 0.016], ap, {"sides": 6, "per": 2, "cap0": false, "cap_rings": 1})
		tine(hs, ap, b0 + Vector3(0.03 * side, 0.035, 0.02), Vector3(0.25 * side, 0.3, -1.0), 0.21, 0.022)
		tine(hs, ap, b0 + Vector3(0.07 * side, 0.08, 0.05), Vector3(0.3 * side, 0.5, -1.0), 0.16, 0.018)
		tine(hs, ap, b0 + Vector3(0.19 * side, 0.24, 0.125), Vector3(0.2 * side, 0.55, -1.0), 0.18, 0.018)
		# The crown: three tines spreading from the top of the beam.
		var crown: Vector3 = beam[3]
		tips.append(tine(hs, ap, crown, Vector3(0.1 * side, 0.9, -0.6), 0.15, 0.016))
		tips.append(tine(hs, ap, crown + Vector3(0.005 * side, 0.08, -0.03), Vector3(0.6 * side, 1.0, 0.2), 0.13, 0.014))
		tips.append(beam[4] + Vector3(0.008 * side, 0.03, -0.01))
		tips.append(tine(hs, ap, crown + Vector3(-0.01 * side, 0.1, -0.04), Vector3(-0.2 * side, 1.0, -0.3), 0.11, 0.013))
		# Seed-lights grown along the beam, and pale lichen beards hanging from it.
		tips.append(beam[1] + Vector3(0.012 * side, 0.02, 0.025)); tips.append(beam[2] + Vector3(0.018 * side, 0.0, 0.02)); tips.append(beam[3] + Vector3(0.015 * side, -0.05, 0.02))
		hanging(hs, lichen, [beam[1] + Vector3(0, -0.01, 0.02), beam[2] + Vector3(0.01 * side, -0.01, 0.0), (beam[2] + beam[3]) * 0.5, beam[3] + Vector3(0.0, -0.02, 0.0)], 0.16, 0.007, Vector3(0.02 * side, 0, 0.02))
		flowers(hs, [b0 + Vector3(-0.03 * side, 0.015, -0.035), b0 + Vector3(0.03 * side, 0.01, 0.03)], 0.014)
	part(head, "Head", hs)
	eyes(head, [Vector3(0.072, 1.565, -0.83), Vector3(-0.072, 1.565, -0.83)], 0.02, Color("#2a1a12"), false, Vector3(1, 0, -0.35))
	# Faint glimmer at the crown tips.
	var gs := Sculpt.new(); var gp := gs.add_painter(func (p, n, v, w): return Color("#ffeeb0"))
	for t: Vector3 in tips: gs.blob(t, Vector3.ONE * 0.016, gp, {"lat": 4, "lon": 6})
	var glimmer := part(head, "Glimmer", gs, glow_mat(Color("#ffe8a0"), 2.2))
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var ear := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.07 * side, 1.62, -0.72))
		var es := Sculpt.new(); var ep := es.add_painter(func (p, n, v, w): return Color("#7a4a2c").lerp(Color("#d9c4a6"), smoothstep(0.0, -0.5, n.z) * 0.7).lerp(Color("#3a2618"), smoothstep(0.85, 1.0, v) * 0.6))
		es.tube([Vector3(0.07 * side, 1.62, -0.72), Vector3(0.14 * side, 1.66, -0.7), Vector3(0.22 * side, 1.69, -0.68)], [0.03, 0.045, 0.004], ep, {"sides": 7, "per": 2, "cap1": false, "flat": 0.35, "side": Vector3(0, 0.3, 1)})
		part(ear, "Ear", es)
		ears.append(ear)

	var legs: Array = q.legs; var knees: Array = q.knees
	var tails := tail_chain([Vector3(0, 1.0, 0.58), Vector3(0, 0.95, 0.65), Vector3(0, 0.88, 0.67)], [0.04, 0.035, 0.015], func (p, n, v, w): return Color("#c9ad84").lerp(Color("#3a2618"), smoothstep(0.2, 0.7, n.y)), [[0, 2]], {"sides": 7})
	# Glowing spots down its back and flanks, like a fawn's that never faded.
	var spots := Sculpt.new(); var sp := spots.add_painter(func (p, n, v, w): return Color("#fff2c8"))
	for row in [[0.45, -0.22, 0.46, 7], [0.95, -0.12, 0.4, 6]]:
		for side: float in [-1.0, 1.0]:
			for k in range(int(row[3])):
				var z := lerpf(float(row[1]), float(row[2]), float(k) / (int(row[3]) - 1)) + Sculpt.noise(Vector3(k, side, 1)) * 0.03
				var th := float(row[0]) + Sculpt.noise(Vector3(k * 2.0, side, 3)) * 0.08
				spots.blob(torso_point(q.spec.torso, z, th * side, 0.002), Vector3.ONE * (0.017 - 0.004 * float(float(row[0]) > 0.5)), sp, {"lat": 3, "lon": 6})
	part(root, "GlimmerSpots", spots, glow_mat(Color("#fff0c0"), 1.1))
	return wild_finish("Glimmerstag", {"head": head, "legs": legs, "knees": knees, "ears": ears, "tails": tails, "features": {"seedlit_antlers": glimmer}})


# ------------------------------------------------------------------ boar

## Wild boar: built like a wedge, a deep chest and high shoulders tapering to small hips; a
## long wedge of a head ending in a flat snout disc; little eyes; small upturned tusks; a
## stiff crest of bristles down the spine; thin legs; a tufted tail. This one has grown a
## cushion of moss on its brow.
static func boar_coat(p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
	var grizzle := Sculpt.noise(Vector3(p.x * 60.0, p.y * 60.0, p.z * 20.0))
	var c := Color("#4c3d30").lerp(Color("#2a211a"), clampf(n.y * 0.4 + Sculpt.fbm(p * 7.0) * 0.6, 0.0, 1.0))
	c = c.lerp(Color("#8a7660"), smoothstep(0.6, 0.85, grizzle) * 0.45)
	c = c.lerp(Color("#5e4c3c"), smoothstep(-0.3, -0.8, n.y) * 0.4)
	return c.lerp(Color("#1e1814"), smoothstep(0.3, 0.12, p.y) * 0.7)


static func boar_mossy(p: Vector3, n: Vector3, v: float, w: float) -> Color:
	var c := boar_coat(p, n, v, w)
	var grow := smoothstep(0.3, 0.7, n.y + 0.35 * Sculpt.fbm(p * 5.0)) * smoothstep(-0.2, -0.05, p.z)
	return c.lerp(moss_color(p), grow)


static func boar_face(p: Vector3, n: Vector3, v: float, w: float) -> Color:
	var c := boar_coat(p, n, v, w)
	# Pale grizzled cheeks and a darker snout.
	c = c.lerp(Color("#9a8a74"), smoothstep(0.08, 0.13, absf(p.x)) * smoothstep(0.5, 0.42, p.y) * smoothstep(-0.55, -0.65, p.z) * 0.6)
	return c.lerp(Color("#221a16"), smoothstep(-0.8, -0.95, p.z) * 0.6)


func _boar_wild() -> Node3D:
	var coat := Callable(self, "boar_coat")
	# Wild boar: a wedge of a body, high and deep over the shoulders, narrow at the hips; almost
	# no neck; a long wedge of a head ending in the snout disc; short slim legs.
	var T := [[0.45, 0.6, 0.42, 0.07], [0.38, 0.68, 0.35, 0.14], [0.22, 0.73, 0.32, 0.17], [0.0, 0.79, 0.3, 0.19], [-0.2, 0.84, 0.3, 0.2], [-0.35, 0.85, 0.33, 0.19], [-0.47, 0.78, 0.38, 0.16], [-0.55, 0.7, 0.44, 0.12]]
	var q := quad({"coat": Callable(self, "boar_mossy"), "face": Callable(self, "boar_face"), "legs": coat, "torso": T, "lump": 0.05,
		"neck": [[Vector3(0, 0.6, -0.48), Vector3(0.14, 0.2, 0.2)], [Vector3(0, 0.6, -0.56), Vector3(0.13, 0.17, 0.16)]],
		"head_at": Vector3(0, 0.6, -0.56),
		"head": [[Vector3(0, 0.65, -0.52), Vector3(0.13, 0.16, 0.17)], [Vector3(0, 0.61, -0.64), Vector3(0.12, 0.14, 0.14)], [Vector3(0, 0.54, -0.76), Vector3(0.085, 0.1, 0.1)], [Vector3(0, 0.47, -0.86), Vector3(0.058, 0.065, 0.065)], [Vector3(0, 0.42, -0.93), Vector3(0.048, 0.048, 0.05)]],
		"fore": [[Vector3(0.11, 0.6, -0.33), Vector3(0.07, 0.13, 0.11)], [Vector3(0.125, 0.36, -0.32), Vector3(0.05, 0.06, 0.06)], [Vector3(0.115, 0.24, -0.34), Vector3(0.032, 0.036, 0.034)], [Vector3(0.11, 0.15, -0.35), Vector3(0.026, 0.03, 0.028)], [Vector3(0.11, 0.07, -0.36), Vector3(0.022, 0.026, 0.026)]],
		"fore_knee": 3,
		"hind": [[Vector3(0.1, 0.53, 0.3), Vector3(0.08, 0.13, 0.12)], [Vector3(0.125, 0.38, 0.24), Vector3(0.06, 0.08, 0.08)], [Vector3(0.115, 0.26, 0.33), Vector3(0.032, 0.035, 0.045)], [Vector3(0.11, 0.16, 0.37), Vector3(0.024, 0.026, 0.03)], [Vector3(0.105, 0.07, 0.35), Vector3(0.022, 0.026, 0.026)]],
		"hind_knee": 3, "foot": hoof_foot(0.035)})
	var body: Sculpt = q.body
	# A crest of stiff bristles along the spine, tallest over the shoulders.
	var brp := body.add_painter(func (p, n, v, w): return Color("#241c16").lerp(Color("#a89478"), v * 0.8))
	for k in range(22):
		var t := float(k) / 21.0
		var z := lerpf(-0.55, -0.02, t)
		var at := torso_point(T, z, (float(k % 3) - 1.0) * 0.12, -0.015)
		var l := 0.05 + 0.08 * sin(PI * clampf((0.1 - z) / 0.7, 0.0, 1.0))
		body.crystal(at, Vector3(at.x * 4.0, 1.0, 0.7), l, 0.013, brp, 3)
	part(root, "Body", body)
	var head: Node3D = q.head; var hs: Sculpt = q.head_sculpt; var hp: int = q.head_painter
	var dp := hs.add_painter(func (p, n, v, w): return Color("#6a5048").lerp(Color("#3a2a26"), Sculpt.noise(p * 40.0) * 0.5))
	var nostril := hs.add_painter(func (p, n, v, w): return Color("#120c0a"))
	var ivory := hs.add_painter(func (p, n, v, w): return Color("#efe3c4").darkened((1.0 - v) * 0.3))
	hs.blob(Vector3(0, 0.42, -0.955), Vector3(0.052, 0.047, 0.014), dp, {"lat": 5, "lon": 10})
	for side: float in [-1.0, 1.0]:
		hs.blob(Vector3(0.018 * side, 0.42, -0.968), Vector3(0.01, 0.014, 0.005), nostril, {"lat": 3, "lon": 5})
		hs.tube([Vector3(0.04 * side, 0.37, -0.85), Vector3(0.065 * side, 0.395, -0.88), Vector3(0.075 * side, 0.44, -0.86)], [0.012, 0.009, 0.002], ivory, {"sides": 5, "per": 2, "cap1": false})
		hs.blob(Vector3(0.08 * side, 0.665, -0.69), Vector3(0.03, 0.016, 0.035), hp, {"lat": 4, "lon": 6})
	# The lower jaw and jowls.
	hs.loft([Vector3(0, 0.47, -0.58), Vector3(0, 0.42, -0.74), Vector3(0, 0.385, -0.86)], [Vector3(0.09, 0.05, 0.06), Vector3(0.06, 0.04, 0.04), Vector3(0.038, 0.028, 0.025)], hp, {"sides": 10, "per": 2})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.09, 0.635, -0.7), Vector3(-0.09, 0.635, -0.7)], 0.016, Color("#c8862a"), false, Vector3(1, 0.15, -0.6))
	var ms := Sculpt.new(); var mp := ms.add_painter(moss)
	ms.blob(Vector3(0, 0.745, -0.62), Vector3(0.09, 0.035, 0.1), mp, {"lat": 5, "lon": 9, "lump": 0.6})
	ms.blob(Vector3(0.035, 0.765, -0.58), Vector3(0.045, 0.025, 0.045), mp, {"lat": 4, "lon": 7, "lump": 0.5})
	var brow := joint(head, "MossBrow", Vector3(0, 0.745, -0.62))
	part(brow, "Moss", ms)
	var ears: Array = []
	for side: float in [-1.0, 1.0]:
		var ear := joint(head, "LeftEar" if side < 0 else "RightEar", Vector3(0.09 * side, 0.73, -0.53))
		var es := Sculpt.new(); var ep := es.add_painter(func (p, n, v, w): return Color("#3a2e24").lerp(Color("#8a7a66"), smoothstep(0.7, 1.0, v) * 0.5))
		es.tube([Vector3(0.09 * side, 0.72, -0.53), Vector3(0.12 * side, 0.8, -0.51), Vector3(0.14 * side, 0.86, -0.47)], [0.04, 0.03, 0.003], ep, {"sides": 6, "per": 2, "cap1": false, "flat": 0.4, "side": Vector3(0, 0, 1), "lump": 0.15})
		part(ear, "Ear", es)
		ears.append(ear)
	var legs: Array = q.legs; var knees: Array = q.knees
	var tail_paint := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#2a211a").lerp(Color("#141010"), v)
	var tails := tail_chain([Vector3(0, 0.58, 0.44), Vector3(0, 0.52, 0.49), Vector3(0, 0.44, 0.5), Vector3(0, 0.38, 0.49)], [0.022, 0.016, 0.012, 0.025], tail_paint, [[0, 1], [1, 3]], {"sides": 6, "lump": 0.25})
	# A mantle of moss over its back with mushrooms and a fern growing from it, and old
	# glowing runes spiralling on its flanks.
	var mm := Sculpt.new(); var mmp := mm.add_painter(moss)
	for k in range(8):
		var z := -0.1 + k * 0.065
		var at := torso_point(T, z, (0.25 if k % 2 == 0 else -0.25) + Sculpt.noise(Vector3(k, 1, 0)) * 0.1, -0.02)
		mm.blob(at, Vector3(0.09, 0.04, 0.08), mmp, {"lat": 5, "lon": 8, "lump": 0.6})
	var drape: Array = []
	for k in range(6):
		var z := -0.08 + k * 0.08
		for side: float in [-1.0, 1.0]: drape.append(torso_point(T, z, side * 0.85, -0.01))
	hanging(mm, mm.add_painter(func (p, n, v, w): return Color("#4c6a2a").lerp(Color("#7a9a44"), v)), drape, 0.11, 0.013, Vector3.ZERO)
	var capp := mm.add_painter(cap); var stem := mm.add_painter(func (p, n, v, w): return GILL)
	for m in [[0.18, 0.3, 0.09], [0.23, 0.5, 0.06], [0.12, -0.3, 0.07]]:
		var base := torso_point(T, float(m[0]), float(m[1]), -0.01)
		var size: float = m[2]
		var top := base + Vector3(0, 0.02 + size * 0.4, 0)
		mm.tube([base, top], [size * 0.13, size * 0.1], stem, {"sides": 6})
		mushroom_cap(mm, capp, top, size, Basis(Vector3.FORWARD, float(m[1]) * 0.6))
	part(root, "MossMantle", mm)
	var fronds: Array = [fern(root, "BackFern", torso_point(T, 0.25, -0.3, -0.02), Vector3(-0.4, 1.0, 0.3), 0.22, Vector3(-1, 0, 0), 7), fern(root, "BackFernSmall", torso_point(T, 0.0, 0.1, -0.02), Vector3(0.3, 1.0, 0.4), 0.15, Vector3(1, 0, 0), 6)]
	var rs := Sculpt.new(); var rp := rs.add_painter(func (p, n, v, w): return Color("#7cf08a"))
	for side: float in [-1.0, 1.0]:
		for spiral in [[-0.14, 1.0], [0.16, -1.0]]:
			var cz: float = spiral[0]; var turn: float = spiral[1]
			var pts: Array = []; var radii: Array = []
			for k in range(16):
				var a := k * 0.6 * turn
				var r := 0.01 + k * 0.0045
				var z := cz + r * cos(a)
				var th := 1.75 - r * sin(a) / 0.24
				pts.append(torso_point(T, z, th * side, 0.005)); radii.append(0.0055)
			rs.tube(pts, radii, rp, {"sides": 4, "per": 1})
	part(root, "NaturalRunes", rs, glow_mat(Color("#8cff9a"), 1.4))
	return wild_finish("Mossbrow Boar", {"head": head, "legs": legs, "knees": knees, "ears": ears, "tails": tails, "features": {"moss_brow": brow, "fronds": fronds}})

# ------------------------------------------------------------------ songbird

## European robin: a round little bird, olive-brown above with a soft grey border round an
## orange-red face and breast, white belly, a fine dark bill and big black eyes. The Dawnbell's
## breast glows faintly as it sings.
const ROBIN_BROWN := Color("#7a6646")
const ROBIN_ORANGE := Color("#e2652a")


static func robin_body(p: Vector3, n: Vector3, _v: float, _w: float) -> Color:
	var c := ROBIN_BROWN.lerp(Color("#5c4c34"), clampf(n.y * 0.5 + Sculpt.fbm(p * 30.0) * 0.4, 0.0, 1.0))
	var front := smoothstep(0.0, -0.5, n.z) * smoothstep(0.1, -0.06, p.z)
	var belly := smoothstep(-0.2, -0.7, n.y) * smoothstep(-0.07, 0.0, p.z)
	c = c.lerp(Color("#a4a8a4"), smoothstep(0.05, -0.25, n.z) * smoothstep(0.1, -0.02, p.z) * smoothstep(-0.3, 0.2, n.y) * 0.7)
	c = c.lerp(ROBIN_ORANGE, front * smoothstep(0.12, 0.08, p.y + absf(p.x) * 0.3))
	return c.lerp(Color("#eeeae2"), belly)


func _songbird() -> Node3D:
	var body := Sculpt.new(); var bp := body.add_painter(Callable(self, "robin_body"))
	body.tube([Vector3(0, 0.005, 0.13), Vector3(0, 0.0, 0.05), Vector3(0, 0.0, -0.03), Vector3(0, 0.03, -0.08)], [0.03, 0.068, 0.078, 0.06], bp, {"sides": 12, "per": 3, "flat": 0.9})
	part(root, "Body", body)
	# The glowing breast, on its own mesh so it can swell as the bird sings.
	var throat := joint(root, "DawnbellThroat", Vector3(0, 0.01, -0.07))
	var ts := Sculpt.new(); var tp := ts.add_painter(func (p, n, v, w): return ROBIN_ORANGE.lightened(clampf(n.y, 0.0, 1.0) * 0.15).darkened(Sculpt.fbm(p * 40.0) * 0.15))
	ts.blob(Vector3(0, 0.01, -0.07), Vector3(0.058, 0.062, 0.045), tp, {"lat": 7, "lon": 10})
	var breast := StandardMaterial3D.new(); breast.vertex_color_use_as_albedo = true; breast.roughness = 0.9
	breast.emission_enabled = true; breast.emission = Color("#ff7a30"); breast.emission_energy_multiplier = 0.7
	part(throat, "Breast", ts, breast)

	var head := joint(root, "Head", Vector3(0, 0.07, -0.1))
	var hs := Sculpt.new(); var hp := hs.add_painter(Callable(self, "robin_body"))
	var bill := hs.add_painter(func (p, n, v, w): return Color("#2a221c").lightened(clampf(n.y, 0.0, 1.0) * 0.2))
	hs.blob(Vector3(0, 0.085, -0.11), Vector3(0.045, 0.045, 0.05), hp, {"lat": 7, "lon": 10})
	hs.tube([Vector3(0, 0.08, -0.155), Vector3(0, 0.077, -0.19)], [0.009, 0.002], bill, {"sides": 6, "per": 2, "cap1": false, "flat": 0.8})
	part(head, "Head", hs)
	eyes(head, [Vector3(0.033, 0.093, -0.13), Vector3(-0.033, 0.093, -0.13)], 0.0095, Color("#100c0a"), false, Vector3(1, 0, -0.5))

	var wings: Array = []
	var flight := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#5c4c38").lerp(Color("#2e261e"), smoothstep(0.55, 1.0, v)).lerp(Color("#8a7656"), smoothstep(0.1, 0.0, absf(w)) * 0.0)
	var covert := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return ROBIN_BROWN.darkened(0.1).lerp(Color("#e0b450"), smoothstep(0.7, 0.95, v) * 0.6)
	var arm := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return ROBIN_BROWN.darkened(0.15)
	for side: float in [-1.0, 1.0]:
		var sh := Vector3(0.05 * side, 0.03, -0.04)
		var w := joint(root, "LeftWing" if side < 0 else "RightWing", sh)
		var s := Sculpt.new(); var fp := s.add_painter(flight); var cp := s.add_painter(covert)
		var wrist := sh + Vector3(0.16 * side, 0.01, 0.0)
		var hand := sh + Vector3(0.22 * side, 0.0, 0.02)
		s.tube([sh, sh + Vector3(0.08 * side, 0.012, 0.025), wrist, hand], [0.014, 0.012, 0.009, 0.006], s.add_painter(arm), {"sides": 6, "per": 2, "flat": 0.5, "side": Vector3.UP})
		for k in range(7):
			var t := float(k) / 6.0
			feather(s, fp, wrist.lerp(hand, t), Vector3(side * (1.0 - t * 0.6), 0, 0.2 + t * 0.9), 0.14 - absf(t - 0.3) * 0.04, 0.022, Vector3.UP, -0.03)
		for k in range(6):
			var t := float(k) / 5.0
			feather(s, fp, sh.lerp(wrist, 0.15 + t * 0.85), Vector3(side * 0.1, 0, 1.0), 0.1, 0.026, Vector3.UP, -0.03)
		for k in range(7):
			var t := float(k) / 6.0
			feather(s, cp, sh.lerp(hand, 0.05 + t * 0.85) + Vector3(0, 0.006, -0.005), Vector3(side * (0.2 + t * 0.3), 0, 1.0), 0.06, 0.026, Vector3.UP, -0.02)
		part(w, "Wing", s, feather_mat)
		wings.append(w)
	var tail := joint(root, "Tail", Vector3(0, 0.005, 0.12))
	var tl := Sculpt.new(); var tf := tl.add_painter(func (p, n, v, w): return Color("#6a563c").lerp(Color("#4a3c2a"), v))
	for k in range(8):
		var t := (k - 3.5) / 3.5
		feather(tl, tf, Vector3(t * 0.012, 0.005, 0.11), Vector3(t * 0.22, 0.05, 1.0), 0.13 - absf(t) * 0.015, 0.026, Vector3.UP, 0.02)
	part(tail, "Tail", tl, feather_mat)
	# A sleek crest of fine plumes lying back along the crown, and two long, fine tail
	# streamers ending in golden "rackets" like a motmot's, which glint as it flies.
	var plume := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#d9582a").lerp(Color("#ffcf6a"), v * v)
	var gold := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color("#d8a432").lerp(Color("#fff0b0"), clampf(n.y, 0.0, 1.0) * 0.7)
	var cs := Sculpt.new(); var cpp := cs.add_painter(plume)
	for k in range(3):
		var sx := (k - 1) * 0.008
		var length := 0.06 - absf(sx) * 2.0
		var base := Vector3(sx, 0.126, -0.125)
		cs.tube([base, base + Vector3(sx * 0.5, 0.012, 0.03), base + Vector3(sx, 0.016, length * 0.75), base + Vector3(sx * 1.3, 0.014, length)], [0.006, 0.0055, 0.004, 0.001], cpp, {"sides": 4, "per": 2, "flat": 0.4, "side": Vector3.UP, "cap1": false})
	part(head, "Crest", cs, feather_mat)
	var ss := Sculpt.new(); var spp := ss.add_painter(plume); var sg := ss.add_painter(gold)
	for side: float in [-1.0, 1.0]:
		var base := Vector3(0.005 * side, 0.008, 0.12)
		var mid := base + Vector3(0.025 * side, -0.01, 0.15)
		var end := base + Vector3(0.05 * side, -0.035, 0.27)
		ss.tube([base, mid, end], [0.0035, 0.0028, 0.0018], spp, {"sides": 4, "per": 3})
		var vane := end + Vector3(0.004 * side, -0.004, 0.028)
		ss.blob(vane, Vector3(0.017, 0.003, 0.03), sg, {"lat": 4, "lon": 8, "basis": Basis(Vector3.UP, 0.15 * side)})
	part(tail, "Streamers", ss, gloss)
	return wild_finish("Dawnbell Songbird", {"head": head, "wings": wings, "tails": [tail], "features": {"glowing_throat": throat}})


# ------------------------------------------------------------------ moth

## A tailed silk moth (after the luna and the moon moths): fat furry body, broad feathery
## antennae, hooked forewings and hindwings drawn out into long trailing tails, each wing
## with a clear-centred eyespot and a scatter of pale "star" scales. The game tints the wings
## to suit each region, so the pattern is painted in pale creams.
static func moth_wing(p: Vector3, xy: Vector2, t: float, eye_at: Vector2, eye_r: float, u := 1.0) -> Color:
	var c := Color("#efeadc").lerp(Color("#d8d2c4"), clampf(Sculpt.fbm(p * 9.0) * 0.6, 0.0, 1.0))
	# Fur-dark base near the body, a dark leading edge and a fine line inside the margin.
	c = c.lerp(Color("#6a625a"), smoothstep(0.28, 0.05, t) * 0.55)
	c = c.lerp(Color("#8a8076"), smoothstep(0.02, 0.0, absf(t - 0.8 - 0.025 * sin(xy.y * 60.0))) * 0.7)
	c = c.lerp(Color("#fbf6ea"), smoothstep(0.9, 0.98, t) * 0.6)
	# The dark leading edge of the forewing.
	c = c.lerp(Color("#4e4640"), smoothstep(0.09, 0.03, u) * smoothstep(0.1, 0.25, t))
	var d := (xy - eye_at).length() / eye_r
	if d < 1.25:
		c = c.lerp(Color("#3a3430"), smoothstep(1.25, 1.0, d) * smoothstep(0.6, 0.75, d))
		c = c.lerp(Color("#c7a24a"), smoothstep(0.75, 0.6, d) * smoothstep(0.3, 0.42, d))
		c = c.lerp(Color("#ffffff"), smoothstep(0.42, 0.25, d))
	# Star scales: tiny bright flecks scattered over the wing.
	var star := smoothstep(0.8, 0.88, Sculpt.noise(p * 40.0)) * smoothstep(0.2, 0.35, t)
	return c.lerp(Color.WHITE, star * 0.9)


## A point lying on top of a moth wing sheet, at fraction u across the fan and t out from the root.
static func wing_point(origin: Vector3, side: float, a0: float, a1: float, rf: Callable, length: float, uv: Vector2, lift := 0.0045) -> Vector3:
	var a := lerpf(a0, a1, uv.x)
	var R: float = float(rf.call(uv.x)) * length
	return origin + Vector3(cos(a) * side, 0, sin(a)) * R * uv.y + Vector3(0, 0.02 * uv.y * uv.y - 0.01 * sin(PI * uv.x) * uv.y + lift, 0)


## An eyespot laid on the wing: a clear white centre, a gold ring and a dark rim.
func eyespot(s: Sculpt, at: Vector3, r: float) -> void:
	var paint := func (p: Vector3, _n: Vector3, _v: float, _w: float) -> Color:
		var d := Vector2(p.x - at.x, p.z - at.z).length() / r
		var c := Color("#8a7e70").lerp(Color("#3a3028"), smoothstep(0.95, 0.85, d))
		c = c.lerp(Color("#d8b050"), smoothstep(0.62, 0.55, d))
		return c.lerp(Color.WHITE, smoothstep(0.34, 0.27, d))
	s.blob(at, Vector3(r, 0.0025, r), s.add_painter(paint), {"lat": 8, "lon": 12})


func moth_sheet(s: Sculpt, painter: int, root_at: Vector3, side: float, a0: float, a1: float, rf: Callable, length: float, na := 18, nr := 7) -> void:
	for layer in [0, 1]:
		var base := s._v.size()
		for i in range(na + 1):
			var u := float(i) / na
			var a := lerpf(a0, a1, u)
			var R: float = float(rf.call(u)) * length
			var d := Vector3(cos(a) * side, 0, sin(a))
			for j in range(nr + 1):
				var t := float(j) / nr
				var q := root_at + d * R * t + Vector3(0, 0.02 * t * t + (0.002 if layer == 0 else -0.002) - 0.01 * sin(PI * u) * t, 0)
				s._v.append(q); s._along.append(t); s._ridge.append(u); s._painter.append(painter)
		var up: bool = (side > 0) != (layer == 1)
		for i in range(na):
			for j in range(nr):
				var a := base + i * (nr + 1) + j
				var b := a + nr + 1
				if up: s._i.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
				else: s._i.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))


func _moth_wild() -> Node3D:
	var furry := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		return Color("#ece6d8").lerp(Color("#b8aea0"), clampf(Sculpt.fbm(p * 40.0) * 0.8, 0.0, 1.0)).lerp(Color("#7a6a70"), smoothstep(0.02, 0.06, p.z) * smoothstep(0.75, 0.9, fposmod(p.z * 40.0, 1.0)) * 0.6)
	var body := Sculpt.new(); var bp := body.add_painter(furry)
	body.blob(Vector3(0, 0.0, -0.05), Vector3(0.04, 0.04, 0.055), bp, {"lat": 7, "lon": 10, "lump": 0.25})
	body.tube([Vector3(0, -0.005, -0.005), Vector3(0, -0.012, 0.06), Vector3(0, -0.02, 0.13), Vector3(0, -0.025, 0.17)], [0.035, 0.034, 0.024, 0.01], bp, {"sides": 9, "per": 2, "lump": 0.1})
	# Three pairs of fine legs folded under the body.
	var lp := body.add_painter(func (p, n, v, w): return Color("#8a7e76"))
	for side: float in [-1.0, 1.0]:
		for k in range(3):
			var at := Vector3(0.02 * side, -0.03, -0.075 + k * 0.03)
			body.tube([at, at + Vector3(0.03 * side, -0.02, -0.01 + k * 0.01), at + Vector3(0.04 * side, -0.04, 0.02 + k * 0.01)], [0.005, 0.004, 0.002], lp, {"sides": 4, "per": 1})
	part(root, "Body", body)
	var head := joint(root, "Head", Vector3(0, 0.005, -0.1))
	var hs := Sculpt.new(); var hp := hs.add_painter(furry)
	hs.blob(Vector3(0, 0.0, -0.11), Vector3(0.026, 0.024, 0.022), hp, {"lat": 6, "lon": 8, "lump": 0.2})
	# Broad, comb-like antennae.
	var antenna_tips: Array = []
	var an := hs.add_painter(func (p, n, v, w): return Color("#a89a6a").lerp(Color("#6a5a3a"), v))
	for side: float in [-1.0, 1.0]:
		var a0 := Vector3(0.01 * side, 0.015, -0.125)
		var a1 := a0 + Vector3(0.04 * side, 0.03, -0.05)
		var a2 := a0 + Vector3(0.07 * side, 0.035, -0.08)
		hs.tube([a0, a1, a2], [0.003, 0.0025, 0.0012], an, {"sides": 4, "per": 2})
		antenna_tips.append(a2)
		for k in range(7):
			var t := 0.15 + k * 0.12
			var at: Vector3 = a0.lerp(a1, minf(t * 1.6, 1.0)) if t < 0.62 else a1.lerp(a2, (t - 0.62) / 0.38)
			var len := 0.016 * sin(PI * clampf(t, 0.0, 1.0)) + 0.004
			for f: float in [-1.0, 1.0]:
				hs.tube([at, at + Vector3(0.002 * side, 0.002, 0.0) + Vector3(-f * 0.3 * side, 0, f).normalized() * len], [0.0012, 0.0005], an, {"sides": 3, "per": 1, "cap0": false, "cap1": false})
	part(head, "Head", hs)
	var star_mat := glow_mat(Color("#fff4c8"), 2.4)
	var ts := Sculpt.new(); var tp := ts.add_painter(func (p, n, v, w): return Color.WHITE)
	for a: Vector3 in antenna_tips: ts.blob(a, Vector3.ONE * 0.006, tp, {"lat": 3, "lon": 5})
	part(head, "AntennaStars", ts, star_mat)
	eyes(head, [Vector3(0.02, -0.002, -0.122), Vector3(-0.02, -0.002, -0.122)], 0.009, Color("#1a1412"), false, Vector3(1, 0, -0.5))

	var wings: Array = []; var meshes: Array = []
	for side: float in [-1.0, 1.0]:
		var sh := Vector3(0.03 * side, 0.01, -0.06)
		var w := joint(root, "ConstellationWingLeft" if side < 0 else "ConstellationWingRight", sh)
		# Forewing: hooked at the tip, the outer edge falling back to the hind corner.
		var fs := Sculpt.new()
		var fore_eye := Vector2(0.16, 0.08)
		var fp := fs.add_painter(func (p, n, v, w2): return moth_wing(p, Vector2((p.x - sh.x) * side, p.z - sh.z), v, Vector2(9, 9), 0.001, w2))
		var fore_rf := func (u: float) -> float: return 1.0 + 0.1 * smoothstep(0.05, 0.2, u) * smoothstep(0.38, 0.2, u) - 0.4 * smoothstep(0.3, 1.0, u)
		moth_sheet(fs, fp, sh, side, -0.3, 1.2, fore_rf, 0.3, 20, 8)
		eyespot(fs, wing_point(sh, side, -0.3, 1.2, fore_rf, 0.3, Vector2(0.42, 0.6), 0.0025), 0.034)
		var fm := part(w, "ForewingMembrane", fs)
		# Hindwing: rounded, drawn out into a long trailing tail.
		var hs2 := Sculpt.new()
		var hind_root := sh + Vector3(0, -0.004, 0.025)
		var hp2 := hs2.add_painter(func (p, n, v, w2): return moth_wing(p, Vector2((p.x - hind_root.x) * side, p.z - hind_root.z), v, Vector2(9, 9), 0.001))
		var hind_rf := func (u: float) -> float: return 0.72 + 0.28 * sin(PI * clampf(u * 1.3, 0.0, 1.0)) + 1.0 * smoothstep(0.7, 0.86, u) * smoothstep(1.0, 0.88, u)
		moth_sheet(hs2, hp2, hind_root, side, 0.2, 1.45, hind_rf, 0.26, 22, 7)
		eyespot(hs2, wing_point(hind_root, side, 0.2, 1.45, hind_rf, 0.26, Vector2(0.33, 0.62), 0.0025), 0.036)
		var hm := part(w, "HindwingMembrane", hs2)
		# Constellations: bright stars joined by faint lines, lying on the top of each wing.
		var cs := Sculpt.new(); var star := cs.add_painter(func (p, n, v, w2): return Color.WHITE)
		var line := cs.add_painter(func (p, n, v, w2): return Color(0.75, 0.72, 0.6))
		for group in [[sh, -0.3, 1.2, fore_rf, 0.3, [Vector2(0.12, 0.5), Vector2(0.2, 0.75), Vector2(0.38, 0.92), Vector2(0.62, 0.86), Vector2(0.78, 0.62)]],
				[hind_root, 0.2, 1.45, hind_rf, 0.26, [Vector2(0.6, 0.5), Vector2(0.72, 0.62), Vector2(0.79, 0.85), Vector2(0.8, 0.98)]]]:
			var stars: Array = []
			var origin: Vector3 = group[0]; var rf: Callable = group[3]
			for uv: Vector2 in group[5]:
				var a := lerpf(float(group[1]), float(group[2]), uv.x)
				var R: float = float(rf.call(uv.x)) * float(group[4])
				var q: Vector3 = origin + Vector3(cos(a) * side, 0, sin(a)) * R * uv.y + Vector3(0, 0.02 * uv.y * uv.y - 0.01 * sin(PI * uv.x) * uv.y + 0.0045, 0)
				stars.append(q)
				cs.blob(q, Vector3(0.012, 0.004, 0.012), star, {"lat": 3, "lon": 6})
			for k in range(stars.size() - 1):
				cs.tube([stars[k], stars[k + 1]], [0.0025, 0.0025], line, {"sides": 3, "per": 1, "cap0": false, "cap1": false})
		part(w, "Constellation", cs, star_mat)
		wings.append(w); meshes.append(fm); meshes.append(hm)
	return wild_finish("Starwing Moth", {"head": head, "wings": wings, "wing_meshes": meshes, "features": {"left_constellation": wings[0], "right_constellation": wings[1]}})
