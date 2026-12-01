extends RefCounted
## Sculpting helpers for hand-made creature models.
##
## Every part is a smooth closed skin (lofted limbs, lathed caps, blobs) painted with vertex
## colours, and all parts of a creature share one material, so the pieces read as one
## character instead of boxes glued together. Painters get the world position, the normal,
## how far along the part the vertex is (v) and the bark-ridge phase (w), so moss can grow on
## every upward-facing surface and grooves can be darker, across every part alike.
##
## Used only when baking creature scenes; nothing here runs in the game.

var _v := PackedVector3Array()
var _i := PackedInt32Array()
var _along := PackedFloat32Array()
var _ridge := PackedFloat32Array()
var _painter := PackedInt32Array()
var _painters: Array = []
var _facets: Array = []
# Which solid each vertex belongs to (-1: none), and the solids themselves, so commit() can
# drop surfaces buried inside other parts of the same mesh.
var _owner := PackedInt32Array()
var _solids: Array = []
var _cur := -1
## Skinned meshes tag each part with the bone group that moves it. Buried surfaces are only
## removed against parts with the same tag, since differently moving parts can slide apart.
var tag := -1
var _tags := PackedInt32Array()
## Faceted ranges whose faces each take one colour (the painter is asked at the face's centre),
## so a colour split runs crisply along an edge instead of smearing across a face.
var _flat_ranges: Array = []
## Triangle ranges never dropped as buried (thin layers laid on a surface, like plates).
var _never_cull: Array = []
## After commit(): which sculpt vertex each mesh vertex came from (faceted corners are copies).
var source_of := PackedInt32Array()

## Clean-topology switches. `adaptive` sizes each part's resolution to how big it is (a 3 mm
## whisker does not need ten sides) and drops rings along straight, even stretches; `cull`
## removes triangles hidden inside other parts. Both only ever remove geometry nobody sees
## or detail too small to read.
static var adaptive := true
static var cull := true
## How much the finished creature is scaled up in the game (parts are sculpted at one size
## and some creatures are shown many times bigger), so sizes are judged as seen.
static var scale_hint := 1.0
## Baked ambient occlusion: how much a vertex darkens when other parts crowd round it (0 off),
## and how far it looks.
static var occlusion := 0.0
## When set, triangles made are tallied by the function that asked for them.
static var profile = null
static var occlusion_reach := 0.085


## How big the creature finally appears: the largest scale any of its meshes is shown at,
## including the rest scale the game gives it.
static func shown_scale(model: Node3D) -> float:
	var rest := 1.0
	if model.has_meta("actor_properties"):
		var props: Dictionary = model.get_meta("actor_properties")
		var rs = props.get("rest_scale", Vector3.ONE)
		if rs is Vector3: rest = (rs as Vector3).x
		elif rs is float: rest = rs
	var best := 0.0
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var k := 1.0; var n: Node = m
		while n != null and n != model:
			if n is Node3D: k *= (n as Node3D).scale.x
			n = n.get_parent()
		best = maxf(best, k)
	return maxf(best, 0.01) * model.scale.x * rest


## Builds a creature twice: once plainly to see how big it ends up, then cleanly for that size.
static func build_clean(script_path: String, variant: String) -> Node3D:
	adaptive = false; cull = false; scale_hint = 1.0
	var probe: Node3D = load(script_path).new().build(variant)
	var k := shown_scale(probe)
	probe.free()
	adaptive = true; cull = true; scale_hint = k
	var model: Node3D = load(script_path).new().build(variant)
	scale_hint = 1.0
	return model


## The most sides worth giving a round part of this radius (metres).
static func sides_for(radius: float, wanted: int) -> int:
	if not adaptive: return wanted
	radius *= scale_hint
	var cap := 14
	if radius < 0.01: cap = 4
	elif radius < 0.02: cap = 5
	elif radius < 0.04: cap = 6
	elif radius < 0.08: cap = 8
	elif radius < 0.16: cap = 10
	elif radius < 0.35: cap = 12
	return maxi(3, mini(wanted, cap))


static func cap_rings_for(radius: float, wanted: int) -> int:
	if not adaptive: return wanted
	radius *= scale_hint
	if radius < 0.04: return mini(wanted, 1)
	if radius < 0.15: return mini(wanted, 2)
	return wanted


## Indices of the frames worth keeping along a smoothed path. A frame goes only if the part
## would look the same without it: the path and the thickness both stay within `tol` (a
## fraction of the part's thickness) of a straight run between the frames either side, and no
## gap grows longer than `spacing` thicknesses (painted detail needs some rings to sit on).
static func keep_frames(path: Array, sizes: Array, tol := 0.06, spacing := 3.0, painted := Callable()) -> Array:
	var n := path.size()
	if not adaptive or n <= 2: return range(n)
	var big := 0.0
	for r in sizes: big = maxf(big, float(r))
	var limit := tol * maxf(big, 0.00001)
	var keep := PackedByteArray(); keep.resize(n); keep.fill(0); keep[0] = 1; keep[n - 1] = 1
	var stack := [[0, n - 1]]
	while not stack.is_empty():
		var span: Array = stack.pop_back()
		var a: int = span[0]; var b: int = span[1]
		if b - a < 2: continue
		var pa: Vector3 = path[a]; var pb: Vector3 = path[b]
		var ab := pb - pa; var l2 := maxf(ab.length_squared(), 1e-12)
		var worst := -1.0; var at := -1
		for k in range(a + 1, b):
			var p: Vector3 = path[k]
			var t := clampf((p - pa).dot(ab) / l2, 0.0, 1.0)
			var err := maxf((pa + ab * t).distance_to(p), absf(float(sizes[k]) - lerpf(float(sizes[a]), float(sizes[b]), t)))
			if err > worst: worst = err; at = k
		var smears := false
		if worst <= limit and painted.is_valid():
			for k in range(a + 1, b):
				var t := float(k - a) / float(b - a)
				if painted.call(a, k, b, t): smears = true; at = k; break
		if worst > limit or smears or pa.distance_to(pb) > spacing * maxf(big, 0.00001):
			keep[at] = 1
			stack.append([a, at]); stack.append([at, b])
	var out: Array = []
	for k in range(n): if keep[k] == 1: out.append(k)
	return out


static func _hash(x: int, y: int, z: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + z * 1274126177) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 32767.5 - 1.0


## Smooth value noise in about -1..1.
static func noise(p: Vector3) -> float:
	var i := p.floor(); var f := p - i
	f = f * f * (Vector3(3, 3, 3) - 2.0 * f)
	var x := int(i.x); var y := int(i.y); var z := int(i.z)
	var a := lerpf(_hash(x, y, z), _hash(x + 1, y, z), f.x)
	var b := lerpf(_hash(x, y + 1, z), _hash(x + 1, y + 1, z), f.x)
	var c := lerpf(_hash(x, y, z + 1), _hash(x + 1, y, z + 1), f.x)
	var d := lerpf(_hash(x, y + 1, z + 1), _hash(x + 1, y + 1, z + 1), f.x)
	return lerpf(lerpf(a, b, f.y), lerpf(c, d, f.y), f.z)


static func fbm(p: Vector3) -> float:
	return noise(p) * 0.6 + noise(p * 2.03 + Vector3(5.1, 1.7, 3.3)) * 0.3 + noise(p * 4.1 + Vector3(2.2, 7.9, 1.4)) * 0.15


static func _catmull(a, b, c, d, t: float):
	var t2 := t * t; var t3 := t2 * t
	return 0.5 * ((2.0 * b) + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t2 + (-a + 3.0 * b - 3.0 * c + d) * t3)


static func _smooth_path(points: Array, values: Array, per: int) -> Array:
	var p: Array = []; var r: Array = []
	var n := points.size()
	for s in range(n - 1):
		for k in range(per):
			var t := float(k) / per
			var i0 := maxi(s - 1, 0); var i3 := mini(s + 2, n - 1)
			p.append(_catmull(points[i0], points[s], points[s + 1], points[i3], t))
			r.append(_catmull(float(values[i0]), float(values[s]), float(values[s + 1]), float(values[i3]), t))
	p.append(points[-1]); r.append(float(values[-1]))
	return [p, r]


func add_painter(painter: Callable) -> int:
	_painters.append(painter)
	return _painters.size() - 1


## A grid of rings (each the same number of vertices) closed at either end by a tip vertex.
func _skin(rings: Array, tip_start, tip_end, painter: int, alongs: Array, ridges: Array) -> void:
	var before := _i.size()
	_skin_impl(rings, tip_start, tip_end, painter, alongs, ridges)
	if profile != null:
		var who := "?"
		for f in get_stack():
			var src: String = f.source
			if not src.ends_with("creature_sculpt.gd"): who = str(f.function) + (":" + str(f.line) if profile.has("_lines") else ""); break
		profile[who] = int(profile.get(who, 0)) + (_i.size() - before) / 3


func _skin_impl(rings: Array, tip_start, tip_end, painter: int, alongs: Array, ridges: Array) -> void:
	var sides: int = rings[0].size()
	var start_index := -1
	if tip_start != null:
		start_index = _v.size(); _v.append(tip_start); _along.append(0.0); _ridge.append(0.0); _painter.append(painter)
	var first := _v.size()
	for k in range(rings.size()):
		for j in range(sides):
			_v.append(rings[k][j]); _along.append(alongs[k]); _ridge.append(ridges[k][j]); _painter.append(painter)
	var end_index := -1
	if tip_end != null:
		end_index = _v.size(); _v.append(tip_end); _along.append(1.0); _ridge.append(0.0); _painter.append(painter)
	while _owner.size() < _v.size(): _owner.append(-1)
	for k in range(start_index if start_index >= 0 else first, _v.size()): _owner[k] = _cur
	if _cur >= 0: _solids[_cur]["tag"] = tag
	_cur = -1
	_pad_tags()
	for k in range(rings.size() - 1):
		for j in range(sides):
			var j2 := (j + 1) % sides
			var a := first + k * sides + j; var c := first + k * sides + j2
			var b := first + (k + 1) * sides + j; var d := first + (k + 1) * sides + j2
			_i.append_array(PackedInt32Array([a, b, c, c, b, d]))
	for j in range(sides):
		var j2 := (j + 1) % sides
		if start_index >= 0: _i.append_array(PackedInt32Array([start_index, first + j, first + j2]))
		var last := first + (rings.size() - 1) * sides
		if end_index >= 0: _i.append_array(PackedInt32Array([last + j, end_index, last + j2]))


## Vertices added directly (sheets, membranes) take the current tag.
func _pad_tags() -> void:
	while _tags.size() < _v.size(): _tags.append(tag)


## A smooth limb along a path. Options: sides, per (smoothing steps per segment), flat (squash
## across), side (which way the squash faces), ridges/ridge (bark grooves), twist, lump
## (noise bulges), cap0/cap1 (round the ends).
func tube(points: Array, radii: Array, painter: int, opts: Dictionary = {}) -> void:
	var first := _i.size()
	_tube_skin(points, radii, painter, opts)
	if opts.get("facets", false):
		_facets.append(Vector2i(first, _i.size()))
		if opts.get("flat_paint", false): _flat_ranges.append(Vector2i(first, _i.size()))


func _tube_skin(points: Array, radii: Array, painter: int, opts: Dictionary = {}) -> void:
	var smooth := _smooth_path(points, radii, int(opts.get("per", 3)))
	var path: Array = smooth[0]; var rad: Array = smooth[1]
	var flat: float = opts.get("flat", 1.0)
	var ridges: int = opts.get("ridges", 0); var depth: float = opts.get("ridge", 0.0)
	var twist: float = opts.get("twist", 0.0); var lump: float = opts.get("lump", 0.0)
	var square: float = opts.get("square", 0.0); var cap_len: float = opts.get("cap_len", 0.9)
	var bands: int = opts.get("bands", 0); var band_depth: float = opts.get("band", 0.0)
	var r_max := 0.0
	for r in rad: r_max = maxf(r_max, float(r))
	var sides: int = opts.get("sides", 10)
	if ridges == 0 and square == 0.0:
		sides = sides_for(r_max * maxf(flat, 1.0), sides)
		# A flattened strand (a lock of fur, a ribbon) reads fine as a four-sided blade.
		if adaptive and flat <= 0.6 and r_max * scale_hint < 0.1: sides = mini(sides, 4)
	elif ridges > 0:
		# Ridged bark and folds need about three sides per ridge, never more.
		sides = mini(sides, maxi(ridges * 3, sides_for(r_max * maxf(flat, 1.0), sides)))
	var count := path.size()
	var tangents: Array = []
	for k in range(count):
		var a: Vector3 = path[maxi(k - 1, 0)]; var b: Vector3 = path[mini(k + 1, count - 1)]
		tangents.append((b - a).normalized())
	var hint: Vector3 = opts.get("side", Vector3.RIGHT)
	if absf(hint.normalized().dot(tangents[0])) > 0.95: hint = Vector3.FORWARD
	var normal: Vector3 = (hint - tangents[0] * hint.dot(tangents[0])).normalized()
	var rings: Array = []; var alongs: Array = []; var ridge_values: Array = []
	var cap_rings: int = cap_rings_for(r_max, opts.get("cap_rings", 3))
	var frames: Array = []
	for k in range(count):
		var t: Vector3 = tangents[k]
		normal = (normal - t * normal.dot(t)).normalized()
		frames.append([path[k], rad[k], normal, t.cross(normal), t, float(k) / (count - 1)])
	var ring_at := func (f: Array, ang: float) -> Array:
		var dir: Vector3 = (f[2] as Vector3) * cos(ang) * flat + (f[3] as Vector3) * sin(ang)
		return [(f[0] as Vector3) + dir * float(f[1]), dir.normalized()]
	sides = _paint_sides(frames, ring_at, painter, sides, int(opts.get("sides", 10)))
	if ridges == 0 and bands == 0 and twist == 0.0:
		# Small parts only need rings where they bend hard; their gentle curves can't be seen.
		# Rings carrying painted detail (stripes, bands, spots) always stay.
		var seen := r_max * scale_hint
		var keep := keep_frames(path, rad, 0.18 if seen < 0.02 else (0.1 if seen < 0.05 else 0.06), 3.0, _paint_error(frames, ring_at, painter, sides))
		var f2: Array = []; var p2: Array = []; var r2: Array = []
		for k in keep: f2.append(frames[k]); p2.append(path[k]); r2.append(rad[k])
		frames = f2; path = p2; rad = r2
	_add_tube_solid(path, rad, minf(flat, 1.0) * (0.9 - lump - depth - band_depth), opts.get("cap0", true), opts.get("cap1", true))
	var expanded: Array = []
	if opts.get("cap0", true):
		var f0: Array = frames[0]
		for c in range(cap_rings, 0, -1):
			var ang := float(c) / (cap_rings + 1) * PI * 0.5
			expanded.append([f0[0] - f0[4] * f0[1] * sin(ang) * cap_len, f0[1] * cos(ang), f0[2], f0[3], f0[4], 0.0])
	expanded.append_array(frames)
	if opts.get("cap1", true):
		var f1: Array = frames[-1]
		for c in range(1, cap_rings + 1):
			var ang := float(c) / (cap_rings + 1) * PI * 0.5
			expanded.append([f1[0] + f1[4] * f1[1] * sin(ang) * cap_len, f1[1] * cos(ang), f1[2], f1[3], f1[4], 1.0])
	for f in expanded:
		var ring := PackedVector3Array(); var w: Array = []
		for j in range(sides):
			var ang: float = TAU * j / sides + twist * f[5]
			var dir: Vector3 = f[2] * cos(ang) * flat + f[3] * sin(ang)
			var phase: float = sin(ang * ridges + f[5] * 3.0 + noise(f[0] * 3.0) * 1.5) if ridges > 0 else 0.0
			var r: float = f[1] * (1.0 + depth * phase)
			if bands > 0:
				# Stacked layers: a groove between each band, like stone laid in courses.
				var layer: float = fposmod(f[5] * bands, 1.0)
				r *= 1.0 - band_depth * (1.0 - smoothstep(0.0, 0.14, layer) * smoothstep(1.0, 0.86, layer))
			if square > 0.0:
				var base_ang := TAU * j / sides
				r *= lerpf(1.0, minf(1.0 / maxf(absf(cos(base_ang)), absf(sin(base_ang))), 1.3), square)
			var p: Vector3 = f[0] + dir * r
			if lump > 0.0: p += dir.normalized() * f[1] * lump * fbm(p * 3.1)
			ring.append(p); w.append(phase)
		rings.append(ring); alongs.append(f[5]); ridge_values.append(w)
	var tip0 = null; var tip1 = null
	if opts.get("cap0", true): tip0 = frames[0][0] - frames[0][4] * frames[0][1] * cap_len
	if opts.get("cap1", true): tip1 = frames[-1][0] + frames[-1][4] * frames[-1][1] * cap_len
	var first := _i.size()
	_skin(rings, tip0, tip1, painter, alongs, ridge_values)
	if opts.get("facet", false): _facets.append(Vector2i(first, _i.size()))


## A loft of shaped cross-sections along a path, for bodies, necks, heads and muscled limbs.
## Each section is Vector3(half_width, up, down): how far it reaches to either side, and how far
## up and down (along the `up` hint, made square to the path) from the path. Sections are
## smoothed along the path like tube radii, so a few sections give a smooth body whose top line
## and belly line follow their own curves. Options: sides, per, up (hint), shape (2 = ellipse,
## higher is boxier), cap0, cap1, cap_rings, cap_len, lump.
func loft(points: Array, sections: Array, painter: int, opts: Dictionary = {}) -> void:
	var first := _i.size()
	_loft_skin(points, sections, painter, opts)
	if opts.get("facets", false):
		_facets.append(Vector2i(first, _i.size()))
		if opts.get("flat_paint", false): _flat_ranges.append(Vector2i(first, _i.size()))


func _loft_skin(points: Array, sections: Array, painter: int, opts: Dictionary = {}) -> void:
	var sides: int = opts.get("sides", 14); var per: int = opts.get("per", 3)
	var shape: float = opts.get("shape", 2.0); var lump: float = opts.get("lump", 0.0); var lump_freq: float = opts.get("lump_freq", 3.1)
	var cap_len: float = opts.get("cap_len", 0.9); var cap_rings: int = opts.get("cap_rings", 3)
	var ws: Array = []; var us: Array = []; var ds: Array = []
	for s: Vector3 in sections: ws.append(s.x); us.append(s.y); ds.append(s.z)
	var sw := _smooth_path(points, ws, per); var su := _smooth_path(points, us, per); var sd := _smooth_path(points, ds, per)
	var path: Array = sw[0]
	var big := 0.0; var sizes: Array = []
	for k in range(path.size()):
		var m := maxf(float(sw[1][k]), maxf(float(su[1][k]), float(sd[1][k])))
		sizes.append(m); big = maxf(big, m)
	var wanted := sides
	# Boxy sections keep a few more sides so their corners stay crisp.
	sides = sides_for(big * (1.3 if shape > 2.4 else 1.0), sides)
	if sides % 2 == 1: sides += 1
	cap_rings = cap_rings_for(big, cap_rings)
	var count := path.size()
	var hint: Vector3 = opts.get("up", Vector3.UP)
	var frames: Array = []
	for k in range(count):
		var a: Vector3 = path[maxi(k - 1, 0)]; var b: Vector3 = path[mini(k + 1, count - 1)]
		var t := (b - a).normalized()
		var u := (hint - t * hint.dot(t)).normalized()
		var s := t.cross(u)
		frames.append([path[k], Vector3(sw[1][k], su[1][k], sd[1][k]), s, t.cross(s), t, float(k) / (count - 1)])
	var ring_at := func (f: Array, ang: float) -> Array:
		var sec: Vector3 = f[1]
		var cs := cos(ang); var sn := sin(ang); var e := 2.0 / shape
		var cx := signf(cs) * pow(absf(cs), e); var cy := signf(sn) * pow(absf(sn), e)
		var p: Vector3 = (f[0] as Vector3) + (f[2] as Vector3) * cx * sec.x + (f[3] as Vector3) * cy * (sec.z if cy > 0.0 else sec.y)
		return [p, (p - (f[0] as Vector3)).normalized()]
	sides = _paint_sides(frames, ring_at, painter, sides, wanted)
	if sides % 2 == 1: sides += 1
	if lump == 0.0:
		var keep := keep_frames(path, sizes, 0.05, 2.2, _paint_error(frames, ring_at, painter, sides))
		var f2: Array = []
		for k in keep: f2.append(frames[k])
		frames = f2
	_add_loft_solid(frames, shape, 0.9 - lump, opts.get("cap0", true), opts.get("cap1", true))
	var expanded: Array = []
	if opts.get("cap0", true):
		var f0: Array = frames[0]
		var depth0: float = minf(f0[1].x, (f0[1].y + f0[1].z) * 0.5)
		for c in range(cap_rings, 0, -1):
			var ang := float(c) / (cap_rings + 1) * PI * 0.5
			expanded.append([f0[0] - f0[4] * depth0 * sin(ang) * cap_len, f0[1] * cos(ang), f0[2], f0[3], f0[4], 0.0])
	expanded.append_array(frames)
	if opts.get("cap1", true):
		var f1: Array = frames[-1]
		var depth1: float = minf(f1[1].x, (f1[1].y + f1[1].z) * 0.5)
		for c in range(1, cap_rings + 1):
			var ang := float(c) / (cap_rings + 1) * PI * 0.5
			expanded.append([f1[0] + f1[4] * depth1 * sin(ang) * cap_len, f1[1] * cos(ang), f1[2], f1[3], f1[4], 1.0])
	var rings: Array = []; var alongs: Array = []; var ridge_values: Array = []
	for f in expanded:
		var ring := PackedVector3Array(); var w: Array = []
		var sec: Vector3 = f[1]
		for j in range(sides):
			var ang := TAU * j / sides
			var cs := cos(ang); var sn := sin(ang)
			var e := 2.0 / shape
			var cx := signf(cs) * pow(absf(cs), e); var cy := signf(sn) * pow(absf(sn), e)
			# The second axis (t x s) points down, so a positive cy reaches down.
			var p: Vector3 = f[0] + f[2] * cx * sec.x + f[3] * cy * (sec.z if cy > 0.0 else sec.y)
			if lump > 0.0: p += (p - f[0]).normalized() * sec.x * lump * fbm(p * lump_freq)
			ring.append(p); w.append(0.0)
		rings.append(ring); alongs.append(f[5]); ridge_values.append(w)
	var tip0 = null; var tip1 = null
	if opts.get("cap0", true): tip0 = frames[0][0] - frames[0][4] * minf(frames[0][1].x, (frames[0][1].y + frames[0][1].z) * 0.5) * cap_len
	if opts.get("cap1", true): tip1 = frames[-1][0] + frames[-1][4] * minf(frames[-1][1].x, (frames[-1][1].y + frames[-1][1].z) * 0.5) * cap_len
	var first_index := _i.size()
	_skin(rings, tip0, tip1, painter, alongs, ridge_values)
	if opts.get("facet", false): _facets.append(Vector2i(first_index, _i.size()))


## A squashed sphere. Options: basis (turn it), lat/lon (detail), lump.
func blob(center: Vector3, radii: Vector3, painter: int, opts: Dictionary = {}) -> void:
	var first := _i.size()
	_blob_skin(center, radii, painter, opts)
	if opts.get("facets", false):
		_facets.append(Vector2i(first, _i.size()))
		if opts.get("flat_paint", false): _flat_ranges.append(Vector2i(first, _i.size()))


func _blob_skin(center: Vector3, radii: Vector3, painter: int, opts: Dictionary = {}) -> void:
	var lat: int = opts.get("lat", 7); var lon: int = opts.get("lon", 10)
	var basis: Basis = opts.get("basis", Basis.IDENTITY)
	var lump: float = opts.get("lump", 0.0)
	var big := maxf(radii.x, maxf(radii.y, radii.z))
	lon = sides_for(big, lon); lat = mini(lat, maxi(3, lon / 2 + 1))
	if basis.determinant() != 0.0:
		_solids.append({"kind": 0, "c": center, "inv": basis.inverse(), "r": radii * (0.92 - lump * 0.6), "box": _box_around(center, Vector3.ONE * big)})
		_cur = _solids.size() - 1
	var rings: Array = []; var alongs: Array = []; var ridge_values: Array = []
	for k in range(1, lat):
		var phi := PI * float(k) / lat
		var ring := PackedVector3Array(); var w: Array = []
		for j in range(lon):
			var th := TAU * j / lon
			var unit := Vector3(sin(phi) * cos(th), -cos(phi), -sin(phi) * sin(th))
			var p := center + basis * (unit * radii)
			if lump > 0.0: p += (basis * unit).normalized() * radii.length() * 0.577 * lump * fbm(p * 3.1)
			ring.append(p); w.append(0.0)
		rings.append(ring); alongs.append(float(k) / lat); ridge_values.append(w)
	_skin(rings, center + basis * Vector3(0, -radii.y, 0), center + basis * Vector3(0, radii.y, 0), painter, alongs, ridge_values)


## A shape spun round an axis: profile points are (radius, height), from top to bottom.
## Ends with radius 0 are closed.
func lathe(center: Vector3, profile: Array, painter: int, opts: Dictionary = {}) -> void:
	var first := _i.size()
	_lathe_skin(center, profile, painter, opts)
	if opts.get("facets", false):
		_facets.append(Vector2i(first, _i.size()))
		if opts.get("flat_paint", false): _flat_ranges.append(Vector2i(first, _i.size()))


func _lathe_skin(center: Vector3, profile: Array, painter: int, opts: Dictionary = {}) -> void:
	var widest := 0.0
	for pr: Vector2 in profile: widest = maxf(widest, pr.x)
	var sides: int = sides_for(widest, opts.get("sides", 14))
	var basis: Basis = opts.get("basis", Basis.IDENTITY)
	var wobble: float = opts.get("wobble", 0.0)
	var rings: Array = []; var alongs: Array = []; var ridge_values: Array = []
	var tip0 = null; var tip1 = null
	for k in range(profile.size()):
		var pr: Vector2 = profile[k]
		if pr.x <= 0.0001:
			if k == 0: tip0 = center + basis * Vector3(0, pr.y, 0)
			else: tip1 = center + basis * Vector3(0, pr.y, 0)
			continue
		var ring := PackedVector3Array(); var w: Array = []
		for j in range(sides):
			var th := TAU * j / sides
			var local := Vector3(cos(th) * pr.x, pr.y, sin(th) * pr.x)
			if wobble > 0.0: local.y += wobble * pr.x * noise(Vector3(cos(th), sin(th), 0.0) * 2.5 + center)
			ring.append(center + basis * local); w.append(0.0)
		rings.append(ring); alongs.append(float(k) / (profile.size() - 1)); ridge_values.append(w)
	_skin(rings, tip0, tip1, painter, alongs, ridge_values)


## A crystal: a six-sided prism with a pointed tip, drawn with flat faces.
func crystal(base: Vector3, direction: Vector3, length: float, radius: float, painter: int, sides := 6, twist := 0.0) -> void:
	var first := _i.size()
	var t := direction.normalized()
	var hint := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
	var n := (hint - t * hint.dot(t)).normalized(); var b := t.cross(n)
	var rings: Array = []; var alongs: Array = []; var ridges: Array = []
	for k in range(2):
		var c := base + t * length * (0.0 if k == 0 else 0.72)
		var r := radius * (0.9 if k == 0 else 1.0)
		var ring := PackedVector3Array(); var w: Array = []
		for j in range(sides):
			var ang := TAU * j / sides + twist
			ring.append(c + (n * cos(ang) + b * sin(ang)) * r); w.append(0.0)
		rings.append(ring); alongs.append(0.0 if k == 0 else 0.72); ridges.append(w)
	_skin(rings, base - t * radius * 0.2, base + t * length, painter, alongs, ridges)
	_facets.append(Vector2i(first, _i.size()))


## An angular rock: a low-detail lumpy blob drawn with flat faces.
func rock(center: Vector3, radii: Vector3, painter: int, opts: Dictionary = {}) -> void:
	var first := _i.size()
	var o := opts.duplicate()
	o["lat"] = o.get("lat", 5); o["lon"] = o.get("lon", 7); o["lump"] = o.get("lump", 0.35)
	blob(center, radii, painter, o)
	_facets.append(Vector2i(first, _i.size()))


## A thin shaped sheet, for masks, plates, collars, lapels and the open tails of coats. `rows`
## are lists of points (each the same length) across the sheet, one list per row; the sheet
## gets `thickness` behind its front face and closed edges all round. Options: out (roughly
## which way the front faces), facets and flat_paint (as for the other parts), along (how far
## along each row is, for painters; defaults to the row fraction).
func plate(rows: Array, thickness: float, painter: int, opts: Dictionary = {}) -> void:
	var first := _i.size()
	var out: Vector3 = opts.get("out", Vector3(0, 0, 1))
	var n_rows := rows.size(); var cols: int = (rows[0] as Array).size()
	var grid: Array = []
	for r in rows: grid.append((r as Array).duplicate())
	var normal_at := func (r: int, c: int) -> Vector3:
		var du: Vector3 = (grid[r][mini(c + 1, cols - 1)] as Vector3) - (grid[r][maxi(c - 1, 0)] as Vector3)
		var dv: Vector3 = (grid[mini(r + 1, n_rows - 1)][c] as Vector3) - (grid[maxi(r - 1, 0)][c] as Vector3)
		return du.cross(dv)
	var facing := 0.0
	for r in n_rows:
		for c in cols: facing += (normal_at.call(r, c) as Vector3).normalized().dot(out)
	if facing < 0.0:
		for r in n_rows: (grid[r] as Array).reverse()
	var rings: Array = []; var alongs: Array = []; var ridges: Array = []
	var along: Array = opts.get("along", [])
	for r in n_rows:
		var ring := PackedVector3Array(); var w: Array = []
		var backs: Array = []
		for c in cols:
			var n: Vector3 = (normal_at.call(r, c) as Vector3).normalized()
			ring.append(grid[r][c]); w.append(0.0)
			backs.append((grid[r][c] as Vector3) - n * thickness)
		backs.reverse()
		for b in backs: ring.append(b); w.append(0.0)
		rings.append(ring); ridges.append(w)
		alongs.append(float(along[r]) if r < along.size() else float(r) / maxf(n_rows - 1, 1))
	var tip0: Vector3 = Vector3.ZERO; var tip1: Vector3 = Vector3.ZERO
	for q in rings[0]: tip0 += q
	for q in rings[-1]: tip1 += q
	_cur = -1
	_skin(rings, tip0 / rings[0].size(), tip1 / rings[-1].size(), painter, alongs, ridges)
	_never_cull.append(Vector2i(first, _i.size()))
	if opts.get("facets", false):
		_facets.append(Vector2i(first, _i.size()))
		if opts.get("flat_paint", false): _flat_ranges.append(Vector2i(first, _i.size()))


## A closed surface skinned through hand-shaped rings (each a PackedVector3Array with the same
## count, running round the same way), with optional tip points closing each end. For forms
## no tube or loft can give, like a head with a jaw angle, cheekbones and eye sockets. It casts
## no solid of its own: add occluders inside it for culling and baked occlusion.
func surface(rings: Array, painter: int, opts: Dictionary = {}) -> void:
	var first := _i.size()
	var alongs: Array = []; var ridges: Array = []
	for r in rings.size():
		alongs.append(float(r) / maxf(rings.size() - 1, 1))
		var w: Array = []; w.resize((rings[r] as PackedVector3Array).size()); w.fill(0.0)
		ridges.append(w)
	_cur = -1
	_skin(rings, opts.get("tip0"), opts.get("tip1"), painter, alongs, ridges)
	if opts.get("facets", false): _facets.append(Vector2i(first, _i.size()))


## A solid with no surface of its own (something the mesh sits on, like the head under a
## hat): it hides the parts buried in it and casts the baked occlusion.
func occluder(center: Vector3, radii: Vector3) -> void:
	_solids.append({"kind": 0, "c": center, "inv": Basis.IDENTITY, "r": radii * 0.92, "box": _box_around(center, radii), "tag": tag})


func triangles() -> int:
	return _i.size() / 3


## Colours are judged as different when any channel differs by more than this.
const PAINT_TOL := 0.16


static func _cdiff(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


## The fewest sides (from `sides` up to `wanted`) whose painted colours still match the full
## resolution round every ring: thin stripes and spots keep the sides they need.
func _paint_sides(frames: Array, ring_at: Callable, painter: int, sides: int, wanted: int) -> int:
	if not adaptive or sides >= wanted: return wanted if not adaptive else sides
	var paint: Callable = _painters[painter]
	var step := maxi(1, frames.size() / 8)
	var full: Array = []
	for k in range(0, frames.size(), step):
		var f: Array = frames[k]; var row: Array = []
		for j in range(wanted):
			var q: Array = ring_at.call(f, TAU * j / wanted)
			row.append(paint.call(q[0], q[1], f[5], 0.0))
		full.append([f, row])
	var n := sides
	while n < wanted:
		var worst := 0.0
		for fr in full:
			var f: Array = fr[0]; var row: Array = fr[1]
			var mine: Array = []
			for j in range(n):
				var q: Array = ring_at.call(f, TAU * j / n)
				mine.append(paint.call(q[0], q[1], f[5], 0.0))
			for j in range(wanted):
				var x := float(j) / wanted * n
				var i0 := int(floor(x)) % n
				var c: Color = (mine[i0] as Color).lerp(mine[(i0 + 1) % n], x - floor(x))
				worst = maxf(worst, _cdiff(c, row[j]))
			if worst > PAINT_TOL: break
		if worst <= PAINT_TOL: return n
		n = mini(wanted, n + maxi(2, n / 3))
	return wanted


## How badly painted colours would smear if frame k were dropped between frames a and b.
func _paint_error(frames: Array, ring_at: Callable, painter: int, sides: int) -> Callable:
	if not adaptive: return Callable()
	var paint: Callable = _painters[painter]
	var cols: Array = []
	for f: Array in frames:
		var row: Array = []
		for j in range(sides):
			var q: Array = ring_at.call(f, TAU * j / sides)
			row.append(paint.call(q[0], q[1], f[5], 0.0))
		cols.append(row)
	return func (a: int, k: int, b: int, t: float) -> bool:
		for j in range(sides):
			if _cdiff((cols[a][j] as Color).lerp(cols[b][j], t), cols[k][j]) > PAINT_TOL: return true
		return false


static func _box_around(c: Vector3, half: Vector3) -> AABB:
	return AABB(c - half, half * 2.0)


## A tube's inside, as capsule segments shrunk a little, leaving out the last stretch of an
## open end (you can see into it).
func _add_tube_solid(path: Array, rad: Array, shrink: float, cap0: bool, cap1: bool) -> void:
	if shrink <= 0.2 or path.size() < 2: return
	var a0 := 0; var a1 := path.size() - 1
	if not cap0:
		while a0 < a1 and (path[a0] as Vector3).distance_to(path[0]) < float(rad[0]) * 1.5: a0 += 1
	if not cap1:
		while a1 > a0 and (path[a1] as Vector3).distance_to(path[-1]) < float(rad[-1]) * 1.5: a1 -= 1
	if a1 - a0 < 1: return
	var pts := PackedVector3Array(); var rr := PackedFloat32Array()
	var box := AABB(path[a0], Vector3.ZERO)
	for k in range(a0, a1 + 1):
		pts.append(path[k]); rr.append(float(rad[k]) * shrink)
		box = box.merge(_box_around(path[k], Vector3.ONE * float(rad[k])))
	_solids.append({"kind": 1, "p": pts, "r": rr, "box": box})
	_cur = _solids.size() - 1


## A loft's inside: each stretch between frames as a shrunk super-ellipse prism.
func _add_loft_solid(frames: Array, shape: float, shrink: float, cap0: bool, cap1: bool) -> void:
	if shrink <= 0.2 or frames.size() < 2: return
	var a0 := 0 if cap0 else 1
	var a1 := frames.size() - 1 if cap1 else frames.size() - 2
	if a1 - a0 < 1: return
	var fs: Array = []
	var box := AABB((frames[a0] as Array)[0], Vector3.ZERO)
	for k in range(a0, a1 + 1):
		var f: Array = frames[k]
		var sec: Vector3 = f[1]
		fs.append([f[0], f[2], f[3], f[4], sec * shrink])
		box = box.merge(_box_around(f[0], Vector3.ONE * maxf(sec.x, maxf(sec.y, sec.z))))
	_solids.append({"kind": 2, "f": fs, "e": shape, "box": box})
	_cur = _solids.size() - 1


static func _inside(sol: Dictionary, p: Vector3) -> bool:
	if not (sol.box as AABB).grow(0.0001).has_point(p): return false
	match int(sol.kind):
		0:
			var q: Vector3 = (sol.inv as Basis) * (p - (sol.c as Vector3))
			var r: Vector3 = sol.r
			return (q / r).length_squared() < 1.0
		1:
			var pts: PackedVector3Array = sol.p; var rr: PackedFloat32Array = sol.r
			for k in range(pts.size() - 1):
				var a := pts[k]; var ab := pts[k + 1] - a
				var l2 := ab.length_squared()
				var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0) if l2 > 0.0 else 0.0
				var r := lerpf(rr[k], rr[k + 1], t)
				if (a + ab * t).distance_squared_to(p) < r * r: return true
			return false
		2:
			var fs: Array = sol.f; var e: float = sol.e
			for k in range(fs.size() - 1):
				var f0: Array = fs[k]; var f1: Array = fs[k + 1]
				var ab: Vector3 = (f1[0] as Vector3) - (f0[0] as Vector3)
				var l2 := ab.length_squared()
				if l2 <= 0.0: continue
				var t := (p - (f0[0] as Vector3)).dot(ab) / l2
				if t < 0.0 or t > 1.0: continue
				var o: Vector3 = (f0[0] as Vector3) + ab * t
				var sec: Vector3 = (f0[4] as Vector3).lerp(f1[4], t)
				var d := p - o
				var x := absf(d.dot(f0[1])) / maxf(sec.x, 0.00001)
				var yv := d.dot(f0[2])
				var y := absf(yv) / maxf(sec.z if yv > 0.0 else sec.y, 0.00001)
				if pow(x, e) + pow(y, e) < 1.0: return true
			return false
	return false


## Triangles to keep: everything except triangles whose three corners all sit inside one
## other solid part of this mesh (so the triangle is hidden there too).
func _visible_triangles() -> PackedByteArray:
	var keep := PackedByteArray(); keep.resize(_i.size() / 3); keep.fill(1)
	if not cull or _solids.is_empty(): return keep
	while _owner.size() < _v.size(): _owner.append(-1)
	_pad_tags()
	var buried: Array = []; buried.resize(_v.size())
	for k in range(_v.size()):
		var hits: Array = []
		for s in range(_solids.size()):
			if s == _owner[k]: continue
			if int(_solids[s].get("tag", -1)) != _tags[k]: continue
			if _inside(_solids[s], _v[k]): hits.append(s)
		buried[k] = hits
	var safe := {}
	for r: Vector2i in _never_cull:
		for t in range(r.x, r.y, 3): safe[t] = true
	for t in range(0, _i.size(), 3):
		if safe.has(t): continue
		var ha: Array = buried[_i[t]]
		if ha.is_empty(): continue
		var hb: Array = buried[_i[t + 1]]; var hc: Array = buried[_i[t + 2]]
		for s in ha:
			if s in hb and s in hc:
				keep[t / 3] = 0
				break
	return keep


## Removes buried triangles and the vertices only they used, keeping facet ranges right.
func _drop_hidden() -> void:
	var keep := _visible_triangles()
	if keep.count(0) == 0: return
	var new_index := PackedInt32Array(); new_index.resize(_i.size() / 3)
	var ni := PackedInt32Array(); var count := 0
	for t in range(keep.size()):
		new_index[t] = count
		if keep[t] == 1:
			ni.append_array(PackedInt32Array([_i[t * 3], _i[t * 3 + 1], _i[t * 3 + 2]])); count += 1
	var nf: Array = []
	for r: Vector2i in _facets:
		var a := new_index[r.x / 3] if r.x / 3 < new_index.size() else count
		var b := new_index[r.y / 3] if r.y / 3 < new_index.size() else count
		if b > a: nf.append(Vector2i(a * 3, b * 3))
	_facets = nf
	var nfr: Array = []
	for r: Vector2i in _flat_ranges:
		var a := new_index[r.x / 3] if r.x / 3 < new_index.size() else count
		var b := new_index[r.y / 3] if r.y / 3 < new_index.size() else count
		if b > a: nfr.append(Vector2i(a * 3, b * 3))
	_flat_ranges = nfr
	# Compact the vertices so nothing unused is stored.
	var remap := PackedInt32Array(); remap.resize(_v.size()); remap.fill(-1)
	var nv := PackedVector3Array(); var na := PackedFloat32Array(); var nr := PackedFloat32Array(); var np := PackedInt32Array(); var no := PackedInt32Array(); var nt := PackedInt32Array()
	while _owner.size() < _v.size(): _owner.append(-1)
	_pad_tags()
	for k in range(ni.size()):
		var old := ni[k]
		if remap[old] < 0:
			remap[old] = nv.size()
			nv.append(_v[old]); na.append(_along[old]); nr.append(_ridge[old]); np.append(_painter[old]); no.append(_owner[old]); nt.append(_tags[old])
		ni[k] = remap[old]
	_v = nv; _along = na; _ridge = nr; _painter = np; _owner = no; _tags = nt; _i = ni


## Bakes everything added so far into one mesh, moved so `origin` (in the same space the
## parts were placed in) becomes the mesh's origin.
func commit(material: Material, origin := Vector3.ZERO) -> ArrayMesh:
	# Glass shows what is inside it, so only opaque meshes lose their buried triangles.
	var see_through: bool = material is BaseMaterial3D and (material as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	if not see_through: _drop_hidden()
	var normals := PackedVector3Array(); normals.resize(_v.size())
	for t in range(0, _i.size(), 3):
		var a := _v[_i[t]]; var b := _v[_i[t + 1]]; var c := _v[_i[t + 2]]
		var n := (c - a).cross(b - a)
		for k in range(3): normals[_i[t + k]] += n
	var colors := PackedColorArray(); colors.resize(_v.size())
	var verts := PackedVector3Array(); verts.resize(_v.size())
	source_of = PackedInt32Array(); source_of.resize(_v.size())
	for k in range(_v.size()):
		var n := normals[k].normalized() if normals[k].length() > 0.0 else Vector3.UP
		normals[k] = n
		verts[k] = _v[k] - origin
		source_of[k] = k
	var ao := _occlusion(normals)
	for k in range(_v.size()):
		colors[k] = _painters[_painter[k]].call(_v[k], normals[k], _along[k], _ridge[k]) * Color(ao[k], ao[k], ao[k], 1.0)
	var indices := _i
	if not _facets.is_empty():
		# Faceted parts get their own corners, each lit by its face's own normal.
		var flat := {}
		for r in _facets:
			for t in range(r.x, r.y, 3): flat[t] = false
		for r in _flat_ranges:
			for t in range(r.x, r.y, 3): flat[t] = true
		indices = PackedInt32Array()
		for t in range(0, _i.size(), 3):
			if not flat.has(t):
				indices.append_array(PackedInt32Array([_i[t], _i[t + 1], _i[t + 2]]))
				continue
			var a := _v[_i[t]]; var b := _v[_i[t + 1]]; var c := _v[_i[t + 2]]
			var n := (c - a).cross(b - a).normalized()
			var centre := (a + b + c) / 3.0
			for k in range(3):
				var src := _i[t + k]
				indices.append(verts.size())
				verts.append(_v[src] - origin); normals.append(n); source_of.append(src)
				var at: Vector3 = centre if flat[t] else _v[src]
				colors.append(_painters[_painter[src]].call(at, n, _along[src], _ridge[src]) * Color(ao[src], ao[src], ao[src], 1.0))
	var arrays := []; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts; arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors; arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh


## Baked ambient occlusion: for each vertex, a fan of short probes outward from the surface;
## the more of them land inside other solid parts, the darker the vertex. Creases where an arm
## meets the body, under a belt or collar, inside a hood or between fingers fall into soft shade.
func _occlusion(normals: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(_v.size()); out.fill(1.0)
	if occlusion <= 0.0 or _solids.is_empty(): return out
	var cell := 0.06
	var grid := {}
	for s in _solids.size():
		var b: AABB = _solids[s].box
		var lo := Vector3i((b.position / cell).floor()); var hi := Vector3i((b.end / cell).floor())
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var key := Vector3i(x, y, z)
					if not grid.has(key): grid[key] = []
					grid[key].append(s)
	var steps := [0.22, 0.55, 1.0]
	for k in range(_v.size()):
		var n := normals[k]
		var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized(); var b := n.cross(t)
		var dirs := [n, (n + t * 0.8).normalized(), (n - t * 0.8).normalized(), (n + b * 0.8).normalized(), (n - b * 0.8).normalized()]
		var hit := 0.0; var total := 0.0
		for d: Vector3 in dirs:
			for st: float in steps:
				var p := _v[k] + d * occlusion_reach * st
				var wgt := 1.2 - st
				total += wgt
				var key := Vector3i((p / cell).floor())
				if not grid.has(key): continue
				for s in grid[key]:
					if _inside(_solids[s], p):
						hit += wgt
						break
		out[k] = 1.0 - occlusion * pow(hit / total, 0.6)
	return out
