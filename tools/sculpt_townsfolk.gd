extends RefCounted
## The townsfolk cast: bodies for each race and sex, faces, and role outfits, built on the
## resident rig with tools/townsfolk_kit.gd. Hair, beards and hats are separate rigid pieces
## (see build_piece) so a few baked bodies can be combined into many people.
##
## Proportions follow real people with a light storybook touch: humans about seven heads
## tall; elves taller and slighter with long ears; dwarves short (about 1.3 m) and broad,
## with big hands and noses; orcs big (about 2.1 m) and heavy-jawed with tusks; smallfolk
## about 1.05 m, with proportionally larger heads, curly hair and big bare feet.

const Kit = preload("res://tools/townsfolk_kit.gd")
const Sculpt = preload("res://tools/creature_sculpt.gd")
enum { SKIN, HAIR, CLOTH_A, CLOTH_B, CLOTH_C, TRIM, LEATHER, METAL }

const RACES := {
	"human": {"legs": 1.0, "torso": 1.0, "arms": 1.0, "shoulders": 1.0, "hips": 1.0, "neck": 1.0, "width": 1.0, "head": 1.0, "hands": 1.0, "feet": 1.0},
	"elf": {"legs": 1.08, "torso": 1.04, "arms": 1.06, "shoulders": 0.96, "hips": 0.94, "neck": 1.1, "width": 0.86, "head": 0.96, "hands": 1.05, "feet": 1.0},
	"dwarf": {"legs": 0.6, "torso": 0.9, "arms": 0.8, "shoulders": 1.12, "hips": 1.18, "neck": 0.7, "width": 1.32, "head": 1.06, "hands": 1.25, "feet": 1.15},
	"orc": {"legs": 1.06, "torso": 1.14, "arms": 1.14, "shoulders": 1.25, "hips": 1.15, "neck": 0.85, "width": 1.42, "head": 1.12, "hands": 1.3, "feet": 1.2},
	"smallfolk": {"legs": 0.5, "torso": 0.62, "arms": 0.62, "shoulders": 0.7, "hips": 0.85, "neck": 0.6, "width": 0.8, "head": 0.9, "hands": 0.75, "feet": 1.25},
}

## How much creases and tucked-in places darken (baked into the vertex colours).
const OCCLUSION := 0.6

var k: Kit
var race := "human"
var female := false
var R: Dictionary = {}
## Widths and head size for this person.
var W := 1.0
var HS := 1.0
var eye_color := Color("#4a3322")
## Radius of the top of the arm as last built (shoulder plates sit on it).
var arm_r := 0.066
## The torso's sections as built: [height, centre depth, Vector3(half width, back, front)].
var torso_rows: Array = []
var shade := Color(1, 1, 1)


# --- Painters ------------------------------------------------------------------------

## A plain palette slot with a faint, soft shading wobble so cloth does not look flat.
func slot(which: int, tone := 1.0) -> int:
	var f := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color(tone, tone, tone) * (0.94 + 0.06 * Sculpt.noise(p * 40.0))
	return k.paint(f, which)


func fixed(c: Color) -> int:
	return k.paint(c, -1)


## Cloth with a woven look: fine cross-hatching in the shade.
func cloth(which: int, tone := 1.0, weave := 1.0) -> int:
	var f := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var t := tone * (0.93 + 0.07 * Sculpt.noise(p * 25.0) - 0.03 * weave * (0.5 + 0.5 * Sculpt.noise(p * 140.0)))
		return Color(t, t, t)
	return k.paint(f, which)


## Skin with a touch of warmth on cheeks, nose and knuckles.
func skin() -> int:
	var f := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color(1, 1, 1) * (0.96 + 0.04 * Sculpt.noise(p * 30.0))
	return k.paint(f, SKIN)


# --- Body ---------------------------------------------------------------------------

func setup(spec: Dictionary) -> void:
	race = spec.get("race", "human"); female = spec.get("female", false)
	R = RACES[race].duplicate()
	if female:
		R.shoulders = float(R.shoulders) * 0.92
		R.hips = float(R.hips) * 1.06
	# People are seen up close in conversation, so their parts count as bigger than their size
	# when the kit chooses how many sides to give them.
	# Townsfolk set their own resolution part by part, so the kit's size-based trimming is off
	# while they are built (person() and piece() switch it back on).
	Sculpt.adaptive = false
	Sculpt.occlusion = OCCLUSION
	k = Kit.new()
	k.setup(female, R)
	W = float(R.width) * (0.9 if female else 1.0) * float(spec.get("bulk", 1.0))
	HS = float(R.head) * 1.12 * float(spec.get("head", 1.0))
	eye_color = spec.get("eyes", Color("#4a3322"))


## Torso from the crotch to the base of the neck. `paint` gives the clothing over it.
func torso(paint: int, extra := 0.0, chest := 1.0) -> void:
	var pel := k.p("Pelvis"); var s1 := k.p("Spine_01"); var s2 := k.p("Spine_02"); var s3 := k.p("Spine_03"); var nk := k.p("Neck_01")
	var crotch_y := k.p("Thigh_L").y - 0.07 * float(R.legs)
	var e := extra
	var rows: Array = []
	# [point, half width, front depth, back depth]
	if female:
		rows = [[Vector3(0, crotch_y, pel.z), 0.1, 0.06, 0.06], [Vector3(0, pel.y - 0.02, pel.z), 0.175, 0.085, 0.1], [Vector3(0, s1.y + 0.02, s1.z), 0.155, 0.075, 0.085],
			[Vector3(0, (s1.y + s2.y) * 0.5 + 0.03, s2.z), 0.125, 0.07, 0.075], [Vector3(0, s2.y + 0.04, s2.z), 0.135, 0.09, 0.08], [Vector3(0, (s2.y + s3.y) * 0.5 + 0.02, s3.z), 0.15, 0.115, 0.085],
			[Vector3(0, s3.y + 0.01, s3.z), 0.155, 0.09, 0.08], [Vector3(0, nk.y - 0.015, nk.z - 0.005), 0.135, 0.062, 0.065], [Vector3(0, nk.y + 0.01, nk.z), 0.085, 0.05, 0.055], [Vector3(0, nk.y + 0.03, nk.z), 0.05, 0.045, 0.045]]
	else:
		rows = [[Vector3(0, crotch_y, pel.z), 0.11, 0.065, 0.065], [Vector3(0, pel.y - 0.02, pel.z), 0.16, 0.09, 0.1], [Vector3(0, s1.y + 0.03, s1.z), 0.155, 0.09, 0.09],
			[Vector3(0, s2.y, s2.z), 0.16, 0.1, 0.09], [Vector3(0, (s2.y + s3.y) * 0.5, s3.z), 0.175, 0.105, 0.095],
			[Vector3(0, s3.y + 0.02, s3.z), 0.18, 0.095, 0.09], [Vector3(0, nk.y - 0.01, nk.z - 0.005), 0.155, 0.068, 0.075], [Vector3(0, nk.y + 0.015, nk.z), 0.095, 0.055, 0.06], [Vector3(0, nk.y + 0.035, nk.z), 0.055, 0.05, 0.05]]
	# Extra rows below the neck, where necklines run, so the edge of the cloth stays crisp.
	var ni := -1
	for i in rows.size():
		if absf((rows[i][0] as Vector3).y - (nk.y - (0.015 if female else 0.01))) < 0.001: ni = i
	if ni > 0:
		var a: Array = rows[ni - 1]; var b: Array = rows[ni]
		for f in [0.45, 0.72]:
			var y := lerpf((a[0] as Vector3).y, (b[0] as Vector3).y, f)
			if y < (a[0] as Vector3).y or y > (b[0] as Vector3).y: continue
			rows.insert(ni, [(a[0] as Vector3).lerp(b[0], f), lerpf(a[1], b[1], f), lerpf(a[2], b[2], f), lerpf(a[3], b[3], f)])
			ni += 1
	var pts: Array = []; var secs: Array = []
	for i in rows.size():
		var r: Array = rows[i]
		# A broad chest and shoulders (the Scrappers): widen from the ribs up, most at the shoulders.
		var c := lerpf(1.0, chest, clampf((float(i) - 2.0) / 3.0, 0.0, 1.0)) if i < rows.size() - 2 else lerpf(1.0, chest, 0.4)
		pts.append(r[0]); secs.append(Vector3(float(r[1]) * W * c + e, float(r[2]) * W * lerpf(1.0, c, 0.6) + e, float(r[3]) * W * lerpf(1.0, c, 0.6) + e))
	torso_rows = []
	for i in pts.size(): torso_rows.append([(pts[i] as Vector3).y, (pts[i] as Vector3).z, secs[i]])
	k.on("chain", ["Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.07)
	k.s.loft(pts, secs, paint, {"sides": 22, "per": 3, "up": Vector3.FORWARD, "shape": 2.15, "cap_len": 0.4})


## Neck: a short column into the head.
func neck(paint: int) -> void:
	var nk := k.p("Neck_01"); var hd := k.p("Head")
	k.on("chain", ["Neck_01", "Head"], 0.03)
	var r := 0.05 * W * (1.25 if race == "orc" else 1.0)
	k.s.tube([nk + Vector3(0, 0.012, -0.004), hd + Vector3(0, 0.03 * HS, 0.005)], [r * 0.97, r * 0.92], paint, {"sides": 10, "per": 1, "cap0": false})


## One arm from the shoulder to the wrist; sleeve painting decides cloth or skin.
func arm(side: float, paint: int, sleeve_r := 1.0) -> void:
	var sx := "L" if side > 0 else "R"
	var sh := k.p("Upperarm_" + sx); var el := k.p("Lowerarm_" + sx); var wr := k.p("Hand_" + sx)
	var muscle := W * (0.85 if female else 1.0)
	var cl := k.p("Clavicle_" + sx)
	arm_r = 0.058 * muscle * sleeve_r
	k.on("chain", ["Clavicle_" + sx, "Upperarm_" + sx, "Lowerarm_" + sx, "Hand_" + sx], 0.045)
	k.s.tube([cl.lerp(sh, 0.45) + Vector3(0, -0.012, 0), sh + Vector3(-side * 0.01, -0.004, 0), sh.lerp(el, 0.45), el, el.lerp(wr, 0.35), wr + Vector3(-side * 0.01, 0, 0)],
		[0.066 * muscle * sleeve_r] + 		[0.058 * muscle * sleeve_r, 0.05 * muscle * sleeve_r, 0.04 * muscle * sleeve_r, 0.042 * muscle * sleeve_r, 0.03 * muscle * sleeve_r], paint, {"sides": 10, "per": 4, "cap0": false, "cap1": false})


## How thick the arm is at `t` (0 shoulder .. 1 wrist), matching arm().
func arm_radius(t: float, sleeve_r := 1.0) -> float:
	var muscle := W * (0.85 if female else 1.0)
	var ts := [0.0, 0.225, 0.5, 0.675, 1.0]; var rs := [0.058, 0.05, 0.04, 0.042, 0.03]
	for i in range(ts.size() - 1):
		if t <= float(ts[i + 1]):
			return lerpf(rs[i], rs[i + 1], (t - float(ts[i])) / (float(ts[i + 1]) - float(ts[i]))) * muscle * sleeve_r
	return 0.03 * muscle * sleeve_r


## Hems where a sleeve ends: a turned band of cloth at the end of the coat sleeve and the shirt
## sleeve, so each edge is clean.
func _cuffs(side: float, o: Dictionary, sleeve_r: float) -> void:
	var sx := "L" if side > 0 else "R"
	var sh := k.p("Upperarm_" + sx); var el := k.p("Lowerarm_" + sx); var wr := k.p("Hand_" + sx)
	var coat: int = o.get("coat", -1)
	var ends: Array = []
	var coat_end: float = o.get("coat_sleeve", 0.0) if coat >= 0 and not o.get("bodice", false) else 0.0
	if coat >= 0 and o.get("quilted", false): coat_end = 0.0
	if coat_end > 0.0 and coat_end < 0.99: ends.append([coat_end, coat])
	var shirt_end: float = o.get("sleeve", 0.9)
	if shirt_end < 0.99 and not o.get("wide", false):
		ends.append([shirt_end, coat if (coat == CLOTH_A or (coat >= 0 and o.get("quilted", false))) else CLOTH_A])
	for e in ends:
		var t: float = e[0]
		var c: Vector3 = sh.lerp(wr, t)
		var axis := (wr - sh).normalized()
		k.on("chain", ["Upperarm_" + sx, "Lowerarm_" + sx, "Hand_" + sx], 0.045)
		var r := arm_radius(t, sleeve_r) + 0.004
		var a := axis.cross(Vector3.FORWARD).normalized(); var b := axis.cross(a).normalized()
		var ring: Array = []; var rr: Array = []
		for i in 13:
			var ang := TAU * i / 12.0
			ring.append(c - axis * 0.006 + (a * cos(ang) + b * sin(ang)) * r); rr.append(0.008)
		k.s.tube(ring, rr, slot(int(e[1]), 0.88), {"sides": 4, "per": 1, "flat": 0.5, "side": axis, "cap0": false, "cap1": false})


## Glove leather or cloth: a little darker at the knuckles and seams.
func glove_paint(which: int, tone := 1.0) -> int:
	var f := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var t := tone * (0.9 + 0.06 * Sculpt.noise(p * 60.0) - 0.08 * v)
		return Color(t, t, t)
	return k.paint(f, which)


## The cuff of a glove: a turned-back gauntlet round the wrist (from `from`, 0 shoulder ..
## 1 wrist), standing a little proud of the sleeve, with a stitched band at its top edge.
func _glove_cuff(side: float, which: int, from: float, sleeve_r := 1.0, tone := 1.0) -> void:
	var sx := "L" if side > 0 else "R"
	var sh := k.p("Upperarm_" + sx); var wr := k.p("Hand_" + sx)
	var axis := (wr - sh).normalized()
	k.on("chain", ["Lowerarm_" + sx, "Hand_" + sx], 0.03)
	var pts: Array = []; var rr: Array = []
	for i in 4:
		var t := lerpf(from, 1.0, i / 3.0)
		var flare := lerpf(1.0, 0.0, i / 3.0)
		pts.append(sh.lerp(wr, t)); rr.append(arm_radius(t, sleeve_r) + 0.006 + 0.012 * flare * flare)
	pts.append(wr + axis * 0.012); rr.append(arm_radius(1.0, sleeve_r) + 0.004)
	var shade := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var t := tone * (0.86 + 0.06 * Sculpt.noise(p * 50.0) - 0.12 * smoothstep(0.12, 0.0, v))
		return Color(t, t, t)
	k.s.tube(pts, rr, k.paint(shade, which), {"sides": 12, "per": 1, "cap0": false, "cap1": false})


## A hand: palm, a mitten of four fingers along the index bones, and a thumb.
func hand(side: float, paint: int, size := 1.0) -> void:
	var sx := "L" if side > 0 else "R"
	var wr := k.p("Hand_" + sx); var i1 := k.p("Index_01_" + sx); var i3 := k.p("Index_03_" + sx); var r1 := k.p("Ring_01_" + sx)
	var t1 := k.p("Thumb_01_" + sx); var t3 := k.p("Thumb_03_" + sx)
	var hk := float(R.hands) * size
	var mid := (i1 + r1) * 0.5
	var out := (i3 - i1).normalized()
	k.on("rigid", ["Hand_" + sx])
	k.s.loft([wr, wr.lerp(mid, 0.55), mid + out * 0.005], [Vector3(0.026, 0.014, 0.014) * hk, Vector3(0.036, 0.016, 0.016) * hk, Vector3(0.038, 0.013, 0.013) * hk], paint,
		{"sides": 8, "per": 1, "up": Vector3.UP, "shape": 2.4, "cap0": false})
	k.on("chain", ["Index_01_" + sx, "Index_02_" + sx, "Index_03_" + sx], 0.015)
	var tip := i3 + out * 0.025 * hk
	k.s.loft([mid, mid + (tip - mid) * 0.5 + Vector3(0, -0.006, 0), tip], [Vector3(0.036, 0.012, 0.012) * hk, Vector3(0.033, 0.011, 0.011) * hk, Vector3(0.027, 0.009, 0.009) * hk], paint,
		{"sides": 8, "per": 1, "up": Vector3.UP, "shape": 2.6, "cap_len": 0.7})
	k.on("chain", ["Thumb_01_" + sx, "Thumb_02_" + sx, "Thumb_03_" + sx], 0.012)
	k.s.tube([wr.lerp(t1, 0.6), t1, t3 + (t3 - t1).normalized() * 0.012 * hk], [0.014 * hk, 0.012 * hk, 0.009 * hk], paint, {"sides": 6, "per": 1})


## One leg from hip to ankle.
func leg(side: float, paint: int, fat := 1.0) -> void:
	var sx := "L" if side > 0 else "R"
	var hip := k.p("Thigh_" + sx); var kn := k.p("Calf_" + sx); var an := k.p("Foot_" + sx)
	var t := W * fat * (1.06 if female else 1.0)
	k.on("chain", ["Thigh_" + sx, "Calf_" + sx, "Foot_" + sx], 0.05)
	k.s.tube([hip + Vector3(-side * 0.012, 0.05, 0), hip.lerp(kn, 0.4), kn, kn.lerp(an, 0.3), an + Vector3(0, 0.02, 0)],
		[0.09 * t, 0.078 * t, 0.055 * t, 0.058 * t, 0.04 * t], paint, {"sides": 10, "per": 2, "cap0": false})


## A shoe or boot: `top` is how far up the shin it reaches (0 = shoe, 1 = to the knee).
func boot(side: float, paint: int, top := 0.4, bare := false) -> void:
	var sx := "L" if side > 0 else "R"
	var kn := k.p("Calf_" + sx); var an := k.p("Foot_" + sx); var ball := k.p("Ball_" + sx)
	var fk := float(R.feet) * W
	var fwd := Vector3(ball.x - an.x, 0, ball.z - an.z).normalized()
	var toe := Vector3(ball.x, 0.025, ball.z) + fwd * 0.06 * float(R.feet)
	var heel := Vector3(an.x, 0.045, an.z) - fwd * 0.045
	k.on("chain", ["Foot_" + sx, "Ball_" + sx], 0.03)
	k.s.loft([heel, Vector3(an.x, 0.05, an.z) + fwd * 0.03, Vector3(ball.x, 0.035, ball.z), toe],
		[Vector3(0.042, 0.045, 0.035) * fk, Vector3(0.048, 0.055, 0.03) * fk, Vector3(0.05, 0.035, 0.02) * fk, Vector3(0.036, 0.022, 0.016) * fk], paint,
		{"sides": 10, "per": 2, "up": Vector3.UP, "shape": 2.3})
	if not bare:
		# A darker sole and heel under the shoe.
		var sole := fixed(Color(0.2, 0.15, 0.12))
		k.s.loft([heel + Vector3(0, -0.032, -0.004), Vector3(an.x, 0.012, an.z), Vector3(ball.x, 0.011, ball.z), toe + Vector3(0, -0.013, 0.006)],
			[Vector3(0.044, 0.012, 0.012) * fk, Vector3(0.05, 0.012, 0.012) * fk, Vector3(0.052, 0.011, 0.011) * fk, Vector3(0.038, 0.01, 0.01) * fk], sole,
			{"sides": 8, "per": 1, "up": Vector3.UP, "shape": 3.0, "cap_len": 0.4})
	if top > 0.0 and not bare:
		k.on("chain", ["Calf_" + sx, "Foot_" + sx], 0.04)
		var up := an.lerp(kn, top)
		k.s.tube([an + Vector3(0, -0.01, 0.0), an.lerp(up, 0.5), up], [0.052 * W * 1.05, 0.06 * W * 1.05, 0.066 * W * 1.05], paint, {"sides": 10, "per": 1, "cap1": false})


# --- Head ---------------------------------------------------------------------------

## Point in head space: x right, y up from the head bone, z forward.
func hp(x: float, y: float, z: float) -> Vector3:
	return k.p("Head") + Vector3(x, y, z) * HS


func head(skin_paint: int, lips_tone := Color(0.93, 0.76, 0.72)) -> void:
	k.on("rigid", ["Head"])
	var sk := skin_paint
	var jaw := 1.0; var brow := 0.0; var nose := 1.0; var chin := 1.0; var cheek := 1.0; var face_long := 1.0
	match race:
		"orc": jaw = 1.3; brow = 0.008; nose = 1.25; chin = 1.2; face_long = 1.04
		"dwarf": jaw = 1.1; nose = 1.5; brow = 0.004
		"elf": jaw = 0.86; nose = 0.92; cheek = 1.04; chin = 0.85; face_long = 1.06
		"smallfolk": jaw = 0.9; cheek = 1.1; chin = 0.85; face_long = 0.9
	if female: jaw *= 0.9; brow *= 0.3; chin *= 0.88; nose *= 0.9
	var v := func (x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * HS
	# The cranium, then the face lofted up from the chin: each section is half width, how far
	# the face comes forward of the head's centre line, and how far back the jaw goes.
	k.s.blob(hp(0, 0.125, -0.005), v.call(0.09, 0.1, 0.102), sk, {"lat": 12, "lon": 20})
	var ys := [-0.004, 0.02, 0.045, 0.075, 0.105, 0.135, 0.16]
	var secs := [Vector3(0.036 * chin, 0.064, 0.03), Vector3(0.058 * jaw, 0.072, 0.05), Vector3(0.07 * jaw, 0.076, 0.065),
		Vector3(0.078 * cheek, 0.074, 0.075), Vector3(0.085, 0.062, 0.08), Vector3(0.086, 0.073, 0.085), Vector3(0.07, 0.055, 0.07)]
	var pts: Array = []; var ss: Array = []
	for i in ys.size():
		pts.append(hp(0, float(ys[i]) * face_long + (1.0 - face_long) * 0.1, 0.022)); ss.append((secs[i] as Vector3) * HS)
	k.s.loft(pts, ss, sk, {"sides": 16, "per": 2, "up": Vector3.FORWARD, "shape": 2.25, "cap_len": 0.5})
	if brow > 0.0:
		k.s.tube([hp(-0.05, 0.128, 0.088), hp(0, 0.132, 0.1), hp(0.05, 0.128, 0.088)], [0.012 + brow, 0.013 + brow, 0.012 + brow], sk, {"sides": 8, "per": 2})
	# Nose: bridge to a rounded tip and two nostril wings.
	k.s.tube([hp(0, 0.114, 0.093), hp(0, 0.09, 0.103 + 0.004 * nose), hp(0, 0.074, 0.111 + 0.007 * nose)], [0.0075 * nose * HS, 0.009 * nose * HS, 0.0115 * nose * HS], sk, {"sides": 10, "per": 2})
	k.s.blob(hp(0, 0.07, 0.102 + 0.004 * nose), v.call(0.017, 0.009, 0.011) * nose, sk, {"lat": 5, "lon": 10})
	# Mouth: soft lips a touch rosier than the skin, a dark line between.
	var lip := k.paint(lips_tone, SKIN)
	k.s.tube([hp(-0.019, 0.047, 0.094), hp(0, 0.049, 0.099), hp(0.019, 0.047, 0.094)], [0.0025 * HS, 0.0038 * HS, 0.0025 * HS], lip, {"sides": 6, "per": 2})
	k.s.tube([hp(-0.016, 0.043, 0.093), hp(0, 0.04, 0.098), hp(0.016, 0.043, 0.093)], [0.0025 * HS, 0.0045 * HS, 0.0025 * HS], lip, {"sides": 6, "per": 2})
	# Ears.
	for side in [-1.0, 1.0]:
		if race == "elf":
			k.s.tube([hp(side * 0.083, 0.088, 0.0), hp(side * 0.1, 0.125, -0.02), hp(side * 0.13, 0.185, -0.05)], [0.016 * HS, 0.012 * HS, 0.002], sk, {"sides": 6, "per": 2, "flat": 0.45, "side": Vector3(0, 0, 1)})
		elif race == "orc":
			k.s.tube([hp(side * 0.085, 0.092, -0.005), hp(side * 0.106, 0.112, -0.02), hp(side * 0.122, 0.132, -0.03)], [0.018 * HS, 0.013 * HS, 0.002], sk, {"sides": 6, "per": 2, "flat": 0.45, "side": Vector3(0, 0, 1)})
		else:
			var big := 1.15 if race == "smallfolk" else 1.0
			k.s.blob(hp(side * 0.088, 0.095, 0.0), v.call(0.012, 0.03, 0.021) * big, sk, {"lat": 5, "lon": 8})
	# Eyes: a white with iris, pupil and a glint, under an upper lid.
	var white := fixed(Color(0.93, 0.91, 0.87))
	var iris := fixed(eye_color)
	var pupil := fixed(Color(0.04, 0.035, 0.03))
	var shine := fixed(Color(1, 1, 1))
	var er := 0.0158 * (1.1 if race in ["elf", "smallfolk"] else 1.0)
	for side in [-1.0, 1.0]:
		var c := hp(side * 0.033, 0.104, 0.084)
		k.s.blob(c, v.call(er, er, er), white, {"lat": 6, "lon": 10})
		k.s.blob(c + v.call(0, 0, er * 0.83), v.call(er * 0.6, er * 0.6, er * 0.22), iris, {"lat": 4, "lon": 10})
		k.s.blob(c + v.call(0, 0, er * 0.95), v.call(er * 0.3, er * 0.32, er * 0.1), pupil, {"lat": 3, "lon": 8})
		k.s.blob(c + v.call(side * -0.004, 0.004, er * 1.02), v.call(er * 0.12, er * 0.12, er * 0.05), shine, {"lat": 2, "lon": 4})
		# Upper lid over the top quarter of the eye, with a dark lash line along its edge.
		var tilt := Basis(Vector3.FORWARD, side * -0.1 if race != "elf" else side * 0.16)
		k.s.blob(c + v.call(0, er * 0.8, er * 0.02), v.call(er * 1.16, er * 0.45, er * 1.1), sk, {"lat": 5, "lon": 12, "basis": tilt})
		var lash := fixed(Color(0.12, 0.08, 0.06))
		var lw := 0.0026 if female else 0.0016
		var lid: Array = []; var lr: Array = []
		for j in 5:
			var a := lerpf(-1.25, 1.25, j / 4.0)
			lid.append(c + tilt * v.call(sin(a) * er * 1.05, er * 0.42 + cos(a) * er * 0.12, cos(a) * er * 0.98)); lr.append(lw * HS * (0.6 + 0.4 * cos(a)))
		k.s.tube(lid, lr, lash, {"sides": 5, "per": 2})
	if race == "orc":
		var tusk := fixed(Color("#e6d9b8"))
		for side in [-1.0, 1.0]:
			k.s.tube([hp(side * 0.03, 0.036, 0.09), hp(side * 0.034, 0.055, 0.103), hp(side * 0.031, 0.068, 0.101)], [0.0065 * HS, 0.0045 * HS, 0.0012], tusk, {"sides": 6, "per": 2})


## Eyebrows in the hair colour.
func brows(thick := 1.0) -> void:
	k.on("rigid", ["Head"])
	var hr := slot(HAIR, 0.85)
	for side in [-1.0, 1.0]:
		k.s.tube([hp(side * 0.013, 0.127, 0.101), hp(side * 0.033, 0.132, 0.102), hp(side * 0.055, 0.125, 0.092)], [0.004 * thick * HS, 0.0048 * thick * HS, 0.0028 * thick * HS], hr, {"sides": 5, "per": 2, "flat": 0.55, "side": Vector3.FORWARD})


## A head wrapped in cloth (a balaclava): the skull and a plain, flattened face with no
## features, for the masked Scrappers.
func head_wrapped(paint: int) -> void:
	k.on("rigid", ["Head"])
	var v := func (x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * HS
	k.s.blob(hp(0, 0.125, -0.005), v.call(0.094, 0.104, 0.106), paint, {"lat": 10, "lon": 18})
	var ys := [-0.004, 0.03, 0.07, 0.11, 0.15]
	var secs := [Vector3(0.04, 0.066, 0.028), Vector3(0.064, 0.074, 0.05), Vector3(0.078, 0.074, 0.064), Vector3(0.086, 0.066, 0.07), Vector3(0.084, 0.07, 0.068)]
	var pts: Array = []; var ss: Array = []
	for i in ys.size():
		pts.append(hp(0, float(ys[i]), 0.022)); ss.append((secs[i] as Vector3) * HS)
	k.s.loft(pts, ss, paint, {"sides": 14, "per": 2, "up": Vector3.FORWARD, "shape": 2.2, "cap_len": 0.5})


# --- Outfits ------------------------------------------------------------------------

## Shirt and trousers split at the belt, a collar line at the neck.
func shirt_and_trousers(top: int, bottom: int) -> int:
	var belt_y := k.p("Spine_01").y + 0.01
	var neck_y := k.p("Neck_01").y - 0.02
	var shade := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var t := 0.94 + 0.06 * Sculpt.noise(p * 25.0)
		return Color(t, t, t)
	var split := func (p: Vector3, n: Vector3, v: float, w: float) -> Dictionary:
		var collar := smoothstep(neck_y - 0.03, neck_y, p.y + absf(p.x) * 0.6 - maxf(0.0, n.z) * 0.06)
		var low := smoothstep(belt_y + 0.01, belt_y - 0.01, p.y)
		return {SKIN: collar, top: (1.0 - collar) * (1.0 - low), bottom: (1.0 - collar) * low}
	return k.paint(shade, split)


## Sleeves cover the arm down to `cuff` (0 shoulder .. 1 wrist); skin below.
func sleeve(side: float, cloth_slot: int, cuff := 0.95) -> int:
	var sx := "L" if side > 0 else "R"
	var sh := k.p("Upperarm_" + sx); var wr := k.p("Hand_" + sx)
	var shade := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var t := 0.94 + 0.06 * Sculpt.noise(p * 25.0)
		var along := (p - sh).dot(wr - sh) / (wr - sh).length_squared()
		var fold := 1.0 - 0.12 * smoothstep(cuff - 0.06, cuff - 0.01, along) * (1.0 - smoothstep(cuff - 0.01, cuff, along))
		return Color(t, t, t) * fold
	var split := func (p: Vector3, n: Vector3, v: float, w: float) -> Dictionary:
		var along := (p - sh).dot(wr - sh) / (wr - sh).length_squared()
		var c := smoothstep(cuff - 0.005, cuff + 0.005, along)
		return {cloth_slot: 1.0 - c, SKIN: c}
	return k.paint(shade, split)


## Trousers down to the boot top.
func trouser_leg(side: float) -> int:
	return cloth(CLOTH_B, 1.0)


## A ring of cloth round the base of the neck (a shirt collar or a neckline's hem).
func collar(which: int, r := 0.062, thick := 0.011, drop := 0.0) -> void:
	k.on("chain", ["Spine_03", "Neck_01"], 0.03)
	var nk := k.p("Neck_01")
	var pts: Array = []; var rr: Array = []
	for i in 17:
		var a := TAU * i / 16.0
		var front := maxf(0.0, cos(a))
		pts.append(Vector3(sin(a) * r * W, nk.y - 0.004 - front * drop, nk.z + cos(a) * r * W * 0.9 + 0.004)); rr.append(thick)
	k.s.tube(pts, rr, slot(which, 0.96), {"sides": 5, "per": 1, "flat": 0.55, "side": Vector3.UP, "cap0": false, "cap1": false})


## A belt: a band round the waist with a buckle.
func belt(y: float, extra := 0.012, which := LEATHER) -> void:
	k.on("chain", ["Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.07)
	var lt := slot(which)
	var pts: Array = []; var rr: Array = []
	var pel := k.p("Spine_01")
	for i in 17:
		var a := TAU * i / 16.0
		pts.append(Vector3(sin(a) * (0.157 * W + extra), y, pel.z + cos(a) * (0.094 * W + extra))); rr.append(0.014)
	k.s.tube(pts, rr, lt, {"sides": 4, "per": 1, "flat": 0.35, "side": Vector3.UP, "cap0": false, "cap1": false})
	k.s.blob(Vector3(0, y, pel.z + 0.094 * W + extra + 0.008), Vector3(0.022, 0.018, 0.006), slot(METAL), {"lat": 3, "lon": 6})


## Cloth hanging in folds: darker in the hollows of the folds (the tube's ridge phase).
func folds(which: int, tone := 1.0) -> int:
	var f := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var t := tone * (0.84 + 0.1 * (0.5 + 0.5 * w) + 0.05 * Sculpt.noise(p * 22.0))
		return Color(t, t, t)
	return k.paint(f, which)


## A skirt, or the long tail of a tunic, coat or robe: a flared, folded tube from the waist
## down, carried by the pelvis and easing onto the thighs further down.
func skirt(paint: int, from_y: float, to_y: float, flare := 1.25, n_folds := 9, depth := 0.05) -> void:
	k.on("skirt", ["Pelvis", "Thigh_L", "Thigh_R"])
	var pel := k.p("Pelvis")
	var top := (0.15 if female else 0.168) * W + 0.012
	var pts: Array = []; var rr: Array = []
	for i in 6:
		var t := float(i) / 5.0
		pts.append(Vector3(0, lerpf(from_y, to_y, t), pel.z + 0.004 + t * 0.012)); rr.append(top * lerpf(1.0, flare, pow(t, 1.15)))
	k.s.tube(pts, rr, paint, {"sides": n_folds * 3, "per": 2, "flat": 0.66, "side": Vector3.FORWARD, "ridges": n_folds, "ridge": depth, "cap0": false, "cap1": false})


# --- Whole people -------------------------------------------------------------------

## A body in the given outfit. Returns the finished scene.
func person(spec: Dictionary) -> Node3D:
	setup(spec)
	var outfit: String = spec.get("outfit", "work")
	var sk := skin()
	var o: Dictionary = OUTFITS[outfit]["f" if female else "m"]
	dress(outfit)
	if o.get("masked", false):
		# A black cloth wrap over the whole head and neck; the mask (a rigid piece) goes on top.
		var wrap := folds(CLOTH_B, 0.92)
		neck(wrap)
		head_wrapped(wrap)
	else:
		neck(sk)
		head(sk)
		brows(1.3 if race in ["dwarf", "orc"] else 1.0)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/townsfolk.gdshader")
	var body := k.mesh(mat)
	Sculpt.adaptive = true
	Sculpt.occlusion = 0.0
	var title := "%s_%s_%s" % [race, "f" if female else "m", outfit]
	return k.scene(body, title, {"townsfolk": {"race": race, "female": female, "outfit": outfit, "head_scale": HS}, "geometry_revision": "townsfolk-1"})


## Role outfits, each a recipe for dress(). Keys:
##   coat: slot of the outer garment on the torso (or -1 for just the shirt)
##   open: how wide the coat's front opening is (shows the shirt)
##   sleeve: how far the shirt sleeve reaches (0.3 short .. 0.95 full); coat_sleeve the same for the coat
##   lower: "trousers" or "skirt"; tails: how far the outer garment hangs (0 none, 0.4 hip, 0.6 thigh, 0.8 knee, 1 ankle)
##   boots: shin height of the boots (0 shoes); apron: "leather"/"linen"; tabard; mantle; strap; sash; quilted
const OUTFITS := {
	"work": {"m": {"coat": CLOTH_C, "open": 0.0, "sleeve": 0.9, "coat_sleeve": 0.84, "lower": "trousers", "tails": 0.38, "boots": 0.5, "belt": LEATHER},
		"f": {"coat": CLOTH_C, "bodice": true, "sleeve": 0.84, "lower": "skirt", "boots": 0.1, "belt": TRIM}},
	"smith": {"m": {"coat": -1, "sleeve": 0.5, "lower": "trousers", "boots": 0.55, "apron": "leather", "belt": LEATHER, "gloves": true},
		"f": {"coat": -1, "sleeve": 0.5, "lower": "skirt", "boots": 0.2, "apron": "leather", "belt": LEATHER, "gloves": true}},
	"apron": {"m": {"coat": -1, "sleeve": 0.62, "lower": "trousers", "boots": 0.3, "apron": "linen", "belt": -1, "neckerchief": true},
		"f": {"coat": CLOTH_C, "bodice": true, "sleeve": 0.62, "lower": "skirt", "boots": 0.1, "apron": "linen"}},
	"merchant": {"m": {"coat": CLOTH_C, "open": 0.07, "sleeve": 0.95, "coat_sleeve": 0.86, "lower": "trousers", "tails": 0.82, "boots": 0.45, "sash": TRIM, "strap": true},
		"f": {"coat": CLOTH_C, "open": 0.05, "sleeve": 0.95, "coat_sleeve": 0.8, "lower": "skirt", "tails": 0.0, "boots": 0.1, "stole": CLOTH_B, "sash": TRIM}},
	"robe": {"m": {"coat": CLOTH_A, "open": 0.0, "sleeve": 0.97, "wide": true, "lower": "robe", "boots": 0.0, "sash": TRIM, "stole": CLOTH_C},
		"f": {"coat": CLOTH_A, "open": 0.0, "sleeve": 0.97, "wide": true, "lower": "robe", "boots": 0.0, "sash": TRIM, "mantle": CLOTH_C}},
	"guard": {"m": {"coat": CLOTH_A, "open": 0.0, "sleeve": 0.95, "quilted": true, "lower": "trousers", "tails": 0.46, "boots": 0.7, "tabard": CLOTH_C, "belt": LEATHER, "pauldrons": true, "bracers": true},
		"f": {"coat": CLOTH_A, "open": 0.0, "sleeve": 0.95, "quilted": true, "lower": "trousers", "tails": 0.5, "boots": 0.7, "tabard": CLOTH_C, "belt": LEATHER, "pauldrons": true, "bracers": true}},
	"traveller": {"m": {"coat": CLOTH_C, "open": 0.0, "sleeve": 0.92, "coat_sleeve": 0.86, "lower": "trousers", "tails": 0.42, "boots": 0.75, "belt": LEATHER, "cowl": CLOTH_B, "hood": true, "strap": true},
		"f": {"coat": CLOTH_C, "open": 0.0, "sleeve": 0.92, "coat_sleeve": 0.86, "lower": "trousers", "tails": 0.46, "boots": 0.75, "belt": LEATHER, "cowl": CLOTH_B, "hood": true, "strap": true}},
	# The Scrapper bandits and their leader (see _scrapper): black gang coats with red collars,
	# a torn grey shirt, riveted plates, wide belts, baggy trousers and big boots; masked heads.
	"scrapper_scout": {"m": {"scrapper": "scout", "masked": true, "coat": CLOTH_C, "open": 0.0, "sleeve": 0.995, "coat_sleeve": 0.995, "lower": "trousers", "tails": 0.36, "lining": TRIM, "boots": 0.42, "chest": 1.1, "arms": 1.2, "legs": 1.28}},
	"scrapper_bruiser": {"m": {"scrapper": "bruiser", "masked": true, "coat": CLOTH_C, "open": 0.0, "sleeve": 0.995, "coat_sleeve": 0.995, "lower": "trousers", "tails": 0.2, "lining": CLOTH_B, "boots": 0.45, "chest": 1.18, "arms": 1.35, "legs": 1.38}},
	"scrapper_slinger": {"m": {"scrapper": "slinger", "masked": true, "coat": CLOTH_C, "open": 0.0, "sleeve": 0.995, "coat_sleeve": 0.995, "lower": "trousers", "tails": 0.74, "lining": TRIM, "boots": 0.42, "chest": 1.08, "arms": 1.2, "legs": 1.25}},
	"dissonance": {"m": {"scrapper": "dissonance", "masked": true, "coat": CLOTH_C, "open": 0.0, "sleeve": 0.995, "coat_sleeve": 0.995, "lower": "trousers", "tails": 0.88, "lining": TRIM, "boots": 0.45, "chest": 1.14, "arms": 1.25, "legs": 1.3}},
}


## The neckline, as a soft egg round the base of the neck: inside it is skin, outside it is
## cloth. A close round neck for men; wider and scooped lower at the front for women.
func neck_metric(p: Vector3) -> float:
	var nk := k.p("Neck_01")
	var q := p - (nk + Vector3(0, 0.05, 0.01 if female else 0.0))
	var rx := (0.12 if female else 0.1) * W; var ry := 0.1 if female else 0.085
	var rz := ((0.13 if female else 0.085) * W) if q.z > 0.0 else (0.075 * W)
	return sqrt(pow(q.x / rx, 2.0) + pow(q.y / ry, 2.0) + pow(q.z / rz, 2.0))


## The torso's surface round its middle at height y, by angle (0 = front).
func torso_point(y: float, a: float) -> Vector3:
	var lo: Array = torso_rows[0]; var hi: Array = torso_rows[-1]
	for i in range(torso_rows.size() - 1):
		if y >= float(torso_rows[i][0]) and y <= float(torso_rows[i + 1][0]):
			lo = torso_rows[i]; hi = torso_rows[i + 1]; break
	var t := clampf((y - float(lo[0])) / maxf(float(hi[0]) - float(lo[0]), 0.0001), 0.0, 1.0)
	var sec: Vector3 = (lo[2] as Vector3).lerp(hi[2], t); var zc := lerpf(lo[1], hi[1], t)
	var e := 2.0 / 2.15
	var cs := sin(a); var sn := cos(a)
	var x := signf(cs) * pow(absf(cs), e) * sec.x
	var z := zc + signf(sn) * pow(absf(sn), e) * (sec.z if sn > 0.0 else sec.y)
	return Vector3(x, y, z)


## A hemmed edge round the neckline, so the line between cloth and skin is clean.
func _neckline_hem(which: int) -> void:
	k.on("chain", ["Spine_03", "Neck_01"], 0.03)
	var nk := k.p("Neck_01")
	var pts: Array = []; var rr: Array = []
	for i in 25:
		var a := TAU * i / 24.0
		# Walk down the torso at this angle to where the neckline crosses it.
		var y := float(torso_rows[-1][0]) - 0.002
		var q := torso_point(y, a)
		while neck_metric(q) < 1.0 and y > nk.y - 0.2:
			y -= 0.002
			q = torso_point(y, a)
		var out := Vector3(q.x, 0.4, q.z - nk.z).normalized()
		pts.append(q + out * 0.003); rr.append(0.0075)
	k.s.tube(pts, rr, slot(which, 0.84), {"sides": 4, "per": 1, "flat": 0.5, "side": Vector3.UP, "cap0": false, "cap1": false})


## Paints the torso: outer garment with its front opening, the shirt in the opening, and
## skin at the neck. Quilting, a tabard and a bodice are painted in too.
func garment(o: Dictionary) -> int:
	var nk := k.p("Neck_01"); var waist := k.p("Spine_01").y
	var coat: int = o.get("coat", -1)
	var open: float = o.get("open", 0.0)
	var low_slot := CLOTH_B if str(o.get("lower", "trousers")) == "trousers" else (coat if coat >= 0 else CLOTH_A)
	var quilted: bool = o.get("quilted", false)
	var tabard: int = o.get("tabard", -1)
	var bodice: bool = o.get("bodice", false)
	var shade := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var t := 0.94 + 0.05 * Sculpt.noise(p * 25.0)
		if quilted: t -= 0.12 * smoothstep(0.75, 1.0, absf(sin(p.y * 90.0)))
		return Color(t, t, t)
	var split := func (p: Vector3, n: Vector3, v: float, w: float) -> Dictionary:
		# The neckline: a round collar for men, a scooped one for women, only near the neck.
		var sk := smoothstep(1.03, 0.97, neck_metric(p))
		var low := smoothstep(waist + 0.01, waist - 0.01, p.y) if str(o.get("lower", "")) == "trousers" else 0.0
		var outer := 0.0
		if bodice:
			outer = smoothstep(waist - 0.03, waist - 0.01, p.y) * (1.0 - smoothstep(nk.y - 0.13, nk.y - 0.11, p.y))
		elif coat >= 0:
			# The opening widens towards the neck, showing the shirt in a V.
			var gap := open * smoothstep(waist - 0.1, nk.y, p.y)
			# The Scrappers' shirts are torn: a jagged edge down the opening.
			if o.get("masked", false): gap += 0.014 * absf(fposmod(p.y * 34.0, 1.0) - 0.5) * smoothstep(waist, waist + 0.06, p.y)
			outer = 1.0 - smoothstep(gap - 0.006, gap + 0.006, -absf(p.x) + gap * 2.0) * float(p.z > 0.0) * float(open > 0.0)
		var mix := {}
		var cloth_part := 1.0 - sk
		mix[CLOTH_B if o.get("masked", false) else SKIN] = sk
		var top_slot := coat if (coat >= 0 and outer > 0.0) else CLOTH_A
		if tabard >= 0 and absf(p.x) < 0.1 * W and p.y < nk.y - 0.05:
			mix[tabard] = cloth_part; return mix
		mix[CLOTH_A] = cloth_part * (1.0 - outer) * (1.0 - low)
		if coat >= 0: mix[coat] = float(mix.get(coat, 0.0)) + cloth_part * outer * (1.0 - low)
		mix[low_slot] = float(mix.get(low_slot, 0.0)) + cloth_part * low
		return mix
	return k.paint(shade, split)


## A sleeve painted in bands: coat sleeve, shirt cuff, then skin (or a glove/bracer).
func banded_sleeve(side: float, o: Dictionary) -> int:
	var sx := "L" if side > 0 else "R"
	var sh := k.p("Upperarm_" + sx); var wr := k.p("Hand_" + sx)
	var shirt_end: float = o.get("sleeve", 0.9)
	var coat: int = o.get("coat", -1)
	var coat_end: float = o.get("coat_sleeve", 0.0) if coat >= 0 and not o.get("bodice", false) else 0.0
	if coat >= 0 and o.get("quilted", false): coat_end = shirt_end
	if coat == CLOTH_A: coat_end = shirt_end
	var bracer: bool = o.get("bracers", false)
	var gloves: bool = o.get("gloves", false)
	var shade := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var along := (p - sh).dot(wr - sh) / (wr - sh).length_squared()
		var t := 0.94 + 0.05 * Sculpt.noise(p * 25.0)
		# A little roll of cloth at each cuff.
		t -= 0.1 * (smoothstep(shirt_end - 0.04, shirt_end - 0.01, along) * (1.0 - smoothstep(shirt_end - 0.01, shirt_end, along)))
		if o.get("quilted", false): t -= 0.1 * smoothstep(0.75, 1.0, absf(sin(along * 40.0)))
		return Color(t, t, t)
	var split := func (p: Vector3, n: Vector3, v: float, w: float) -> Dictionary:
		var along := (p - sh).dot(wr - sh) / (wr - sh).length_squared()
		var c1 := smoothstep(coat_end - 0.006, coat_end + 0.006, along) if coat_end > 0.0 else 1.0
		var c2 := smoothstep(shirt_end - 0.006, shirt_end + 0.006, along)
		var mix := {}
		if coat_end > 0.0: mix[coat] = 1.0 - c1
		mix[CLOTH_A] = float(mix.get(CLOTH_A, 0.0)) + c1 * (1.0 - c2)
		var end_slot := SKIN
		if bracer and along > 0.62: end_slot = METAL
		mix[end_slot] = float(mix.get(end_slot, 0.0)) + c2
		if bracer:
			var b := smoothstep(0.62, 0.64, along) * (1.0 - smoothstep(0.93, 0.95, along))
			for key in mix.keys(): mix[key] = float(mix[key]) * (1.0 - b)
			mix[METAL] = float(mix.get(METAL, 0.0)) + b
		return mix
	return k.paint(shade, split)


## A thin panel in front of the body (aprons, tabards): `rows` are [y, half width, z offset].
func panel(rows: Array, paint: int, group := "torso", thick := 0.006) -> void:
	if group == "torso": k.on("chain", ["Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.07)
	else: k.on("skirt", ["Pelvis", "Thigh_L", "Thigh_R"])
	var pts: Array = []; var secs: Array = []
	for r in rows:
		pts.append(Vector3(0, float(r[0]), float(r[2]))); secs.append(Vector3(float(r[1]), thick, thick))
	k.s.loft(pts, secs, paint, {"sides": 12, "per": 2, "up": Vector3.FORWARD, "shape": 2.6, "cap_len": 0.2})


## Front surface depth of the torso at height y (for laying panels on it).
func front_z(y: float) -> float:
	var s1 := k.p("Spine_01"); var s2 := k.p("Spine_02"); var s3 := k.p("Spine_03")
	if y < s1.y: return s1.z + 0.1 * W
	if y < s2.y: return lerpf(s1.z + 0.095 * W, s2.z + (0.095 if female else 0.1) * W, (y - s1.y) / (s2.y - s1.y))
	return lerpf(s2.z + (0.1 if female else 0.1) * W, s3.z + (0.115 if female else 0.105) * W, clampf((y - s2.y) / (s3.y - s2.y), 0.0, 1.0))


func dress(name: String) -> void:
	var o: Dictionary = OUTFITS[name]["f" if female else "m"].duplicate()
	if o.has("scrapper"):
		_scrapper(o)
		return
	if race == "smallfolk": o.boots = 0.0; o.bare_feet = true
	var sk := skin()
	var waist := k.p("Spine_01").y
	var ankle := k.p("Foot_L").y
	var knee := k.p("Calf_L").y
	var hip_y := k.p("Thigh_L").y
	torso(garment(o), 0.012 if o.get("quilted", false) else 0.0, 1.0 if female else 1.05)
	var lower: String = o.get("lower", "trousers")
	for side in [-1.0, 1.0]:
		arm(side, banded_sleeve(side, o), 1.1 if o.get("quilted", false) else 1.0)
		_cuffs(side, o, 1.1 if o.get("quilted", false) else 1.0)
		if o.get("gloves", false):
			hand(side, glove_paint(LEATHER), (1.0 if female else 1.06) * 1.08)
			_glove_cuff(side, LEATHER, 0.74, 1.1 if o.get("quilted", false) else 1.0)
		else:
			hand(side, sk, 1.0 if female else 1.06)
		if lower == "trousers": leg(side, cloth(CLOTH_B))
		else: leg(side, slot(SKIN, 0.95), 0.72)
		if o.get("bare_feet", false): boot(side, sk, 0.0)
		else: boot(side, slot(LEATHER), float(o.get("boots", 0.4)))
	# Skirts, robes and the hanging tails of coats and tunics.
	var tails: float = o.get("tails", 0.0)
	if lower == "skirt": skirt(folds(CLOTH_B), waist + 0.03, ankle + 0.01, 1.75, 10, 0.06)
	elif lower == "robe": skirt(folds(o.coat), waist + 0.03, ankle - 0.02, 1.6, 9, 0.05)
	if tails > 0.0 and lower == "trousers":
		var hem := lerpf(waist, ankle, tails)
		var tail_paint := folds(o.coat if o.coat >= 0 else CLOTH_A)
		if o.has("tabard"):
			var tb: int = o.tabard
			var f := func (p: Vector3, n: Vector3, v: float, w: float) -> Color: return Color(0.94, 0.94, 0.94) * (0.86 + 0.1 * (0.5 + 0.5 * w))
			var sp := func (p: Vector3, n: Vector3, v: float, w: float) -> Dictionary:
				var t := smoothstep(0.095 * W, 0.085 * W, absf(p.x))
				return {tb: t, o.coat: 1.0 - t}
			tail_paint = k.paint(f, sp)
		skirt(tail_paint, waist + 0.01, hem, 1.2 + tails * 0.4, 8, 0.04)
	# Wide bell sleeves on robes.
	if o.get("wide", false):
		for side in [-1.0, 1.0]:
			var sx := "L" if side > 0 else "R"
			var el := k.p("Lowerarm_" + sx); var wr := k.p("Hand_" + sx)
			k.on("chain", ["Lowerarm_" + sx, "Hand_" + sx], 0.04)
			k.s.tube([el.lerp(wr, 0.1), el.lerp(wr, 0.6), wr + (wr - el).normalized() * 0.03], [0.05 * W, 0.075 * W, 0.1 * W], folds(o.coat), {"sides": 18, "per": 2, "ridges": 6, "ridge": 0.06, "cap0": false, "cap1": false})
	if o.get("bodice", false):
		k.on("chain", ["Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.07)
		var lace := slot(TRIM)
		var s3 := k.p("Spine_03")
		for i in 4:
			var y := lerpf(waist + 0.04, s3.y - 0.07, i / 3.0)
			var z := front_z(y) + 0.008
			k.s.tube([Vector3(-0.022, y, z), Vector3(0.022, y + 0.018, z)], [0.0028, 0.0028], lace, {"sides": 4, "per": 1})
	var belt_slot: int = o.get("belt", -1)
	if o.has("sash"): belt_slot = o.sash
	if belt_slot >= 0: belt(waist + 0.01, 0.02 if lower == "trousers" else 0.014, belt_slot)
	if o.has("apron"): _apron(str(o.apron))
	if o.has("tabard"): _tabard_badge()
	if o.has("stole"): _stole(int(o.stole))
	if o.has("cowl"): _cowl(int(o.cowl), o.get("hood", false))
	if o.get("strap", false): _strap()
	if o.get("pauldrons", false): _pauldrons()
	if o.has("scarf"): _scarf(int(o.scarf))
	if o.get("bandolier", false): _bandolier()
	if o.get("high_collar", false): _high_collar()
	if o.get("wraps", false): _wraps()
	if o.get("glow_seams", false): _glow_seams()
	var top_slot: int = CLOTH_A if (o.get("bodice", false) or int(o.get("coat", -1)) < 0 or float(o.get("open", 0.0)) > 0.0) else int(o.coat)
	if o.has("tabard") and not o.get("quilted", false): top_slot = int(o.tabard)
	_neckline_hem(top_slot)
	if o.get("neckerchief", false): collar(TRIM, 0.066, 0.016, 0.03)


func _apron(kind: String) -> void:
	var waist := k.p("Spine_01").y; var s3 := k.p("Spine_03"); var knee := k.p("Calf_L").y
	var leather := kind == "leather"
	var which := LEATHER if leather else TRIM
	var f := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var t := 0.9 + 0.08 * Sculpt.noise(p * 30.0) - (0.06 * smoothstep(0.7, 1.0, Sculpt.noise(p * 9.0)) if leather else 0.0)
		return Color(t, t, t)
	var ap := k.paint(f, which)
	# Bib on the chest, then the skirt of the apron to the knee.
	if leather or female:
		var top := s3.y - (0.02 if leather else 0.06)
		panel([[waist - 0.01, 0.13 * W, front_z(waist) + 0.012], [lerpf(waist, top, 0.5), 0.12 * W, front_z(lerpf(waist, top, 0.5)) + 0.012], [top, 0.1 * W, front_z(top) + 0.01]], ap, "torso")
		var nk := k.p("Neck_01")
		k.on("chain", ["Spine_03", "Neck_01"], 0.04)
		for side in [-1.0, 1.0]:
			k.s.tube([Vector3(side * 0.085 * W, top, front_z(top) + 0.01), Vector3(side * 0.06, nk.y - 0.01, nk.z + 0.03), Vector3(side * 0.05, nk.y - 0.005, nk.z - 0.04), Vector3(side * 0.07, s3.y - 0.05, s3.z - 0.1 * W)], [0.009, 0.009, 0.009, 0.009], ap, {"sides": 4, "per": 2, "flat": 0.4, "side": Vector3.UP})
	var bottom := knee + (0.02 if leather else 0.08)
	panel([[bottom, 0.18 * W, front_z(waist) + 0.06], [lerpf(bottom, waist, 0.5), 0.165 * W, front_z(waist) + 0.035], [waist, 0.15 * W, front_z(waist) + 0.014]], ap, "skirt")
	# Ties at the back of the waist.
	if not leather:
		k.on("rigid", ["Pelvis"])
		var pel := k.p("Spine_01")
		k.s.tube([Vector3(-0.02, waist, pel.z - 0.1 * W), Vector3(-0.03, waist - 0.12, pel.z - 0.11 * W)], [0.012, 0.008], ap, {"sides": 4, "per": 1, "flat": 0.3, "side": Vector3.FORWARD})
		k.s.tube([Vector3(0.02, waist, pel.z - 0.1 * W), Vector3(0.035, waist - 0.1, pel.z - 0.11 * W)], [0.012, 0.008], ap, {"sides": 4, "per": 1, "flat": 0.3, "side": Vector3.FORWARD})


## The badge on a guard's tabard.
func _tabard_badge() -> void:
	k.on("chain", ["Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.07)
	var y := k.p("Spine_02").y + 0.02
	k.s.blob(Vector3(0, y, front_z(y) + 0.012 + 0.012), Vector3(0.045, 0.05, 0.006), slot(TRIM), {"lat": 3, "lon": 10})


## A stole or shawl: a broad band lying round the back of the neck and hanging down the front
## on either side to the waist.
func _stole(which: int) -> void:
	k.on("chain", ["Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.07)
	var nk := k.p("Neck_01"); var waist := k.p("Spine_01").y
	var paint := folds(which)
	for side in [-1.0, 1.0]:
		var pts: Array = [Vector3(0, nk.y - 0.005, nk.z - 0.075 * W), Vector3(side * 0.075 * W, nk.y - 0.01, nk.z - 0.03), Vector3(side * 0.085 * W, nk.y - 0.035, nk.z + 0.06 * W)]
		for i in 4:
			var y := lerpf(nk.y - 0.09, waist - 0.06, i / 3.0)
			pts.append(Vector3(side * (0.085 - i * 0.004) * W, y, front_z(y) + 0.012))
		var rr: Array = []
		for i in pts.size(): rr.append(0.05 * W)
		k.s.tube(pts, rr, paint, {"sides": 6, "per": 2, "flat": 0.2, "side": Vector3(0, 0, 1), "cap0": false})


## A thick cowl of cloth round the neck, with the hood lying back between the shoulders.
func _cowl(which: int, hood: bool) -> void:
	k.on("chain", ["Spine_03", "Neck_01"], 0.04)
	var nk := k.p("Neck_01")
	var paint := folds(which)
	var pts: Array = []; var rr: Array = []
	for i in 13:
		var a := TAU * i / 12.0
		var front := maxf(0.0, cos(a))
		pts.append(Vector3(sin(a) * 0.088 * W, nk.y - 0.012 - front * 0.035, nk.z + cos(a) * 0.08 * W + 0.006)); rr.append(0.03 * W)
	k.s.tube(pts, rr, paint, {"sides": 8, "per": 2, "cap0": false, "cap1": false})
	if hood:
		k.on("chain", ["Spine_02", "Spine_03", "Neck_01"], 0.05)
		k.s.blob(Vector3(0, nk.y - 0.05, nk.z - 0.11 * W), Vector3(0.09, 0.08, 0.045) * W, paint, {"lat": 7, "lon": 12})


## A satchel strap from the shoulder across the chest to a bag at the hip.
func _strap() -> void:
	k.on("chain", ["Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.07)
	var s3 := k.p("Spine_03"); var waist := k.p("Spine_01").y
	var lt := slot(LEATHER, 0.9)
	var a := Vector3(0.12 * W, s3.y + 0.03, s3.z); var b := Vector3(-0.15 * W, waist - 0.02, 0.0)
	var pts: Array = []; var rr: Array = []
	for i in 7:
		var t := i / 6.0
		var p := a.lerp(b, t)
		var zf := front_z(p.y) + 0.012
		pts.append(Vector3(p.x, p.y, zf * (1.0 - absf(p.x) / (0.3 * W)) + 0.0)); rr.append(0.012)
	k.s.tube(pts, rr, lt, {"sides": 4, "per": 1, "flat": 0.35, "side": Vector3.FORWARD})
	k.on("skirt", ["Pelvis", "Thigh_L", "Thigh_R"])
	k.s.loft([Vector3(-0.19 * W, waist - 0.16, 0.0), Vector3(-0.19 * W, waist - 0.02, 0.0)], [Vector3(0.03, 0.07, 0.07), Vector3(0.03, 0.065, 0.065)], lt, {"sides": 8, "per": 1, "up": Vector3.RIGHT, "shape": 3.0, "cap_len": 0.3})


## A scarf wound round the neck with a tail hanging over one shoulder.
func _scarf(which: int) -> void:
	_cowl(which, false)
	k.on("chain", ["Spine_02", "Spine_03", "Neck_01"], 0.05)
	var nk := k.p("Neck_01")
	k.s.tube([Vector3(0.05, nk.y - 0.03, nk.z - 0.07 * W), Vector3(0.09, nk.y - 0.12, nk.z - 0.11 * W), Vector3(0.1, nk.y - 0.28, nk.z - 0.12 * W)], [0.035, 0.032, 0.028], folds(which), {"sides": 6, "per": 2, "flat": 0.3, "side": Vector3.FORWARD})


## A bandolier of stone pouches across the chest.
func _bandolier() -> void:
	_strap()
	k.on("chain", ["Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.07)
	var lt := slot(LEATHER, 0.8)
	var s3 := k.p("Spine_03"); var waist := k.p("Spine_01").y
	var a := Vector3(0.12 * W, s3.y + 0.03, 0.0); var b := Vector3(-0.15 * W, waist - 0.02, 0.0)
	for i in 4:
		var p := a.lerp(b, 0.25 + i * 0.16)
		k.s.loft([Vector3(p.x, p.y - 0.025, front_z(p.y) + 0.02), Vector3(p.x, p.y + 0.02, front_z(p.y) + 0.02)], [Vector3(0.022, 0.014, 0.014), Vector3(0.02, 0.013, 0.013)], lt, {"sides": 8, "per": 1, "up": Vector3.FORWARD, "shape": 2.8, "cap_len": 0.3})


## A tall stiff collar standing up round the back of the neck.
func _high_collar() -> void:
	k.on("chain", ["Spine_03", "Neck_01"], 0.03)
	var nk := k.p("Neck_01")
	var pts: Array = []; var rr: Array = []
	for i in 11:
		var a := lerpf(-2.3, 2.3, i / 10.0) + PI
		pts.append(Vector3(sin(a) * 0.085 * W, nk.y + 0.02, nk.z + cos(a) * 0.08 * W)); rr.append(0.06)
	k.s.tube(pts, rr, slot(CLOTH_C, 0.85), {"sides": 4, "per": 2, "flat": 0.12, "side": Vector3(0, 0, 1), "cap0": false, "cap1": false})


## Cloth wraps round the shins over the trousers.
func _wraps() -> void:
	for side in [-1.0, 1.0]:
		var sx := "L" if side > 0 else "R"
		var kn := k.p("Calf_" + sx); var an := k.p("Foot_" + sx)
		k.on("chain", ["Calf_" + sx, "Foot_" + sx], 0.04)
		var f := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
			var t := 0.82 + 0.18 * smoothstep(0.2, 0.8, absf(sin((p.y + atan2(p.x - kn.x, p.z - kn.z) * 0.012) * 160.0)))
			return Color(t, t, t)
		k.s.tube([kn.lerp(an, 0.05), kn.lerp(an, 0.5)], [0.062 * W, 0.058 * W], k.paint(f, CLOTH_A), {"sides": 10, "per": 1, "cap0": false, "cap1": false})


## Glowing purple sound-lines running down the coat.
func _glow_seams() -> void:
	k.on("skirt", ["Pelvis", "Thigh_L", "Thigh_R"])
	var waist := k.p("Spine_01").y; var ankle := k.p("Foot_L").y
	var glow := slot(METAL)
	for side in [-1.0, 1.0]:
		var pts: Array = []; var rr: Array = []
		for i in 9:
			var t := i / 8.0
			var y := lerpf(waist - 0.02, ankle + 0.06, t)
			var r := 0.168 * W * lerpf(1.0, 1.6, pow(t, 1.15)) + 0.014
			var a: float = side * (0.55 + 0.08 * sin(t * 18.0))
			pts.append(Vector3(sin(a) * r, y, cos(a) * r * 0.68 + k.p("Pelvis").z)); rr.append(0.006)
		k.s.tube(pts, rr, glow, {"sides": 4, "per": 2})


func _pauldrons() -> void:
	var steel := slot(METAL)
	for side in [-1.0, 1.0]:
		var sx := "L" if side > 0 else "R"
		var sh := k.p("Upperarm_" + sx)
		k.on("chain", ["Clavicle_" + sx, "Upperarm_" + sx], 0.05)
		k.s.blob(sh + Vector3(-side * 0.02, 0.03, 0), Vector3(0.085, 0.05, 0.08) * W, steel, {"lat": 6, "lon": 12})
		k.s.blob(sh + Vector3(side * 0.01, 0.0, 0), Vector3(0.075, 0.045, 0.075) * W, steel, {"lat": 6, "lon": 12})


# --- The Scrappers -------------------------------------------------------------------

## The Scrapper gang and the Dissonance, after their original look: a black coat with a tall
## standing collar lined in red, a red lapel, a torn grey shirt in the opening, a riveted
## shoulder plate (the bruiser: a red armoured jacket with two big pauldrons), a baldric, a
## wide belt with pouches, baggy black trousers and big boots. Built heavy and broad: they
## are men who fight for a living.
func _scrapper(o: Dictionary) -> void:
	var kind: String = o.scrapper
	var waist := k.p("Spine_01").y; var ankle := k.p("Foot_L").y
	var chest: float = o.get("chest", 1.1)
	torso(garment(o), 0.006, chest)
	for side in [-1.0, 1.0]:
		arm(side, banded_sleeve(side, o), float(o.get("arms", 1.2)))
		hand(side, glove_paint(CLOTH_A, 0.8), 1.2)
		_glove_cuff(side, CLOTH_A, 0.9, float(o.get("arms", 1.2)), 0.8)
		leg(side, folds_on_leg(side), float(o.get("legs", 1.25)))
		_gang_boot(side, float(o.get("boots", 0.42)))
	var tails: float = o.get("tails", 0.0)
	if tails > 0.0:
		_open_tails(lerpf(waist, ankle, tails), int(o.get("lining", CLOTH_C)), 0.2 if kind == "bruiser" else 0.26, 1.25 + tails * 0.35)
	_standing_collar(int(o.get("lining", CLOTH_C)), chest, kind == "dissonance")
	_shirt_v(chest, kind != "bruiser")
	if kind == "bruiser":
		_bruiser_plates(chest)
	else:
		_shoulder_plate(1.0, chest)
	_torn_shirt(chest)
	_gang_belt(kind)
	_baldric(chest)


## Torso front surface at (x, y): the torso is near enough an ellipse across.
func chest_z(x: float, y: float, chest := 1.0) -> float:
	var s2 := k.p("Spine_02")
	var hw := 0.172 * W * chest + 0.006
	var f := front_z(y) + 0.006 - s2.z
	var u := clampf(absf(x) / hw, 0.0, 1.0)
	return s2.z + f * pow(maxf(1.0 - pow(u, 2.15), 0.0), 1.0 / 2.15)


## Baggy trouser legs with soft vertical folds.
func folds_on_leg(side: float) -> int:
	var f := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var t := 0.88 + 0.08 * Sculpt.noise(p * 18.0) + 0.05 * sin(atan2(n.x, n.z) * 5.0 + p.y * 9.0)
		return Color(t, t, t)
	return k.paint(f, CLOTH_B)


## Big work boots: a thick dark sole, a broad toe and a turned-down cuff.
func _gang_boot(side: float, top: float) -> void:
	var sx := "L" if side > 0 else "R"
	var kn := k.p("Calf_" + sx); var an := k.p("Foot_" + sx); var ball := k.p("Ball_" + sx)
	var fwd := Vector3(ball.x - an.x, 0, ball.z - an.z).normalized()
	var lt := slot(LEATHER, 0.95)
	var sole := fixed(Color(0.16, 0.12, 0.1))
	var toe := Vector3(ball.x, 0.045, ball.z) + fwd * 0.075
	var heel := Vector3(an.x, 0.06, an.z) - fwd * 0.06
	k.on("chain", ["Foot_" + sx, "Ball_" + sx], 0.03)
	k.s.loft([heel, Vector3(an.x, 0.075, an.z) + fwd * 0.03, Vector3(ball.x, 0.055, ball.z), toe],
		[Vector3(0.056, 0.055, 0.045), Vector3(0.064, 0.07, 0.04), Vector3(0.066, 0.05, 0.03), Vector3(0.05, 0.03, 0.022)], lt,
		{"sides": 10, "per": 2, "up": Vector3.UP, "shape": 2.6})
	k.s.loft([heel + Vector3(0, -0.04, -0.008) - fwd * 0.01, Vector3(an.x, 0.014, an.z), Vector3(ball.x, 0.014, ball.z), toe + Vector3(0, -0.028, 0.012)],
		[Vector3(0.06, 0.014, 0.014), Vector3(0.068, 0.014, 0.014), Vector3(0.07, 0.014, 0.014), Vector3(0.055, 0.012, 0.012)], sole,
		{"sides": 8, "per": 1, "up": Vector3.UP, "shape": 3.2, "cap_len": 0.4})
	k.on("chain", ["Calf_" + sx, "Foot_" + sx], 0.04)
	var up := an.lerp(kn, top)
	k.s.tube([an + Vector3(0, 0.0, 0.0), an.lerp(up, 0.5), up], [0.066 * W, 0.07 * W, 0.074 * W], lt, {"sides": 12, "per": 1, "cap1": false})
	# The cuff, folded down over the top.
	var cuff: Array = []; var cr: Array = []
	for i in 13:
		var a := TAU * i / 12.0
		cuff.append(up + Vector3(sin(a) * 0.079 * W, -0.022 - 0.006 * cos(a * 3.0), cos(a) * 0.079 * W)); cr.append(0.016)
	k.s.tube(cuff, cr, slot(LEATHER, 0.8), {"sides": 5, "per": 1, "flat": 0.45, "side": Vector3.UP, "cap0": false, "cap1": false})


## A coat's skirts, open at the front: a thick sheet round the hips and legs, lined inside.
func _open_tails(hem_y: float, lining: int, gap := 0.26, flare := 1.4) -> void:
	var waist := k.p("Spine_01").y; var pel := k.p("Pelvis")
	var c := Vector3(0, 0, pel.z)
	var top := 0.168 * W + 0.03
	var shade := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		var t := 0.86 + 0.08 * Sculpt.noise(p * 20.0) - 0.08 * v
		return Color(t, t, t)
	var split := func (p: Vector3, n: Vector3, v: float, w: float) -> Dictionary:
		var out := Vector3(p.x - c.x, 0, p.z - c.z).normalized()
		var inside := smoothstep(0.15, -0.15, n.dot(out))
		return {CLOTH_C: 1.0 - inside, lining: inside}
	var paint := k.paint(shade, split)
	k.on("skirt", ["Pelvis", "Thigh_L", "Thigh_R"])
	var rows: Array = []
	for r in 6:
		var t := r / 5.0
		var y := lerpf(waist + 0.02, hem_y, t)
		var rad := top * lerpf(1.0, flare, pow(t, 1.2))
		var row: Array = []
		for j in 19:
			var a := lerpf(gap * (1.0 + t * 0.8), TAU - gap * (1.0 + t * 0.8), j / 18.0)
			var fold := 1.0 + 0.045 * sin(a * 7.0) * t
			row.append(c + Vector3(sin(a) * rad * fold, y, cos(a) * rad * 0.78 * fold))
		rows.append(row)
	k.s.plate(rows, 0.012, paint, {"out": Vector3(0, 0, -1)})


## A tall collar standing up round the back and sides of the neck, flaring out, open at the
## front, lined in red.
func _standing_collar(lining: int, chest: float, tall := false) -> void:
	var nk := k.p("Neck_01")
	var c := Vector3(0, 0, nk.z - 0.01)
	var split := func (p: Vector3, n: Vector3, v: float, w: float) -> Dictionary:
		var inside := smoothstep(0.15, -0.15, n.dot(Vector3(p.x - c.x, 0, p.z - c.z).normalized()))
		return {CLOTH_C: 1.0 - inside, lining: inside}
	var paint := k.paint(func (p, n, v, w): return Color(0.9, 0.9, 0.9) * (0.95 + 0.05 * Sculpt.noise(p * 30.0)), split)
	k.on("chain", ["Spine_03", "Neck_01"], 0.04)
	var h := 0.11 if tall else 0.085
	var rows: Array = []
	for r in 3:
		var t := r / 2.0
		var y := nk.y - 0.045 + h * t
		var rad := lerpf(0.105 * chest, 0.118 * chest + (0.02 if tall else 0.0), t) * W
		var row: Array = []
		for j in 13:
			var a := lerpf(0.75, TAU - 0.75, j / 12.0)
			row.append(c + Vector3(sin(a) * rad, y - 0.012 * cos(a) * t, cos(a) * rad * 0.92))
		rows.append(row)
	k.s.plate(rows, 0.012, paint, {"out": Vector3(0, 0, -1), "facets": true})


## The opening of the coat: the torn grey shirt in a V down to the ribs, its edges ragged,
## and a red lapel down the left side of it (the right side carries the baldric).
func _shirt_v(chest: float, lapel: bool) -> void:
	var nk := k.p("Neck_01"); var s1 := k.p("Spine_01"); var s2 := k.p("Spine_02")
	k.on("chain", ["Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.05)
	var top := nk.y - 0.025; var low := lerpf(s1.y, s2.y, 0.35)
	var half := func (y: float) -> float: return lerpf(0.004, 0.064 * chest, clampf((y - low) / (top - low), 0.0, 1.0))
	var pt := func (x: float, y: float, lift: float) -> Vector3: return Vector3(x, y, chest_z(x, y, chest) + lift)
	var grey := slot(CLOTH_A, 0.74)
	var rows: Array = []
	for r in 6:
		var y := lerpf(top, low, r / 5.0)
		var hw: float = half.call(y)
		var jag := (0.012 if r % 2 == 1 else -0.004) if r < 5 else 0.0
		var row: Array = []
		for u in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var x: float = u * (hw + (jag if absf(u) > 0.9 else 0.0))
			row.append(pt.call(x, y - (0.006 if u == 0.0 and r > 0 else 0.0), 0.007))
		rows.append(row)
	k.s.plate(rows, 0.006, grey, {"out": Vector3(0, 0, 1), "facets": true})
	if not lapel: return
	var red := slot(TRIM, 0.95)
	var lrows: Array = []
	for r in 4:
		var t := r / 3.0
		var y := lerpf(top + 0.01, lerpf(low, top, 0.25), t)
		var x0: float = half.call(y) + 0.004
		var wdt := lerpf(0.06, 0.004, t) * chest
		lrows.append([pt.call(x0, y, 0.011), pt.call(x0 + wdt, y + 0.012 * (1.0 - t), 0.011)])
	k.s.plate(lrows, 0.008, red, {"out": Vector3(0, 0, 1), "facets": true})


## A riveted iron plate over one shoulder: an arc over the top of the arm, flaring and
## curling down at its outer edge like a pauldron.
func _shoulder_plate(side: float, chest: float, big := 1.0, which := METAL) -> void:
	var sx := "L" if side > 0 else "R"
	var sh := k.p("Upperarm_" + sx); var cl := k.p("Clavicle_" + sx)
	k.on("chain", ["Clavicle_" + sx, "Upperarm_" + sx], 0.06)
	var steel := slot(which, 0.9)
	var r0 := arm_r + 0.016
	var x0 := cl.lerp(sh, 0.3).x; var x1 := sh.x + side * 0.085 * big
	var rows: Array = []
	for r in 4:
		var t := r / 3.0
		var x := lerpf(x0, x1, t)
		var rad := r0 * lerpf(1.0, 1.18 * big, t) + 0.012 * big
		var row: Array = []
		for j in 5:
			var th := lerpf(-1.15, 1.15, j / 4.0) * lerpf(1.0, 1.08, t)
			row.append(Vector3(x, sh.y + cos(th) * rad - 0.05 * big * t * t + 0.008, sh.z + sin(th) * rad))
		rows.append(row)
	k.s.plate(rows, 0.012, steel, {"out": Vector3.UP, "facets": true})
	var rivet := fixed(Color(0.5, 0.5, 0.47))
	for th in [-0.55, 0.55]:
		var x := lerpf(x0, x1, 0.45)
		var rad := r0 * lerpf(1.0, 1.18 * big, 0.45) + 0.012 * big + 0.006
		k.s.blob(Vector3(x, sh.y + cos(th) * rad - 0.05 * big * 0.2 + 0.006, sh.z + sin(th) * rad), Vector3(0.008, 0.008, 0.008) * minf(big, 1.2), rivet, {"lat": 3, "lon": 6})


## The bruiser's armour: two big rounded red pauldrons and a riveted plate on the chest.
func _bruiser_plates(chest: float) -> void:
	for side in [-1.0, 1.0]:
		_shoulder_plate(side, chest, 1.45, TRIM)
	var s2 := k.p("Spine_02"); var s3 := k.p("Spine_03")
	k.on("chain", ["Spine_02", "Spine_03", "Neck_01"], 0.05)
	var red := slot(TRIM, 0.8)
	var pt := func (x: float, y: float) -> Vector3: return Vector3(x, y, chest_z(x, y, chest) + 0.014)
	var rows: Array = []
	for r in 3:
		var y := lerpf(s2.y + 0.0, s3.y - 0.01, r / 2.0)
		rows.append([pt.call(0.035, y), pt.call(0.08, y + 0.004), pt.call(0.125 * chest, y)])
	k.s.plate(rows, 0.01, red, {"out": Vector3(0, 0, 1), "facets": true})
	var rivet := fixed(Color(0.78, 0.78, 0.72))
	for y in [s2.y + 0.02, s3.y - 0.03]:
		k.s.blob(Vector3(0.105 * chest, y, chest_z(0.105 * chest, y, chest) + 0.024), Vector3(0.008, 0.008, 0.005), rivet, {"lat": 3, "lon": 6})


## The torn ends of the grey shirt hanging below the belt at the front.
func _torn_shirt(chest: float) -> void:
	var waist := k.p("Spine_01").y
	k.on("skirt", ["Pelvis", "Thigh_L", "Thigh_R"])
	var grey := slot(CLOTH_A, 0.72)
	var flaps := [[-0.062, 0.085], [-0.022, 0.14], [0.03, 0.105]]
	for f in flaps:
		var x: float = f[0]; var l: float = f[1]
		var z := chest_z(x, waist, chest) + 0.016
		var rows := [[Vector3(x - 0.03, waist, z), Vector3(x + 0.03, waist, z)],
			[Vector3(x - 0.024, waist - l * 0.5, z + 0.01), Vector3(x + 0.026, waist - l * 0.62, z + 0.01)],
			[Vector3(x - 0.012, waist - l * 0.85, z + 0.016), Vector3(x + 0.008, waist - l, z + 0.016)]]
		k.s.plate(rows, 0.005, grey, {"out": Vector3(0, 0, 1), "facets": true})


## A wide belt with a big square buckle and pouches on the hips.
func _gang_belt(kind: String) -> void:
	var waist := k.p("Spine_01").y
	var pel := k.p("Spine_01")
	k.on("chain", ["Pelvis", "Spine_01", "Spine_02"], 0.07)
	var lt := slot(LEATHER, 0.85)
	var rx := 0.168 * W + 0.03; var rz := 0.1 * W + 0.03
	var pts: Array = []; var rr: Array = []
	for i in 17:
		var a := TAU * i / 16.0
		pts.append(Vector3(sin(a) * rx, waist - 0.01, pel.z + cos(a) * rz)); rr.append(0.026)
	k.s.tube(pts, rr, lt, {"sides": 4, "per": 1, "flat": 0.3, "side": Vector3.UP, "cap0": false, "cap1": false})
	var iron := slot(METAL, 0.8)
	var bz := pel.z + rz + 0.008
	var buckle := [[Vector3(-0.03, waist - 0.034, bz), Vector3(0.03, waist - 0.034, bz)], [Vector3(-0.03, waist + 0.016, bz), Vector3(0.03, waist + 0.016, bz)]]
	k.s.plate(buckle, 0.008, iron, {"out": Vector3(0, 0, 1), "facets": true})
	var dark := fixed(Color(0.1, 0.09, 0.09))
	k.s.plate([[Vector3(-0.016, waist - 0.022, bz + 0.002), Vector3(0.016, waist - 0.022, bz + 0.002)], [Vector3(-0.016, waist + 0.004, bz + 0.002), Vector3(0.016, waist + 0.004, bz + 0.002)]], 0.003, dark, {"out": Vector3(0, 0, 1), "facets": true})
	k.on("skirt", ["Pelvis", "Thigh_L", "Thigh_R"])
	var pouch := slot(LEATHER, 0.65)
	for side in [-1.0, 1.0]:
		var a: float = side * 1.0
		var at := Vector3(sin(a) * (rx + 0.03), waist - 0.07, pel.z + cos(a) * (rz + 0.02))
		k.s.loft([at + Vector3(0, -0.05, 0), at + Vector3(0, 0.05, 0)], [Vector3(0.045, 0.03, 0.03), Vector3(0.045, 0.032, 0.032)], pouch,
			{"sides": 8, "per": 1, "up": Vector3(sin(a), 0, cos(a)), "shape": 3.2, "cap_len": 0.25, "facets": true})
	if kind in ["slinger", "dissonance"]:
		# Purple tonic vials, the gang's colour.
		var vial := fixed(Color(0.55, 0.3, 0.85))
		for i in 2:
			var a := -1.55 + i * 0.22
			var at := Vector3(sin(a) * (rx + 0.022), waist - 0.06, pel.z + cos(a) * (rz + 0.02))
			k.s.tube([at + Vector3(0, -0.035, 0), at + Vector3(0, 0.03, 0)], [0.016, 0.016], vial, {"sides": 6, "per": 1})


## A leather baldric from the right shoulder across to the left hip, with an iron buckle.
func _baldric(chest: float) -> void:
	var s3 := k.p("Spine_03"); var waist := k.p("Spine_01").y; var pel := k.p("Spine_01")
	k.on("chain", ["Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.07)
	var lt := slot(LEATHER, 0.7)
	var a := Vector3(-0.115 * W * chest, s3.y + 0.07, 0.0); var b := Vector3(0.15 * W, waist + 0.02, 0.0)
	var front: Array = []; var back: Array = []; var rr: Array = []
	for i in 8:
		var t := i / 7.0
		var q := a.lerp(b, t)
		front.append(Vector3(q.x, q.y, chest_z(q.x, q.y, chest) + 0.012))
		back.append(Vector3(q.x, q.y, pel.z - (chest_z(q.x, q.y, chest) - pel.z) * 0.95 - 0.012)); rr.append(0.017)
	var over: Array = [back[0], Vector3(a.x, a.y + 0.02, pel.z), front[0]]
	var path: Array = []
	back.reverse()
	path.append_array(back); path.append(over[1]); path.append_array(front)
	var rads: Array = []
	for q in path: rads.append(0.017)
	k.s.tube(path, rads, lt, {"sides": 4, "per": 1, "flat": 0.3, "side": Vector3(0, 0, 1), "cap0": false, "cap1": false})
	var q := a.lerp(b, 0.3)
	var z := chest_z(q.x, q.y, chest) + 0.02
	var iron := slot(METAL, 0.75)
	k.s.plate([[Vector3(q.x - 0.022, q.y - 0.018, z), Vector3(q.x + 0.022, q.y - 0.018, z)], [Vector3(q.x - 0.022, q.y + 0.018, z), Vector3(q.x + 0.022, q.y + 0.018, z)]], 0.008, iron, {"out": Vector3(0, 0, 1), "facets": true})


# --- Hair, beards and hats (rigid pieces worn on the head bone) ----------------------

## Builds one head piece for this race and sex. Kinds: "hair", "beard", "hat". The mesh is
## in the head bone's space and uses the same palette channels as the body.
func piece(spec: Dictionary, kind: String, style: String) -> ArrayMesh:
	setup(spec)
	var sc := k.s
	var slots := {}
	var hair_tone := func (p: Vector3, n: Vector3, v: float, w: float) -> Color:
		# Strands: fine streaks running down the hair, lighter where the light catches.
		var t := 0.82 + 0.14 * Sculpt.noise(Vector3(p.x * 160.0, p.y * 18.0, p.z * 160.0)) + 0.08 * clampf(n.y, 0.0, 1.0)
		return Color(t, t, t)
	var hr := sc.add_painter(hair_tone); slots[hr] = HAIR
	# The skull under the piece: shades the roots of hair and the inside of hats, and hides
	# any of the piece buried in it.
	sc.occluder(hp(0, 0.125, -0.005), Vector3(0.094, 0.104, 0.106) * HS)
	match kind:
		"hair": _hair(style, hr)
		"beard": _beard(style, hr)
		"hat": _hat(style, slots)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/townsfolk.gdshader")
	# Pieces keep the rig's own axes (x left, y up, z forward) about the head bone, not the head
	# bone's turn, which differs between the men's and women's rigs; whoever wears a piece turns
	# it back by their own head bone's rest turn (see Townsfolk.dress).
	var out := Kit.rigid_mesh(sc, slots, Transform3D(Basis.IDENTITY, k.p("Head")), mat)
	Sculpt.adaptive = true
	Sculpt.occlusion = 0.0
	return out


## The basic cap of hair over the crown, back and sides, leaving the face clear.
func _cap(hr: int, fullness := 1.0, low := 0.0) -> void:
	var sc := k.s
	sc.blob(hp(0, 0.142 - low * 0.02, -0.022), Vector3(0.097, 0.102, 0.113) * fullness * HS, hr, {"lat": 12, "lon": 20, "lump": 0.04})


## A soft hairline over the forehead, from temple to temple, a little lower at the temples and
## parted at the middle: it brings the hair down to a natural height and hides the edge where
## the cap of hair meets the brow.
func _hairline(hr: int, drop := 1.0) -> void:
	var sc := k.s
	for side in [-1.0, 1.0]:
		var pts: Array = []; var rr: Array = []
		for i in 6:
			var t := i / 5.0
			var a: float = side * lerpf(0.06, 1.2, t)
			var y := 0.198 - (0.01 + 0.048 * pow(t, 1.25)) * drop
			var lift := 1.0 - pow((y - 0.125) / 0.1, 2.0)
			var r := sqrt(maxf(lift, 0.05))
			pts.append(hp(sin(a) * 0.094 * r, y, -0.005 + cos(a) * 0.104 * r + 0.002)); rr.append((0.022 - 0.008 * t) * HS)
		sc.tube(pts, rr, hr, {"sides": 6, "per": 2, "flat": 0.72, "side": Vector3(0, 0.35, 1).normalized()})


func _hair(style: String, hr: int) -> void:
	var sc := k.s
	match style:
		"crop":
			_cap(hr, 0.99)
		"swept":
			_cap(hr)
			# Volume swept up and back from the forehead.
			sc.blob(hp(0.01, 0.2, 0.035), Vector3(0.072, 0.045, 0.065) * HS, hr, {"lat": 7, "lon": 12, "basis": Basis(Vector3.FORWARD, 0.15)})
		"curls", "mop":
			_cap(hr, 1.02)
			var n := 26 if style == "curls" else 20
			for i in n:
				var a := TAU * fposmod(i * 0.618, 1.0); var el := lerpf(-0.25, 1.1, fposmod(i * 0.37, 1.0))
				var d := Vector3(sin(a) * cos(el), sin(el), cos(a) * cos(el) * 1.1 - 0.15)
				if d.z > 0.35 and d.y < 0.55: continue
				sc.blob(hp(0, 0.14, -0.02) + d * 0.1 * HS, Vector3.ONE * 0.03 * HS, hr, {"lat": 4, "lon": 6})
		"long", "waves":
			_cap(hr)
			_hairline(hr)
			# Hair falls behind the shoulders in a soft curtain.
			sc.loft([hp(0, -0.12, -0.075), hp(0, 0.0, -0.085), hp(0, 0.1, -0.075), hp(0, 0.2, -0.04)],
				[Vector3(0.11, 0.025, 0.03), Vector3(0.105, 0.03, 0.04), Vector3(0.1, 0.06, 0.05), Vector3(0.07, 0.04, 0.03)], hr,
				{"sides": 12, "per": 2, "up": Vector3.FORWARD, "shape": 2.2, "lump": 0.12 if style == "waves" else 0.0})
			for side in [-1.0, 1.0]:
				sc.tube([hp(side * 0.08, 0.17, 0.02), hp(side * 0.095, 0.08, 0.0), hp(side * 0.1, -0.03, -0.02)], [0.022, 0.024, 0.016], hr, {"sides": 8, "per": 2, "flat": 0.6, "side": Vector3(side, 0, 0)})
		"bun":
			_cap(hr, 0.98)
			_hairline(hr, 0.8)
			sc.blob(hp(0, 0.2, -0.1), Vector3(0.048, 0.044, 0.044), hr, {"lat": 6, "lon": 10, "lump": 0.1})
		"low_bun":
			_cap(hr, 0.98)
			_hairline(hr, 0.8)
			sc.blob(hp(0, 0.07, -0.12), Vector3(0.05, 0.042, 0.04), hr, {"lat": 6, "lon": 10, "lump": 0.1})
		"ponytail":
			_cap(hr, 0.98)
			_hairline(hr, 0.8)
			sc.blob(hp(0, 0.15, -0.115), Vector3(0.024, 0.024, 0.02), hr, {"lat": 4, "lon": 8})
			sc.tube([hp(0, 0.15, -0.12), hp(0, 0.09, -0.15), hp(0, -0.02, -0.14), hp(0, -0.1, -0.12)], [0.026, 0.032, 0.026, 0.006], hr, {"sides": 8, "per": 2})
		"braids":
			_cap(hr, 0.99)
			_hairline(hr, 0.9)
			for side in [-1.0, 1.0]:
				var top := hp(side * 0.085, 0.09, -0.04)
				for j in 6:
					var t := float(j) / 5.0
					sc.blob(top + Vector3(side * 0.01, -0.035 * j, 0.012 * j) * HS, Vector3(0.02, 0.026, 0.02) * (1.0 - t * 0.25) * HS, hr, {"lat": 4, "lon": 7})
		"topknot":
			# Shaved sides, a thick knot of hair on top tied back.
			sc.blob(hp(0, 0.16, -0.03), Vector3(0.07, 0.085, 0.1), hr, {"lat": 7, "lon": 12})
			sc.tube([hp(0, 0.24, -0.04), hp(0, 0.26, -0.1), hp(0, 0.2, -0.15), hp(0, 0.1, -0.15)], [0.03, 0.03, 0.026, 0.008], hr, {"sides": 8, "per": 2})
		"mohawk":
			# Shaved sides and a crest of stiff spikes from brow to nape.
			sc.blob(hp(0, 0.14, -0.022), Vector3(0.093, 0.1, 0.108) * HS, hr, {"lat": 8, "lon": 14})
			for i in 9:
				var a := lerpf(-0.3, 2.3, i / 8.0)
				var base := hp(0, 0.142, -0.02) + Vector3(0, cos(a), sin(a) * -1.0) * 0.1 * HS
				var dir := Vector3(0, cos(a) * 1.2 + 0.3, -sin(a) - 0.2).normalized()
				sc.tube([base - dir * 0.01, base + dir * 0.035 * HS, base + dir * 0.075 * HS], [0.022 * HS, 0.014 * HS, 0.002], hr, {"sides": 5, "per": 1})
		"fringe_bald":
			# Bald on top with a ring of hair round the back and sides.
			sc.loft([hp(0, 0.07, -0.02), hp(0, 0.14, -0.02)], [Vector3(0.096, 0.1, 0.11), Vector3(0.094, 0.098, 0.108)], hr,
				{"sides": 16, "per": 1, "up": Vector3.FORWARD, "cap0": false, "cap1": false})
		"silver_long":
			_cap(hr)
			sc.loft([hp(0, -0.05, -0.08), hp(0, 0.08, -0.085), hp(0, 0.2, -0.04)], [Vector3(0.1, 0.025, 0.035), Vector3(0.1, 0.05, 0.05), Vector3(0.07, 0.04, 0.03)], hr,
				{"sides": 12, "per": 2, "up": Vector3.FORWARD})


func _beard(style: String, hr: int) -> void:
	var sc := k.s
	var jaw: float = {"dwarf": 1.1, "elf": 0.86, "smallfolk": 0.9}.get(race, 1.0)
	# The beard grows along the jaw from one sideburn round the chin to the other, under the
	# lips, so the mouth still shows; a moustache sits over the top lip.
	var line := [Vector3(-0.087, 0.1, 0.004), Vector3(-0.081, 0.062, 0.034), Vector3(-0.064, 0.026, 0.064), Vector3(-0.036, 0.006, 0.083),
		Vector3(0, -0.002, 0.09), Vector3(0.036, 0.006, 0.083), Vector3(0.064, 0.026, 0.064), Vector3(0.081, 0.062, 0.034), Vector3(0.087, 0.1, 0.004)]
	var thick := {"short": 0.55, "full": 1.0, "long": 1.0, "braided": 1.0}.get(style, 0.0) as float
	if thick > 0.0:
		var pts: Array = []; var rr: Array = []
		for i in line.size():
			var q: Vector3 = line[i]
			var mid := 1.0 - absf(i - 4.0) / 4.0
			pts.append(hp(q.x * jaw, q.y, q.z)); rr.append((0.011 + 0.017 * mid) * thick * HS)
		sc.tube(pts, rr, hr, {"sides": 8, "per": 2, "lump": 0.05})
		sc.tube([hp(-0.042, 0.048, 0.092), hp(-0.02, 0.06, 0.106), hp(0, 0.063, 0.109), hp(0.02, 0.06, 0.106), hp(0.042, 0.048, 0.092)],
			[0.005 * HS, 0.009 * HS, 0.01 * HS, 0.009 * HS, 0.005 * HS], hr, {"sides": 6, "per": 2})
	match style:
		"full":
			sc.blob(hp(0, -0.012, 0.074), Vector3(0.05 * jaw, 0.04, 0.038) * HS, hr, {"lat": 6, "lon": 12, "lump": 0.06})
		"long", "braided":
			var length := 0.17 if style == "long" else 0.13
			sc.loft([hp(0, 0.02, 0.07), hp(0, -0.03, 0.08), hp(0, -0.03 - length * 0.5, 0.075), hp(0, -0.03 - length, 0.06)],
				[Vector3(0.062 * jaw, 0.035, 0.03), Vector3(0.058 * jaw, 0.04, 0.035), Vector3(0.042, 0.03, 0.028), Vector3(0.012, 0.01, 0.01)] , hr,
				{"sides": 12, "per": 2, "up": Vector3.FORWARD, "lump": 0.06, "cap0": false})
			if style == "braided":
				for i in 4:
					sc.blob(hp(0, -0.17 - i * 0.03, 0.058 - i * 0.004), Vector3(0.018, 0.02, 0.018) * (1.0 - i * 0.12) * HS, hr, {"lat": 4, "lon": 7})
				var ring := k.s.add_painter(func (p, n, v, w): return Color(0.8, 0.72, 0.5))
				sc.tube([hp(-0.02, -0.162, 0.058), hp(0, -0.157, 0.076), hp(0.02, -0.162, 0.058)], [0.006, 0.006, 0.006], ring, {"sides": 5, "per": 1})
		"goatee":
			sc.blob(hp(0, 0.012, 0.088), Vector3(0.024, 0.032, 0.02) * HS, hr, {"lat": 5, "lon": 8})
			sc.tube([hp(-0.03, 0.054, 0.098), hp(0, 0.062, 0.109), hp(0.03, 0.054, 0.098)], [0.005 * HS, 0.008 * HS, 0.005 * HS], hr, {"sides": 6, "per": 2})
			sc.tube([hp(-0.03, 0.054, 0.098), hp(-0.022, 0.03, 0.094), hp(-0.012, 0.016, 0.092)], [0.005 * HS, 0.006 * HS, 0.006 * HS], hr, {"sides": 5, "per": 1})
			sc.tube([hp(0.03, 0.054, 0.098), hp(0.022, 0.03, 0.094), hp(0.012, 0.016, 0.092)], [0.005 * HS, 0.006 * HS, 0.006 * HS], hr, {"sides": 5, "per": 1})
		"moustache":
			sc.tube([hp(-0.05, 0.042, 0.09), hp(-0.022, 0.06, 0.106), hp(0, 0.063, 0.109), hp(0.022, 0.06, 0.106), hp(0.05, 0.042, 0.09)], [0.004 * HS, 0.01 * HS, 0.011 * HS, 0.01 * HS, 0.004 * HS], hr, {"sides": 6, "per": 2})


func _hat(style: String, slots: Dictionary) -> void:
	var sc := k.s
	var p1 := sc.add_painter(func (p, n, v, w): return Color(1, 1, 1) * (0.92 + 0.08 * Sculpt.noise(p * 40.0)))
	var p2 := sc.add_painter(func (p, n, v, w): return Color(0.85, 0.85, 0.85))
	match style:
		"straw":
			var straw := sc.add_painter(func (p, n, v, w): return Color("#d8c07a") * (0.85 + 0.15 * sin(atan2(p.x, p.z) * 60.0)))
			slots[straw] = -1; slots[p2] = TRIM
			sc.lathe(hp(0, 0.185, -0.01), [Vector2(0.001, 0.07), Vector2(0.085, 0.065), Vector2(0.1, 0.0), Vector2(0.105, -0.005), Vector2(0.19, -0.025), Vector2(0.2, -0.035), Vector2(0.18, -0.03), Vector2(0.1, -0.01)], straw, {"sides": 18})
			sc.tube(_ring(hp(0, 0.19, -0.01), 0.104, 0.1), _rad(17, 0.011), p2, {"sides": 4, "per": 1, "cap0": false, "cap1": false})
		"coif", "kerchief":
			slots[p1] = CLOTH_C
			sc.blob(hp(0, 0.15, -0.025), Vector3(0.102, 0.105, 0.118), p1, {"lat": 8, "lon": 14})
			if style == "kerchief":
				sc.tube([hp(0, 0.14, -0.13), hp(0, 0.09, -0.15), hp(0.01, 0.04, -0.14)], [0.02, 0.016, 0.004], p1, {"sides": 6, "per": 2, "flat": 0.4, "side": Vector3(1, 0, 0)})
		"flat_cap":
			slots[p1] = CLOTH_C
			sc.blob(hp(0, 0.19, -0.015), Vector3(0.105, 0.05, 0.118), p1, {"lat": 6, "lon": 14})
			sc.blob(hp(0, 0.185, 0.09), Vector3(0.08, 0.01, 0.05), p1, {"lat": 3, "lon": 10})
		"baker":
			slots[p1] = CLOTH_A
			sc.lathe(hp(0, 0.165, -0.01), [Vector2(0.001, 0.14), Vector2(0.09, 0.13), Vector2(0.115, 0.1), Vector2(0.11, 0.06), Vector2(0.1, 0.02), Vector2(0.1, 0.0)], p1, {"sides": 16})
		"wizard":
			slots[p1] = CLOTH_C; slots[p2] = TRIM
			var tip := hp(0.05, 0.52, -0.12)
			sc.tube([hp(0, 0.17, -0.01), hp(0, 0.3, -0.03), hp(0.02, 0.42, -0.07), tip], [0.105, 0.07, 0.04, 0.004], p1, {"sides": 14, "per": 2})
			sc.lathe(hp(0, 0.17, -0.01), [Vector2(0.1, 0.012), Vector2(0.2, -0.008), Vector2(0.21, -0.016), Vector2(0.1, -0.002)], p1, {"sides": 18})
			sc.tube(_ring(hp(0, 0.18, -0.01), 0.104, 0.1), _rad(17, 0.012), p2, {"sides": 4, "per": 1, "cap0": false, "cap1": false})
		"hood":
			slots[p1] = CLOTH_C
			# A deep hood drawn up over the head, open at the face, with a soft point at the back.
			# The crown sits back so the face comes through it; a rolled hem rings the opening.
			var hc := Vector3(0, 0.13, -0.045); var hr := Vector3(0.116, 0.132, 0.125)
			sc.blob(hp(hc.x, hc.y, hc.z), hr * HS, p1, {"lat": 10, "lon": 18})
			sc.tube([hp(0, 0.2, -0.1), hp(0, 0.21, -0.17), hp(0, 0.16, -0.21)], [0.05 * HS, 0.035 * HS, 0.006], p1, {"sides": 8, "per": 2})
			var hem: Array = []
			for i in 17:
				var a := TAU * i / 16.0
				var x := sin(a) * 0.078; var y := 0.1 + cos(a) * 0.104
				var d := 1.0 - pow(x / hr.x, 2.0) - pow((y - hc.y) / hr.y, 2.0)
				hem.append(hp(x * 1.04, y, hc.z + hr.z * sqrt(maxf(d, 0.0)) + 0.004))
			sc.tube(hem, _rad(17, 0.014 * HS), p1, {"sides": 6, "per": 1, "cap0": false, "cap1": false})
		"scrapper_mask", "dissonance_mask":
			_gang_mask(style == "dissonance_mask")
		"rag_cap", "rag_band":
			_rag(style == "rag_cap", slots)
		"spikes", "swept_spikes":
			var hr := sc.add_painter(func (p, n, v, w): return Color(1, 1, 1) * (0.75 + 0.25 * v))
			slots[hr] = HAIR
			_spikes(style == "swept_spikes", hr)
		"pointed_hood":
			var hood := sc.add_painter(func (p, n, v, w): return Color(1, 1, 1) * (0.9 + 0.08 * Sculpt.noise(p * 30.0)))
			slots[hood] = CLOTH_C
			# A tall pointed hood, cut in flat planes, framing the mask.
			var ys := [0.0, 0.08, 0.15, 0.22, 0.3, 0.39, 0.47]
			var secs := [Vector3(0.1, 0.105, 0.08), Vector3(0.118, 0.12, 0.078), Vector3(0.124, 0.122, 0.062), Vector3(0.116, 0.114, 0.036), Vector3(0.086, 0.086, 0.028), Vector3(0.048, 0.05, 0.018), Vector3(0.012, 0.014, 0.008)]
			var pts: Array = []; var ss: Array = []
			for i in ys.size():
				var y: float = ys[i]
				pts.append(hp(0, y, -0.012 - 0.09 * pow(maxf(y - 0.2, 0.0) / 0.27, 1.6))); ss.append((secs[i] as Vector3) * HS)
			sc.loft(pts, ss, hood, {"sides": 10, "per": 1, "up": Vector3.FORWARD, "shape": 2.1, "cap0": false, "cap_len": 0.3, "facets": true})
		"helmet":
			var steel := sc.add_painter(func (p, n, v, w): return Color(1, 1, 1) * (0.9 + 0.1 * clampf(n.y, 0.0, 1.0)))
			slots[steel] = METAL
			# A kettle helm: rounded crown and a broad brim.
			sc.blob(hp(0, 0.16, -0.015), Vector3(0.108, 0.1, 0.118), steel, {"lat": 8, "lon": 14})
			sc.lathe(hp(0, 0.13, -0.015), [Vector2(0.1, 0.01), Vector2(0.17, -0.025), Vector2(0.175, -0.035), Vector2(0.1, -0.005)], steel, {"sides": 18})
			sc.tube([hp(0, 0.255, -0.13), hp(0, 0.27, 0.0), hp(0, 0.255, 0.11)], [0.008, 0.01, 0.008], steel, {"sides": 5, "per": 2})


## The gang mask, after the original: a tall shield-shaped plate cut in flat facets with a
## ridge down the middle, split light grey and black (the leader's all black with an iron jaw
## guard), a white slit eye ringed in black on the light side and the red sound-wave on the
## dark side where the other eye would be.
func _gang_mask(leader: bool) -> void:
	var sc := k.s
	var light := Color(0.76, 0.76, 0.74); var dark := Color(0.075, 0.075, 0.085)
	var plate := sc.add_painter(func (p, n, v, w):
		var x: float = (p - k.p("Head")).x
		return dark if (x > 0.0 or leader) else light)
	# Rows: height, half width, how far forward the middle stands.
	var my := [-0.045, -0.01, 0.03, 0.07, 0.11, 0.15, 0.19, 0.23, 0.262]
	var mw := [0.012, 0.044, 0.07, 0.086, 0.094, 0.096, 0.092, 0.08, 0.056]
	var mz := [0.07, 0.093, 0.112, 0.124, 0.128, 0.125, 0.114, 0.093, 0.068]
	var cols := [-1.0, -0.66, -0.33, 0.0, 0.33, 0.66, 1.0]
	var at := func (u: float, y: float, lift: float) -> Vector3:
		var i := 0
		while i < my.size() - 2 and y > float(my[i + 1]): i += 1
		var t := clampf((y - float(my[i])) / (float(my[i + 1]) - float(my[i])), 0.0, 1.0)
		var hw := lerpf(mw[i], mw[i + 1], t); var zc := lerpf(mz[i], mz[i + 1], t)
		return hp(u * hw, y, zc - 0.045 * pow(absf(u), 1.7) - 0.012 * absf(u) + lift)
	var xy := func (x: float, y: float, lift: float) -> Vector3:
		var i := 0
		while i < my.size() - 2 and y > float(my[i + 1]): i += 1
		var t := clampf((y - float(my[i])) / (float(my[i + 1]) - float(my[i])), 0.0, 1.0)
		return at.call(x / lerpf(mw[i], mw[i + 1], t), y, lift)
	var rows: Array = []
	for r in my.size():
		var row: Array = []
		for u in cols: row.append(at.call(u, my[r], 0.0))
		rows.append(row)
	sc.plate(rows, 0.008 * HS, plate, {"out": Vector3(0, 0, 1), "facets": true, "flat_paint": true})
	# The slit eye: a white bar in a black rim, slanting down towards the nose.
	var rim := sc.add_painter(func (p, n, v, w): return Color(0.02, 0.02, 0.02))
	var white := sc.add_painter(func (p, n, v, w): return Color(0.97, 0.97, 0.95))
	var ex := -0.047; var ey := 0.123
	var bar := func (half_w: float, half_h: float, lift: float) -> Array:
		var slant := 0.0055
		return [[xy.call(ex - half_w, ey - half_h + slant, lift), xy.call(ex + half_w, ey - half_h - slant, lift)],
			[xy.call(ex - half_w, ey + half_h + slant, lift), xy.call(ex + half_w, ey + half_h - slant, lift)]]
	sc.plate(bar.call(0.027, 0.012, 0.004 * HS), 0.004 * HS, rim, {"out": Vector3(0, 0, 1), "facets": true})
	sc.plate(bar.call(0.019, 0.0055, 0.0065 * HS), 0.003 * HS, white, {"out": Vector3(0, 0, 1), "facets": true})
	# The sound wave in red.
	var red := sc.add_painter(func (p, n, v, w): return Color(0.9, 0.07, 0.07))
	var xs := [0.01, 0.022, 0.031, 0.042, 0.053, 0.063, 0.072, 0.086]
	var dy := [0.0, 0.0, 0.022, -0.02, 0.028, -0.014, 0.008, 0.0]
	var wave: Array = []; var wr: Array = []
	for i in xs.size():
		wave.append(xy.call(xs[i], ey + float(dy[i]), 0.004 * HS)); wr.append(0.0042 * HS)
	sc.tube(wave, wr, red, {"sides": 4, "per": 1})
	if leader:
		# An iron jaw guard with three breathing slots.
		var iron := sc.add_painter(func (p, n, v, w): return Color(0.36, 0.36, 0.39) * (0.9 + 0.1 * clampf(n.y + 0.5, 0.0, 1.0)))
		var jaw: Array = []
		for y in [-0.05, -0.012, 0.03]:
			var row: Array = []
			for u in [-0.9, -0.45, 0.0, 0.45, 0.9]: row.append(at.call(u, y, 0.006 * HS))
			jaw.append(row)
		sc.plate(jaw, 0.008 * HS, iron, {"out": Vector3(0, 0, 1), "facets": true})
		for x in [-0.022, 0.0, 0.022]:
			sc.plate([[xy.call(x - 0.004, -0.01, 0.016 * HS), xy.call(x + 0.004, -0.01, 0.016 * HS)], [xy.call(x - 0.004, 0.018, 0.016 * HS), xy.call(x + 0.004, 0.018, 0.016 * HS)]], 0.003 * HS, rim, {"out": Vector3(0, 0, 1), "facets": true})


## The gang's red rag: a cap tied over the crown (the scout) or a band round the brow (the
## bruiser), knotted over the right ear with the ends flying.
func _rag(cap: bool, slots: Dictionary) -> void:
	var sc := k.s
	var rag := sc.add_painter(func (p, n, v, w): return Color(1, 1, 1) * (0.88 + 0.1 * Sculpt.noise(p * 40.0)))
	slots[rag] = TRIM
	if cap:
		sc.blob(hp(0, 0.178, -0.012), Vector3(0.106, 0.07, 0.116) * HS, rag, {"lat": 6, "lon": 12, "facets": true})
	var band: Array = []; var br: Array = []
	for i in 17:
		var a := TAU * i / 16.0
		band.append(hp(sin(a) * 0.1, 0.158 - 0.012 * cos(a), -0.005 + cos(a) * 0.112 - maxf(cos(a), 0.0) * 0.035)); br.append(0.013 * HS)
	sc.tube(band, br, rag, {"sides": 4, "per": 1, "flat": 0.4, "side": Vector3.UP, "cap0": false, "cap1": false})
	var knot := hp(-0.104, 0.16, -0.035)
	sc.blob(knot, Vector3(0.02, 0.018, 0.022) * HS, rag, {"lat": 4, "lon": 8, "facets": true})
	# Two flying ends: flat triangles out from the knot.
	for e in [[Vector3(-0.135, 0.09, -0.15), Vector3(-0.115, 0.075, -0.175)], [Vector3(-0.125, 0.025, -0.11), Vector3(-0.1, 0.005, -0.14)]]:
		var a: Vector3 = e[0]; var b: Vector3 = e[1]
		var rows := [[knot + Vector3(0, -0.012, 0.012) * HS, knot + Vector3(0, 0.012, -0.012) * HS], [hp(a.x, a.y, a.z), hp(b.x, b.y, b.z)]]
		sc.plate(rows, 0.006 * HS, rag, {"out": Vector3(-1, 0, 0), "facets": true})


## Spiky hair: a crest of stiff spikes down the middle of the head (the bruiser), or long
## spikes swept back from the brow (the Dissonance).
func _spikes(swept: bool, hr: int) -> void:
	var sc := k.s
	var c := hp(0, 0.125, -0.005)
	var n := 11 if swept else 9
	for i in n:
		var t := i / float(n - 1)
		var ang := lerpf(0.95 if not swept else 0.75, 2.55, t)
		var base := c + Vector3(0, sin(ang) * 0.1, cos(ang) * 0.104) * HS
		var out := (base - c).normalized()
		var length := (0.085 + 0.06 * sin(t * PI)) * HS
		var dir := out
		if swept:
			var lane := float(i % 3 - 1)
			var off := lane * 0.042 * HS
			base += Vector3(off, -absf(lane) * 0.012 * HS, 0)
			dir = (out + Vector3(lane * 0.55, 0.3, -1.25)).normalized()
			length *= 1.45 - 0.25 * absf(lane)
			sc.tube([base - out * 0.01, base + dir * length * 0.5 + Vector3(0, 0.01, 0), base + dir * length], [0.026 * HS, 0.014 * HS, 0.001], hr, {"sides": 4, "per": 1, "facets": true})
		else:
			dir = (out + Vector3(0, 0.15, -0.25)).normalized()
			sc.tube([base - out * 0.01, base + dir * length], [0.03 * HS, 0.001], hr, {"sides": 4, "per": 1, "facets": true})
	if not swept:
		# Shorter side spikes so the crest is a strip, not a fin.
		for side in [-1.0, 1.0]:
			for i in 5:
				var ang := lerpf(1.15, 2.3, i / 4.0)
				var base := c + Vector3(side * 0.03, sin(ang) * 0.098, cos(ang) * 0.1) * HS
				var out := (base - c).normalized()
				var dir := (out + Vector3(side * 0.6, 0.1, -0.2)).normalized()
				sc.tube([base - out * 0.01, base + dir * 0.05 * HS], [0.02 * HS, 0.001], hr, {"sides": 4, "per": 1, "facets": true})


func _ring(c: Vector3, rx: float, rz: float) -> Array:
	var out: Array = []
	for i in 17:
		var a := TAU * i / 16.0
		out.append(c + Vector3(sin(a) * rx, 0, cos(a) * rz) * HS)
	return out


func _rad(n: int, r: float) -> Array:
	var out: Array = []
	for i in n: out.append(r)
	return out
