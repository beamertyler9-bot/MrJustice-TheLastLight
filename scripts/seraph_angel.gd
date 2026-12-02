extends Node3D
## A "biblically accurate" angel, after Ezekiel 1 and 10 and Isaiah 6: a great unblinking
## eye at the heart; wheels within wheels (the ophanim) turning on three axes, their rims
## "full of eyes round about"; six wings: two covering the face, two covering the feet and
## two to fly with; and fire moving among them. Every eye turns to watch the camera.
const Fx = preload("res://scripts/arsenal_fx.gd")
var wings: Array[Node3D] = []
var wheels: Array[Node3D] = []
var eyes: Array[Node3D] = []
var heart_eye: Node3D
var awake := 0.0      # 0 = eyes half-lidded, 1 = wide open and burning
var spin := 1.0
var _age := 0.0
var _gold: StandardMaterial3D
var _feather: StandardMaterial3D
var _halo: StandardMaterial3D

func _ready() -> void:
	name = "SeraphAngel"
	_gold = StandardMaterial3D.new()
	_gold.albedo_color = Color("#c99a3e"); _gold.metallic = 0.9; _gold.roughness = 0.3
	_gold.emission_enabled = true; _gold.emission = Color("#ffb84a"); _gold.emission_energy_multiplier = 0.2
	_feather = StandardMaterial3D.new()
	_feather.albedo_color = Color("#fbf4e4"); _feather.roughness = 0.6; _feather.cull_mode = BaseMaterial3D.CULL_DISABLED
	_feather.vertex_color_use_as_albedo = true
	_feather.emission_enabled = true; _feather.emission = Color("#ffe8b8"); _feather.emission_energy_multiplier = 0.35
	_halo = Fx.glow_material(Color("#ffe9a0"), 0.9)
	_build()

func _build() -> void:
	# The heart: one great eye in a corona of light and fire.
	heart_eye = _eye(1.7, Color("#7fd8ff"))
	add_child(heart_eye)
	var corona := Fx.mesh_node(self, Fx.ring(1.8, 3.4, 64), _halo)
	corona.rotation.x = PI * 0.5
	corona.name = "Corona"
	var fire := Fx.flame_material(Color("#fff0c0"), Color("#ff9a2a"), 1.3, 2.6)
	for i in 8:
		var a := TAU * float(i) / 8.0
		var tongue := Fx.flame_sheet(self, 0.9, 2.6, fire)
		tongue.position = Vector3(cos(a) * 1.9, sin(a) * 1.9, 0)
		tongue.rotation.z = a - PI * 0.5
	# Wheels within wheels, each rim set with eyes.
	var radii := [4.4, 5.4, 6.4]
	var tilts := [Vector3(PI * 0.5, 0, 0), Vector3(0, 0, PI * 0.5), Vector3(0.6, 0.0, 0.0)]
	for k in 3:
		var wheel := Node3D.new(); wheel.name = "Wheel%d" % k; add_child(wheel)
		wheel.rotation = tilts[k]
		var torus := TorusMesh.new(); torus.inner_radius = radii[k] - 0.3; torus.outer_radius = radii[k] + 0.3; torus.rings = 56; torus.ring_segments = 8
		var rim := MeshInstance3D.new(); rim.mesh = torus; rim.material_override = _gold; rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wheel.add_child(rim)
		var inner := TorusMesh.new(); inner.inner_radius = radii[k] - 0.62; inner.outer_radius = radii[k] - 0.5; inner.rings = 48; inner.ring_segments = 4
		var band := MeshInstance3D.new(); band.mesh = inner; band.material_override = _gold; wheel.add_child(band)
		var count := 10 + k * 2
		for i in count:
			var a := TAU * float(i) / float(count)
			var e := _eye(0.72, Color("#ffb340") if i % 2 else Color("#4fb7ff"))
			# Set on the outside of the rim so the gold never swallows them.
			e.position = Vector3(cos(a), 0, sin(a)) * (radii[k] + 0.62)
			wheel.add_child(e)
			eyes.append(e)
		wheels.append(wheel)
	# Six wings.
	var spans := [[Vector3(0, 1.4, 0.6), 1.0, 9.0], [Vector3(0, 0.2, -0.4), 0.25, 12.0], [Vector3(0, -1.4, 0.6), -0.55, 8.0]]
	for pair in spans:
		for side in [-1.0, 1.0]:
			var wing := Node3D.new(); add_child(wing)
			wing.position = pair[0] + Vector3(side * 1.2, 0, 0)
			wing.set_meta("side", side); wing.set_meta("lift", pair[1])
			Fx.mesh_node(wing, _wing_mesh(side, pair[2]), _feather)
			wings.append(wing)
	Fx.light(self, Color("#fff0c0"), 3.0, 50.0)

func _eye(radius: float, iris_color: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("radius", radius)
	var white := StandardMaterial3D.new(); white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; white.albedo_color = Color(0.86, 0.84, 0.78)
	Fx.sphere(root, radius, white, 16)
	var iris := Fx.sphere(root, radius * 0.6, Fx.solid_glow(iris_color, 0.9), 12)
	iris.name = "Iris"
	iris.scale = Vector3(1, 1, 0.35); iris.position.z = -radius * 0.86
	var pupil_mat := StandardMaterial3D.new(); pupil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; pupil_mat.albedo_color = Color(0.01, 0.0, 0.02)
	var pupil := Fx.sphere(root, radius * 0.3, pupil_mat, 10)
	pupil.scale = Vector3(1, 1.25, 0.3); pupil.position.z = -radius * 1.05
	# A gold almond-shaped lid ring round the eye, facing out with it.
	var lid_mat := StandardMaterial3D.new(); lid_mat.albedo_color = Color("#d8b25a"); lid_mat.metallic = 0.85; lid_mat.roughness = 0.3
	var ring := TorusMesh.new(); ring.inner_radius = radius * 0.92; ring.outer_radius = radius * 1.12; ring.rings = 20; ring.ring_segments = 6
	var lid := MeshInstance3D.new(); lid.mesh = ring; lid.material_override = lid_mat; lid.rotation.x = PI * 0.5
	lid.scale = Vector3(1.25, 1, 0.8); lid.position.z = -radius * 0.45
	root.add_child(lid)
	return root

## A great wing: a row of long flight feathers fanned from an arm, overlapped by shorter
## coverts. Each feather is a broad leaf with a quill down its middle.
static func _wing_mesh(side: float, span: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shoulder := Vector3.ZERO
	var wrist := Vector3(side * span * 0.42, span * 0.16, 0.0)
	var feather := func(root: Vector3, tip: Vector3, width: float, shade: float, z: float) -> void:
		var axis := tip - root
		var across := Vector3(-axis.y, axis.x, 0).normalized() * width
		var a := root + Vector3(0, 0, z); var b := tip + Vector3(0, 0, z)
		var l := root.lerp(tip, 0.45) + across + Vector3(0, 0, z); var r := root.lerp(tip, 0.45) - across + Vector3(0, 0, z)
		var cb := Color(shade, shade, shade * 0.96, 1.0); var ct := Color(shade * 0.97, shade * 0.95, shade * 0.86, 1.0)
		st.set_color(cb); st.add_vertex(a); st.add_vertex(l); st.set_color(ct); st.add_vertex(b)
		st.set_color(cb); st.add_vertex(a); st.set_color(ct); st.add_vertex(b); st.set_color(cb); st.add_vertex(r)
	for i in 12:
		var f := float(i) / 11.0
		var root := shoulder.lerp(wrist, f)
		var angle := lerpf(-1.25, 0.55, f)
		var length := span * lerpf(0.42, 0.62, sin(f * PI * 0.8))
		var tip := root + Vector3(side * sin(angle + PI * 0.5) * length * 0.35 + side * length * 0.3, -cos(angle + PI * 0.5) * length * 0.2 - length * lerpf(0.9, 0.15, f), 0)
		feather.call(root, tip, length * 0.09, lerpf(0.82, 1.0, f), 0.0)
	for i in 9:
		var f := float(i) / 8.0
		var root := shoulder.lerp(wrist, f * 0.95)
		var tip := root + Vector3(side * span * 0.1, -span * lerpf(0.32, 0.12, f), 0.0)
		feather.call(root, tip, span * 0.045, 1.0, 0.05)
	return st.commit()

func _process(dt: float) -> void:
	_age += dt
	for k in wheels.size():
		var wheel := wheels[k]
		match k:
			0: wheel.rotate_object_local(Vector3.UP, dt * 0.7 * spin)
			1: wheel.rotate_object_local(Vector3.UP, -dt * 0.55 * spin)
			2: wheel.rotate_object_local(Vector3.UP, dt * 0.9 * spin)
	for wing in wings:
		var side: float = wing.get_meta("side"); var lift: float = wing.get_meta("lift")
		var beat := sin(_age * 1.6 + lift * 2.0) * 0.22
		wing.rotation = Vector3(0, side * 0.25, side * (lift + beat))
	var corona: Node3D = get_node_or_null("Corona")
	if corona: corona.rotation.z += dt * 0.4
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null: return
	var look := camera.global_position
	var lid := lerpf(0.5, 0.1, awake)
	for e in eyes + [heart_eye]:
		if not is_instance_valid(e): continue
		var to: Vector3 = look - e.global_position
		if to.length() > 0.1:
			e.global_basis = Basis.looking_at(to.normalized(), Vector3.UP if absf(to.normalized().y) < 0.98 else Vector3.FORWARD)
		var iris: Node3D = e.get_node_or_null("Iris")
		if iris: iris.scale = Vector3(1.0 - lid * 0.6, 1.0 - lid * 0.6, 0.35)
	_gold.emission_energy_multiplier = 0.2 + awake * 0.7 + sin(_age * 7.0) * 0.15 * awake
