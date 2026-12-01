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

var k: Kit
var race := "human"
var female := false
var R: Dictionary = {}
## Widths and head size for this person.
var W := 1.0
var HS := 1.0
var eye_color := Color("#4a3322")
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
	k = Kit.new()
	k.setup(female, R)
	W = float(R.width) * (0.9 if female else 1.0) * float(spec.get("bulk", 1.0))
	HS = float(R.head) * 1.12
	eye_color = spec.get("eyes", Color("#4a3322"))


## Torso from the crotch to the base of the neck. `paint` gives the clothing over it.
func torso(paint: int, extra := 0.0) -> void:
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
	var pts: Array = []; var secs: Array = []
	for r in rows:
		pts.append(r[0]); secs.append(Vector3(float(r[1]) * W + e, float(r[2]) * W + e, float(r[3]) * W + e))
	k.on("chain", ["Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck_01"], 0.07)
	k.s.loft(pts, secs, paint, {"sides": 22, "per": 3, "up": Vector3.FORWARD, "shape": 2.15, "cap_len": 0.4})


## Neck: a short column into the head.
func neck(paint: int) -> void:
	var nk := k.p("Neck_01"); var hd := k.p("Head")
	k.on("chain", ["Neck_01", "Head"], 0.03)
	var r := 0.05 * W * (1.25 if race == "orc" else 1.0)
	k.s.tube([nk + Vector3(0, -0.02, -0.005), hd + Vector3(0, 0.03 * HS, 0.005)], [r, r * 0.92], paint, {"sides": 10, "per": 1, "cap0": false})


## One arm from the shoulder to the wrist; sleeve painting decides cloth or skin.
func arm(side: float, paint: int, sleeve_r := 1.0) -> void:
	var sx := "L" if side > 0 else "R"
	var sh := k.p("Upperarm_" + sx); var el := k.p("Lowerarm_" + sx); var wr := k.p("Hand_" + sx)
	var muscle := W * (0.85 if female else 1.0)
	var cl := k.p("Clavicle_" + sx)
	k.on("chain", ["Clavicle_" + sx, "Upperarm_" + sx, "Lowerarm_" + sx, "Hand_" + sx], 0.045)
	k.s.tube([cl.lerp(sh, 0.45) + Vector3(0, -0.012, 0), sh + Vector3(-side * 0.01, -0.004, 0), sh.lerp(el, 0.45), el, el.lerp(wr, 0.35), wr + Vector3(-side * 0.01, 0, 0)],
		[0.066 * muscle * sleeve_r] + 		[0.058 * muscle * sleeve_r, 0.05 * muscle * sleeve_r, 0.04 * muscle * sleeve_r, 0.042 * muscle * sleeve_r, 0.03 * muscle * sleeve_r], paint, {"sides": 10, "per": 2, "cap0": false, "cap1": false})


## A hand: palm, a mitten of four fingers along the index bones, and a thumb.
func hand(side: float, paint: int) -> void:
	var sx := "L" if side > 0 else "R"
	var wr := k.p("Hand_" + sx); var i1 := k.p("Index_01_" + sx); var i3 := k.p("Index_03_" + sx); var r1 := k.p("Ring_01_" + sx)
	var t1 := k.p("Thumb_01_" + sx); var t3 := k.p("Thumb_03_" + sx)
	var hk := float(R.hands)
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
	dress(outfit)
	neck(sk)
	head(sk)
	brows(1.3 if race in ["dwarf", "orc"] else 1.0)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/townsfolk.gdshader")
	var body := k.mesh(mat)
	Sculpt.adaptive = true
	var title := "%s_%s_%s" % [race, "f" if female else "m", outfit]
	return k.scene(body, title, {"townsfolk": {"race": race, "female": female, "outfit": outfit, "head_scale": HS}, "geometry_revision": "townsfolk-1"})


## Role outfits, each a recipe for dress(). Keys:
##   coat: slot of the outer garment on the torso (or -1 for just the shirt)
##   open: how wide the coat's front opening is (shows the shirt)
##   sleeve: how far the shirt sleeve reaches (0.3 short .. 0.95 full); coat_sleeve the same for the coat
##   lower: "trousers" or "skirt"; tails: how far the outer garment hangs (0 none, 0.4 hip, 0.6 thigh, 0.8 knee, 1 ankle)
##   boots: shin height of the boots (0 shoes); apron: "leather"/"linen"; tabard; mantle; strap; sash; quilted
const OUTFITS := {
	"work": {"m": {"coat": CLOTH_C, "open": 0.0, "sleeve": 0.86, "lower": "trousers", "tails": 0.55, "boots": 0.5, "belt": LEATHER},
		"f": {"coat": CLOTH_C, "bodice": true, "sleeve": 0.84, "lower": "skirt", "boots": 0.1, "belt": TRIM}},
	"smith": {"m": {"coat": -1, "sleeve": 0.5, "lower": "trousers", "boots": 0.55, "apron": "leather", "belt": LEATHER, "gloves": true},
		"f": {"coat": -1, "sleeve": 0.5, "lower": "skirt", "boots": 0.2, "apron": "leather", "belt": LEATHER, "gloves": true}},
	"apron": {"m": {"coat": -1, "sleeve": 0.62, "lower": "trousers", "boots": 0.3, "apron": "linen", "belt": -1, "neckerchief": true},
		"f": {"coat": CLOTH_C, "bodice": true, "sleeve": 0.62, "lower": "skirt", "boots": 0.1, "apron": "linen"}},
	"merchant": {"m": {"coat": CLOTH_C, "open": 0.07, "sleeve": 0.95, "coat_sleeve": 0.86, "lower": "trousers", "tails": 0.82, "boots": 0.45, "sash": TRIM, "strap": true},
		"f": {"coat": CLOTH_C, "open": 0.05, "sleeve": 0.95, "coat_sleeve": 0.8, "lower": "skirt", "tails": 0.0, "boots": 0.1, "stole": CLOTH_B, "sash": TRIM}},
	"robe": {"m": {"coat": CLOTH_A, "open": 0.0, "sleeve": 0.97, "wide": true, "lower": "robe", "boots": 0.0, "sash": TRIM, "stole": CLOTH_C},
		"f": {"coat": CLOTH_A, "open": 0.0, "sleeve": 0.97, "wide": true, "lower": "robe", "boots": 0.0, "sash": TRIM, "mantle": CLOTH_C}},
	"guard": {"m": {"coat": CLOTH_A, "open": 0.0, "sleeve": 0.95, "quilted": true, "lower": "trousers", "tails": 0.62, "boots": 0.7, "tabard": CLOTH_C, "belt": LEATHER, "pauldrons": true, "bracers": true},
		"f": {"coat": CLOTH_A, "open": 0.0, "sleeve": 0.95, "quilted": true, "lower": "trousers", "tails": 0.62, "boots": 0.7, "tabard": CLOTH_C, "belt": LEATHER, "pauldrons": true, "bracers": true}},
	"traveller": {"m": {"coat": CLOTH_C, "open": 0.0, "sleeve": 0.9, "lower": "trousers", "tails": 0.5, "boots": 0.75, "belt": LEATHER, "cowl": CLOTH_B, "hood": true, "strap": true},
		"f": {"coat": CLOTH_C, "open": 0.0, "sleeve": 0.9, "lower": "trousers", "tails": 0.55, "boots": 0.75, "belt": LEATHER, "cowl": CLOTH_B, "hood": true, "strap": true}},
	# The Scrapper bandits and their leader. Black and red gang colours, purple trim.
	"scrapper_scout": {"m": {"coat": CLOTH_C, "open": 0.05, "sleeve": 0.9, "coat_sleeve": 0.7, "lower": "trousers", "tails": 0.42, "boots": 0.75, "belt": LEATHER, "scarf": TRIM, "gloves": true, "wraps": true, "strap": true}},
	"scrapper_bruiser": {"m": {"coat": CLOTH_C, "open": 0.035, "sleeve": 0.55, "quilted": true, "lower": "trousers", "tails": 0.22, "bandolier": true, "boots": 0.8, "belt": LEATHER, "pauldrons": true, "bracers": true, "gloves": true, "bulk": 1.3}},
	"scrapper_slinger": {"m": {"coat": CLOTH_C, "open": 0.06, "sleeve": 0.92, "coat_sleeve": 0.85, "lower": "trousers", "tails": 0.85, "boots": 0.7, "belt": LEATHER, "bandolier": true, "gloves": true, "scarf": TRIM}},
	"dissonance": {"m": {"coat": CLOTH_C, "open": 0.08, "sleeve": 0.95, "coat_sleeve": 0.88, "lower": "trousers", "tails": 1.0, "boots": 0.8, "sash": METAL, "high_collar": true, "gloves": true, "glow_seams": true, "bulk": 1.08}},
}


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
		var r := Vector2(p.x, (p.z - nk.z) * 1.15).length()
		var scoop := (0.065 if female else 0.012) * smoothstep(-0.02, 0.06, p.z - nk.z)
		var sk := smoothstep(nk.y - scoop - 0.03, nk.y - scoop - 0.015, p.y) * smoothstep((0.12 if female else 0.085) * W, (0.1 if female else 0.07) * W, r)
		sk = maxf(sk, smoothstep(nk.y + 0.0, nk.y + 0.01, p.y))
		var low := smoothstep(waist + 0.01, waist - 0.01, p.y) if str(o.get("lower", "")) == "trousers" else 0.0
		var outer := 0.0
		if bodice:
			outer = smoothstep(waist - 0.03, waist - 0.01, p.y) * (1.0 - smoothstep(nk.y - 0.13, nk.y - 0.11, p.y))
		elif coat >= 0:
			# The opening widens towards the neck, showing the shirt in a V.
			var gap := open * smoothstep(waist - 0.1, nk.y, p.y)
			outer = 1.0 - smoothstep(gap - 0.006, gap + 0.006, -absf(p.x) + gap * 2.0) * float(p.z > 0.0) * float(open > 0.0)
		var mix := {}
		var cloth_part := 1.0 - sk
		mix[SKIN] = sk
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
		elif gloves and along > 0.8: end_slot = LEATHER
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
	if race == "smallfolk": o.boots = 0.0; o.bare_feet = true
	var sk := skin()
	var waist := k.p("Spine_01").y
	var ankle := k.p("Foot_L").y
	var knee := k.p("Calf_L").y
	var hip_y := k.p("Thigh_L").y
	torso(garment(o), 0.012 if o.get("quilted", false) else 0.0)
	var lower: String = o.get("lower", "trousers")
	for side in [-1.0, 1.0]:
		arm(side, banded_sleeve(side, o), 1.1 if o.get("quilted", false) else 1.0)
		hand(side, slot(LEATHER) if o.get("gloves", false) else sk)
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
	if o.get("neckerchief", false): collar(TRIM, 0.066, 0.016, 0.03)
	elif not female and lower != "robe" and not o.get("quilted", false): collar(CLOTH_A)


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
	match kind:
		"hair": _hair(style, hr)
		"beard": _beard(style, hr)
		"hat": _hat(style, slots)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/townsfolk.gdshader")
	var out := Kit.rigid_mesh(sc, slots, k.G["Head"], mat)
	Sculpt.adaptive = true
	return out


## The basic cap of hair over the crown, back and sides, leaving the face clear.
func _cap(hr: int, fullness := 1.0, low := 0.0) -> void:
	var sc := k.s
	sc.blob(hp(0, 0.142 - low * 0.02, -0.022), Vector3(0.097, 0.102, 0.113) * fullness * HS, hr, {"lat": 12, "lon": 20, "lump": 0.04})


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
			# Hair falls behind the shoulders in a soft curtain.
			sc.loft([hp(0, -0.12, -0.075), hp(0, 0.0, -0.085), hp(0, 0.1, -0.075), hp(0, 0.2, -0.04)],
				[Vector3(0.11, 0.025, 0.03), Vector3(0.105, 0.03, 0.04), Vector3(0.1, 0.06, 0.05), Vector3(0.07, 0.04, 0.03)], hr,
				{"sides": 12, "per": 2, "up": Vector3.FORWARD, "shape": 2.2, "lump": 0.12 if style == "waves" else 0.0})
			for side in [-1.0, 1.0]:
				sc.tube([hp(side * 0.08, 0.17, 0.02), hp(side * 0.095, 0.08, 0.0), hp(side * 0.1, -0.03, -0.02)], [0.022, 0.024, 0.016], hr, {"sides": 8, "per": 2, "flat": 0.6, "side": Vector3(side, 0, 0)})
		"bun":
			_cap(hr, 0.98)
			sc.blob(hp(0, 0.2, -0.1), Vector3(0.048, 0.044, 0.044), hr, {"lat": 6, "lon": 10, "lump": 0.1})
		"low_bun":
			_cap(hr, 0.98)
			sc.blob(hp(0, 0.07, -0.12), Vector3(0.05, 0.042, 0.04), hr, {"lat": 6, "lon": 10, "lump": 0.1})
		"ponytail":
			_cap(hr, 0.98)
			sc.blob(hp(0, 0.15, -0.115), Vector3(0.024, 0.024, 0.02), hr, {"lat": 4, "lon": 8})
			sc.tube([hp(0, 0.15, -0.12), hp(0, 0.09, -0.15), hp(0, -0.02, -0.14), hp(0, -0.1, -0.12)], [0.026, 0.032, 0.026, 0.006], hr, {"sides": 8, "per": 2})
		"braids":
			_cap(hr, 0.99)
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
	match style:
		"full", "braided", "long":
			var length: float = {"full": 0.07, "long": 0.17, "braided": 0.2}[style]
			# Covers the jaw from ear to ear and hangs below the chin.
			sc.loft([hp(0, 0.03 - length, 0.06), hp(0, 0.0, 0.07), hp(0, 0.04, 0.065), hp(0, 0.075, 0.05)],
				[Vector3(0.035, 0.03, 0.02), Vector3(0.065, 0.045, 0.045), Vector3(0.08, 0.05, 0.06), Vector3(0.088, 0.04, 0.07)], hr,
				{"sides": 14, "per": 2, "up": Vector3.FORWARD, "lump": 0.08})
			sc.tube([hp(-0.035, 0.062, 0.104), hp(0, 0.066, 0.115), hp(0.035, 0.062, 0.104)], [0.01, 0.012, 0.01], hr, {"sides": 6, "per": 2})
			if style == "braided":
				for i in 4:
					sc.blob(hp(0, -0.17 - i * 0.03, 0.06 - i * 0.004), Vector3(0.018, 0.02, 0.018) * (1.0 - i * 0.12), hr, {"lat": 4, "lon": 7})
				var ring := k.s.add_painter(func (p, n, v, w): return Color(1, 1, 1))
				sc.tube([hp(-0.02, -0.165, 0.06), hp(0, -0.16, 0.08), hp(0.02, -0.165, 0.06)], [0.006, 0.006, 0.006], ring, {"sides": 5, "per": 1})
		"short":
			sc.loft([hp(0, 0.012, 0.07), hp(0, 0.04, 0.07), hp(0, 0.075, 0.05)], [Vector3(0.05, 0.035, 0.035), Vector3(0.075, 0.045, 0.06), Vector3(0.087, 0.035, 0.068)], hr,
				{"sides": 14, "per": 2, "up": Vector3.FORWARD})
		"goatee":
			sc.blob(hp(0, 0.025, 0.09), Vector3(0.025, 0.03, 0.022), hr, {"lat": 5, "lon": 8})
			sc.tube([hp(-0.03, 0.06, 0.1), hp(0, 0.065, 0.114), hp(0.03, 0.06, 0.1)], [0.006, 0.008, 0.006], hr, {"sides": 6, "per": 2})
		"moustache":
			sc.tube([hp(-0.045, 0.048, 0.095), hp(-0.02, 0.063, 0.111), hp(0, 0.066, 0.114), hp(0.02, 0.063, 0.111), hp(0.045, 0.048, 0.095)], [0.004, 0.01, 0.01, 0.01, 0.004], hr, {"sides": 6, "per": 2})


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
			# The gang mask: a face plate split white and black down the nose, a ridge over the
			# nose, dark eye holes (the black side's ringed in red) and a red sound wave across the
			# mouth. The leader's is all bone white with purple.
			var leader := style == "dissonance_mask"
			var ink_c := Color(0.8, 0.45, 1.0) if leader else Color(0.85, 0.08, 0.08)
			var plate := sc.add_painter(func (p, n, v, w):
				var x: float = (p - k.p("Head")).x
				return Color(0.92, 0.9, 0.86) if (x > 0.0 or leader) else Color(0.08, 0.08, 0.09))
			var hole := sc.add_painter(func (p, n, v, w): return Color(0.02, 0.02, 0.02))
			var ink := sc.add_painter(func (p, n, v, w): return ink_c)
			slots[plate] = -1; slots[hole] = -1; slots[ink] = -1
			# Sections are (half width, depth behind the centre line, depth in front of it): a shell
			# standing just proud of the face and thin behind it.
			var ys := [0.0, 0.03, 0.06, 0.085, 0.11, 0.14, 0.17]
			var secs := [Vector3(0.044, 0.01, 0.05), Vector3(0.071, 0.012, 0.076), Vector3(0.084, 0.012, 0.088), Vector3(0.091, 0.012, 0.092),
				Vector3(0.094, 0.012, 0.094), Vector3(0.094, 0.012, 0.096), Vector3(0.08, 0.01, 0.08)]
			var pts: Array = []; var ss: Array = []
			for i in ys.size():
				pts.append(hp(0, float(ys[i]), 0.024)); ss.append((secs[i] as Vector3) * HS)
			sc.loft(pts, ss, plate, {"sides": 24, "per": 2, "up": Vector3.FORWARD, "shape": 2.3, "cap_len": 0.4})
			# Where the plate's front surface is, for things laid on it.
			var surf := func (x: float, y: float, lift: float) -> Vector3:
				var i := 0
				while i < ys.size() - 2 and y > float(ys[i + 1]): i += 1
				var t := clampf((y - float(ys[i])) / (float(ys[i + 1]) - float(ys[i])), 0.0, 1.0)
				var sec: Vector3 = (secs[i] as Vector3).lerp(secs[i + 1], t)
				var cs := pow(clampf(absf(x) / sec.x, 0.0, 1.0), 1.15)
				return hp(x, y, 0.024 + sec.z * pow(sqrt(maxf(1.0 - cs * cs, 0.0)), 0.87) + lift)
			# The nose ridge, over the nose beneath.
			sc.tube([surf.call(0.0, 0.128, -0.004), hp(0, 0.095, 0.124), hp(0, 0.075, 0.128)], [0.009 * HS, 0.0125 * HS, 0.0145 * HS], plate, {"sides": 8, "per": 2})
			for side in [-1.0, 1.0]:
				var c: Vector3 = surf.call(side * 0.036, 0.106, -0.001)
				sc.blob(c, Vector3(0.019, 0.0115, 0.006) * HS, hole, {"lat": 3, "lon": 10})
				if side < 0.0 or leader:
					var ring: Array = []
					for j in 13:
						var a := TAU * j / 12.0
						ring.append(surf.call(side * 0.036 + sin(a) * 0.025, 0.106 + cos(a) * 0.017, 0.001))
					sc.tube(ring, _rad(13, 0.0028 * HS), ink, {"sides": 4, "per": 1, "cap0": false, "cap1": false})
			# The sound wave: sharp peaks across the mouth, tallest in the middle.
			var wave: Array = []; var wr: Array = []
			for j in 15:
				var x := -0.056 + 0.112 * j / 14.0
				var env := 0.25 + 0.75 * (1.0 - absf(x) / 0.056)
				wave.append(surf.call(x, 0.05 + (0.016 * env if j % 2 == 1 else -0.012 * env) * (0.0 if j in [0, 14] else 1.0), 0.001))
				wr.append(0.0032 * HS)
			sc.tube(wave, wr, ink, {"sides": 4, "per": 1})
			# Tied on with a band round the head: the gang's red rag, knotted at the back with
			# two tails hanging (the leader's is a plain dark strap).
			var band_c := Color(0.13, 0.11, 0.12) if leader else Color(0.62, 0.08, 0.07)
			var strap := sc.add_painter(func (p, n, v, w): return band_c * (0.9 + 0.1 * Sculpt.noise(p * 60.0)))
			slots[strap] = -1
			sc.tube(_ring(hp(0, 0.128, -0.005), 0.094, 0.105), _rad(17, (0.008 if leader else 0.011) * HS), strap, {"sides": 6 if not leader else 4, "per": 1, "cap0": false, "cap1": false})
			if not leader:
				sc.blob(hp(0.012, 0.128, -0.112), Vector3(0.016, 0.014, 0.012) * HS, strap, {"lat": 4, "lon": 8})
				for t in [[0.02, 0.07, -0.15, 0.022], [0.035, 0.085, -0.135, 0.018]]:
					sc.tube([hp(0.014, 0.124, -0.115), hp(float(t[0]), 0.1, float(t[2]) + 0.01), hp(float(t[0]) + 0.01, float(t[1]) - 0.02, float(t[2]))], [0.011 * HS, float(t[3]) * HS, 0.006 * HS], strap,
						{"sides": 5, "per": 2, "flat": 0.3, "side": Vector3(0, 0, 1)})
		"helmet":
			var steel := sc.add_painter(func (p, n, v, w): return Color(1, 1, 1) * (0.9 + 0.1 * clampf(n.y, 0.0, 1.0)))
			slots[steel] = METAL
			# A kettle helm: rounded crown and a broad brim.
			sc.blob(hp(0, 0.16, -0.015), Vector3(0.108, 0.1, 0.118), steel, {"lat": 8, "lon": 14})
			sc.lathe(hp(0, 0.13, -0.015), [Vector2(0.1, 0.01), Vector2(0.17, -0.025), Vector2(0.175, -0.035), Vector2(0.1, -0.005)], steel, {"sides": 18})
			sc.tube([hp(0, 0.255, -0.13), hp(0, 0.27, 0.0), hp(0, 0.255, 0.11)], [0.008, 0.01, 0.008], steel, {"sides": 5, "per": 2})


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
