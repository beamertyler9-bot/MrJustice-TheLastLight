extends RefCounted



const SCALE := 1.086
const OFFSET := Vector2(-84, 123)
const TOWNS := {
	"brindlewick": [Vector2(0, 0), Vector2(192, 153), 162.0],
	"bellcrown": [Vector2(918, -318), Vector2(963, -522), 170.0],
	"alderhaven": [Vector2(1088, 2430), Vector2(1374, 2616), 225.0],
	"frostharbor": [Vector2(-852, -1194), Vector2(-1140, -1398), 117.0],
	"fizzbridge": [Vector2(408, 1572), Vector2(557, 1776), 111.0],
	"grahamglen": [Vector2(-342, 2388), Vector2(-424, 2736), 113.0],
	"reedford": [Vector2(1908, 324), Vector2(2075, 633), 116.0],
	"ironbell": [Vector2(2658, 834), Vector2(3033, 1041), 126.0],
	"millbrook": [Vector2(3558, 2526), Vector2(3702, 2946), 144.0],
	"prismarion": [Vector2(4518, 156), Vector2(4833, 396), 170.0],
	"sunspire": [Vector2(6378, 1914), Vector2(6759, 2109), 148.0],
	"oasisrest": [Vector2(6408, 2334), Vector2(6921, 2634), 95.0],
	"saffroncross": [Vector2(7218, 1632), Vector2(7935, 1830), 111.0],
	"opalbrook": [Vector2(3828, 654), Vector2(4029, 852), 92.0],
	"chimecross": [Vector2(4998, -186), Vector2(5424, -294), 110.0],
	"blackthornkeep": [Vector2(3126, -1422), Vector2(3354, -1725), 170.0],
}

static func point(p: Vector2) -> Vector2:
	var result := p * SCALE + OFFSET
	result += Vector2(88 * sin(p.y / 700.0), 105 * sin(p.x / 1040.0))
	var selected: Array = []
	var strength := 0.0
	for pad in TOWNS.values():
		var distance: float = p.distance_to(pad[0])
		var amount := 1.0 - smoothstep(float(pad[2]), float(pad[2]) + 365.0, distance)
		if amount > strength:
			strength = amount
			selected = pad
	if selected.is_empty(): return result
	var translated: Vector2 = p - selected[0] + selected[1]
	return result.lerp(translated, strength)

static func saved_position(at: Vector3, world) -> Vector3:
	if not at.is_finite() or at == Vector3.ZERO: return at
	if preload("res://scripts/compact_geography.gd").interior(at): return at
	var p := point(Vector2(at.x, at.z))
	return Vector3(p.x, world.surface_height_at(p.x, p.y) + 0.32, p.y)
