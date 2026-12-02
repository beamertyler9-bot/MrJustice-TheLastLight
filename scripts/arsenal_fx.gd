extends Node3D
## Short-lived visual effects for weapon specials and caster spells. Each effect is one of
## these nodes: it calls `step(node, age, dt)` every frame and frees itself after `life`.
## The static helpers build the shared meshes and materials (crescents, rings, columns,
## flame and glow materials) so every effect is cheap: a handful of draw calls each.
const FLAME_SHADER = preload("res://shaders/weapon_flame.gdshader")
var life := 1.0
var age := 0.0
var step: Callable

static func spawn(parent: Node, at: Vector3, duration: float, callback: Callable) -> Node3D:
	var fx = load("res://scripts/arsenal_fx.gd").new()
	fx.life = duration; fx.step = callback
	parent.add_child(fx)
	fx.global_position = at
	return fx

func _process(dt: float) -> void:
	age += dt
	if step.is_valid(): step.call(self, age, dt)
	if age >= life: queue_free()

## Additive, unshaded, vertex-coloured: bright colours above 1.0 bloom with the world glow.
static func glow_material(color: Color, energy: float = 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, color.a)
	m.disable_receive_shadows = true
	return m

static func solid_glow(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy)
	return m

static func flame_material(core: Color = Color("#ffb04a"), rim: Color = Color("#ff4a0e"), strength: float = 1.1, speed: float = 2.4) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = FLAME_SHADER
	m.set_shader_parameter("core", core); m.set_shader_parameter("rim", rim)
	m.set_shader_parameter("strength", strength); m.set_shader_parameter("speed", speed)
	return m

## A crescent lying in the XZ plane, bowed toward -Z (forward), radius 1. Bright along its
## middle line, fading to nothing at the inner and outer edges and at both horns.
static func crescent(arc_degrees: float = 150.0, thickness: float = 0.26, segments: int = 28) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := deg_to_rad(arc_degrees) * 0.5
	for i in segments:
		for k in 2:
			var f0 := float(i) / float(segments); var f1 := float(i + 1) / float(segments)
			var rows := []
			for f in [f0, f1]:
				var a: float = lerpf(-half, half, f)
				var taper: float = sin(f * PI)
				var w: float = thickness * taper
				var dir := Vector3(sin(a), 0, -cos(a))
				var mid: float = 1.0 - w * 0.25
				rows.append([dir * (mid - w * 0.5), dir * mid, dir * (mid + w * 0.5), taper])
			var inner := 0 if k == 0 else 1
			var outer := 1 if k == 0 else 2
			var c0 := Color(1, 1, 1, 0.0 if inner == 0 else rows[0][3]); var c1 := Color(1, 1, 1, rows[0][3] if outer == 1 else 0.0)
			var d0 := Color(1, 1, 1, 0.0 if inner == 0 else rows[1][3]); var d1 := Color(1, 1, 1, rows[1][3] if outer == 1 else 0.0)
			st.set_color(c0); st.add_vertex(rows[0][inner]); st.set_color(c1); st.add_vertex(rows[0][outer]); st.set_color(d1); st.add_vertex(rows[1][outer])
			st.set_color(c0); st.add_vertex(rows[0][inner]); st.set_color(d1); st.add_vertex(rows[1][outer]); st.set_color(d0); st.add_vertex(rows[1][inner])
	return st.commit()

## A standing band of light along a crescent (radius 1, bowed toward -Z): bright in its
## middle, fading to the top, bottom and both horns. Height is in metres (not scaled).
static func arc_band(arc_degrees: float = 150.0, height: float = 0.9, segments: int = 28) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := deg_to_rad(arc_degrees) * 0.5
	for i in segments:
		var f0 := float(i) / float(segments); var f1 := float(i + 1) / float(segments)
		var a0: float = lerpf(-half, half, f0); var a1: float = lerpf(-half, half, f1)
		var d0 := Vector3(sin(a0), 0, -cos(a0)); var d1 := Vector3(sin(a1), 0, -cos(a1))
		var h0: float = height * 0.5 * sin(f0 * PI); var h1: float = height * 0.5 * sin(f1 * PI)
		var m0 := Color(1, 1, 1, sin(f0 * PI)); var m1 := Color(1, 1, 1, sin(f1 * PI)); var clear := Color(1, 1, 1, 0)
		for side in [-1.0, 1.0]:
			var e0: Vector3 = d0 + Vector3.UP * h0 * side; var e1: Vector3 = d1 + Vector3.UP * h1 * side
			st.set_color(m0); st.add_vertex(d0); st.set_color(clear); st.add_vertex(e0); st.add_vertex(e1)
			st.set_color(m0); st.add_vertex(d0); st.set_color(clear); st.add_vertex(e1); st.set_color(m1); st.add_vertex(d1)
	return st.commit()

## A flat ring in the XZ plane, fading out toward both edges.
static func ring(inner: float = 0.8, outer: float = 1.0, segments: int = 48) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := (inner + outer) * 0.5
	for i in segments:
		var a0 := TAU * float(i) / float(segments); var a1 := TAU * float(i + 1) / float(segments)
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		for pair in [[inner, mid, 0.0, 1.0], [mid, outer, 1.0, 0.0]]:
			var ca := Color(1, 1, 1, pair[2]); var cb := Color(1, 1, 1, pair[3])
			st.set_color(ca); st.add_vertex(d0 * pair[0]); st.set_color(cb); st.add_vertex(d0 * pair[1]); st.set_color(cb); st.add_vertex(d1 * pair[1])
			st.set_color(ca); st.add_vertex(d0 * pair[0]); st.set_color(cb); st.add_vertex(d1 * pair[1]); st.set_color(ca); st.add_vertex(d1 * pair[0])
	return st.commit()

## A sigil disc: concentric rings, a star and spokes, as one flat mesh (radius 1).
static func sigil(points: int = 8, segments: int = 64) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var band := func(r: float, w: float, alpha: float) -> void:
		for i in segments:
			var a0 := TAU * float(i) / float(segments); var a1 := TAU * float(i + 1) / float(segments)
			var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
			st.set_color(Color(1, 1, 1, alpha))
			st.add_vertex(d0 * (r - w)); st.add_vertex(d0 * r); st.add_vertex(d1 * r)
			st.add_vertex(d0 * (r - w)); st.add_vertex(d1 * r); st.add_vertex(d1 * (r - w))
	band.call(1.0, 0.035, 1.0); band.call(0.9, 0.015, 0.8); band.call(0.55, 0.02, 0.9); band.call(0.2, 0.03, 1.0)
	for i in points * 2:
		var a0 := TAU * float(i) / float(points * 2)
		var a1 := TAU * float(i + points - 1) / float(points * 2)
		var p0 := Vector3(cos(a0), 0, sin(a0)) * 0.88; var p1 := Vector3(cos(a1), 0, sin(a1)) * 0.88
		var side := (p1 - p0).cross(Vector3.UP).normalized() * 0.012
		st.set_color(Color(1, 1, 1, 0.85))
		st.add_vertex(p0 - side); st.add_vertex(p0 + side); st.add_vertex(p1 + side)
		st.add_vertex(p0 - side); st.add_vertex(p1 + side); st.add_vertex(p1 - side)
	return st.commit()

static func mesh_node(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func column(parent: Node3D, radius: float, height: float, material: Material, sides: int = 20, top: float = -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = radius if top < 0 else top; c.bottom_radius = radius; c.height = height
	c.radial_segments = sides; c.rings = 1; c.cap_top = false; c.cap_bottom = false
	return mesh_node(parent, c, material)

static func sphere(parent: Node3D, radius: float, material: Material, segments: int = 24) -> MeshInstance3D:
	var s := SphereMesh.new(); s.radius = radius; s.height = radius * 2.0; s.radial_segments = segments; s.rings = segments / 2
	return mesh_node(parent, s, material)

static func light(parent: Node3D, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new(); l.light_color = color; l.light_energy = energy; l.omni_range = reach
	l.shadow_enabled = false
	parent.add_child(l)
	return l

## Vertical flame sheets: two crossed quads with the flame shader (width × height).
static func flame_sheet(parent: Node3D, width: float, height: float, material: Material) -> Node3D:
	var holder := Node3D.new(); parent.add_child(holder)
	var quad := QuadMesh.new(); quad.size = Vector2(width, height); quad.center_offset = Vector3(0, height * 0.5, 0)
	for k in 2:
		var q := mesh_node(holder, quad, material)
		q.rotation.y = PI * 0.5 * float(k) + 0.3
	return holder

## A stream of billboarded fire puffs pouring along local +Y (a flamethrower, a jet).
## Puffs live in world space so the stream bends as the emitter turns.
static func fire_stream(parent: Node3D, speed: float = 13.0, spread_degrees: float = 11.0, amount: int = 150, life: float = 0.6, colors: Array = []) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount; p.lifetime = life; p.local_coords = false
	p.direction = Vector3.UP; p.spread = spread_degrees
	p.initial_velocity_min = speed * 0.8; p.initial_velocity_max = speed * 1.1
	p.gravity = Vector3(0, 2.0, 0); p.damping_min = 2.0; p.damping_max = 4.0
	p.scale_amount_min = 0.35; p.scale_amount_max = 0.6
	var grow := Curve.new(); grow.add_point(Vector2(0, 0.25)); grow.add_point(Vector2(0.5, 1.4)); grow.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()
	var stops: Array = colors if not colors.is_empty() else [Color(1, 0.97, 0.75, 1), Color(1, 0.62, 0.18, 0.95), Color(0.85, 0.22, 0.05, 0.6), Color(0.25, 0.06, 0.02, 0)]
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	ramp.colors = PackedColorArray(stops)
	p.color_ramp = ramp
	p.angle_min = 0.0; p.angle_max = 360.0
	var quad := QuadMesh.new(); quad.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var tex := GradientTexture2D.new(); tex.fill = GradientTexture2D.FILL_RADIAL; tex.fill_from = Vector2(0.5, 0.5); tex.fill_to = Vector2(1.0, 0.5)
	var soft := Gradient.new(); soft.offsets = PackedFloat32Array([0.0, 0.45, 1.0]); soft.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	tex.gradient = soft; tex.width = 64; tex.height = 64
	m.albedo_texture = tex
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.emitting = true
	return p

static func fade(material: Material, amount: float) -> void:
	if material is StandardMaterial3D:
		var c: Color = material.albedo_color; c.a = clampf(amount, 0.0, 1.0); material.albedo_color = c
	elif material is ShaderMaterial:
		material.set_shader_parameter("strength", clampf(amount, 0.0, 4.0))
