extends Node3D
# A side-blast smithing forge: brick hearth with a coal fire pot, a hood and
# chimney to draw the smoke, and an anvil on a stump within arm's reach.
# Every metal tier above stone is made here.
const B = preload("res://scripts/build.gd")
var _light: OmniLight3D
var _clock := 0.0

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("forge")
	set_meta("kind", "workbench")
	set_meta("station", "forge")
	set_meta("label", "Use forge · smelt & smith")
	build_art(self)
	var hearth := BoxShape3D.new(); hearth.size = Vector3(1.3, 0.98, 1.0)
	B.solid(self, Vector3(-0.3, 0.49, 0), hearth)
	var anvil := BoxShape3D.new(); anvil.size = Vector3(0.42, 0.72, 0.6)
	B.solid(self, Vector3(0.74, 0.36, 0.02), anvil)
	_light = OmniLight3D.new()
	_light.light_color = Color("#ff9a45")
	_light.light_energy = 1.4
	_light.omni_range = 3.6
	_light.position = Vector3(-0.3, 1.25, 0.25)
	add_child(_light)

static func build_art(root: Node3D) -> void:
	var brick := B.world_surface("stone", "#86766a")
	var dark_brick := B.world_surface("stone", "#5c5049")
	var iron := B.mat("#3a3a3d", 0.75)
	var steel := B.mat("#5d6266", 0.85)
	var wood := B.world_surface("timber", "#6b4c33")
	var coal := B.mat("#221d1b")
	var ember := B.mat("#ff7a2a", 0.0, 6.0)
	var hot := B.mat("#ffc65a", 0.0, 8.0)
	# Hearth: a waist-high brick table with a darker plinth and a stone lip.
	B.beveled_box(root, Vector3(-0.3, 0.06, 0), Vector3(1.36, 0.12, 1.04), dark_brick)
	B.beveled_box(root, Vector3(-0.3, 0.48, 0), Vector3(1.26, 0.76, 0.96), brick)
	B.beveled_box(root, Vector3(-0.3, 0.9, 0), Vector3(1.34, 0.08, 1.02), dark_brick)
	for row in range(3):
		B.box(root, Vector3(-0.3, 0.22 + row * 0.24, 0.482), Vector3(1.2, 0.018, 0.01), dark_brick)
	# Fire pot: an iron tray sunk into the hearth, heaped with coal and embers.
	B.box(root, Vector3(-0.3, 0.955, 0.05), Vector3(0.62, 0.05, 0.5), iron)
	for i in range(9):
		var a := float(i) * 2.39996
		var r := 0.06 + 0.17 * sqrt(float(i) / 9.0)
		B.ball(root, Vector3(-0.3 + cos(a) * r, 0.99, 0.05 + sin(a) * r * 0.8), Vector3(0.12, 0.07, 0.11), coal if i % 3 else ember)
	B.ball(root, Vector3(-0.3, 1.0, 0.05), Vector3(0.22, 0.06, 0.18), hot)
	B.flame(root, Vector3(-0.3, 1.13, 0.05), Vector3(0.26, 0.26, 0.22))
	# Tuyere and bellows on the left: the air pipe that feeds the fire.
	B.cyl(root, Vector3(-0.98, 0.84, 0.05), 0.045, 0.34, iron).rotation.z = PI * 0.5
	var bellows := B.box(root, Vector3(-1.08, 0.62, 0.05), Vector3(0.14, 0.2, 0.42), B.mat("#5a3b2a"))
	bellows.rotation.x = 0.12
	B.box(root, Vector3(-1.08, 0.74, 0.05), Vector3(0.16, 0.03, 0.46), wood)
	# Hood and chimney, carried on two iron posts at the back corners.
	for x in [-0.86, 0.26]:
		B.box(root, Vector3(x, 1.38, -0.4), Vector3(0.07, 0.9, 0.07), iron)
	var hood := B.cyl(root, Vector3(-0.3, 1.98, -0.12), 0.62, 0.42, iron, false, 0.22)
	hood.scale = Vector3(1.0, 1.0, 0.72)
	B.cyl(root, Vector3(-0.3, 2.58, -0.12), 0.16, 0.8, dark_brick)
	B.cyl(root, Vector3(-0.3, 3.0, -0.12), 0.2, 0.06, iron)
	# Anvil on a stump: horn toward the hearth, heel and hardy hole away.
	B.cyl(root, Vector3(0.74, 0.22, 0.02), 0.2, 0.44, wood, false, 0.18)
	B.box(root, Vector3(0.74, 0.5, 0.02), Vector3(0.26, 0.12, 0.34), steel)
	B.box(root, Vector3(0.74, 0.6, 0.02), Vector3(0.14, 0.1, 0.26), steel)
	B.box(root, Vector3(0.74, 0.69, 0.04), Vector3(0.22, 0.08, 0.42), steel)
	var horn := B.cyl(root, Vector3(0.74, 0.69, -0.28), 0.05, 0.22, steel, false, 0.008)
	horn.rotation.x = -PI * 0.5
	# Tongs and a hammer resting on the anvil face, a quench bucket at its foot.
	B.box(root, Vector3(0.71, 0.745, 0.1), Vector3(0.03, 0.03, 0.3), iron).rotation.y = 0.3
	B.box(root, Vector3(0.79, 0.75, -0.04), Vector3(0.18, 0.03, 0.03), wood)
	B.box(root, Vector3(0.86, 0.76, -0.04), Vector3(0.05, 0.05, 0.08), iron)
	B.cyl(root, Vector3(0.78, 0.13, 0.42), 0.13, 0.26, wood, false, 0.15)
	B.cyl(root, Vector3(0.78, 0.25, 0.42), 0.125, 0.01, B.mat("#2f4c55", 0.3))

func _process(dt: float) -> void:
	if _light == null: return
	_clock += dt
	_light.light_energy = 1.3 + sin(_clock * 7.3) * 0.12 + sin(_clock * 12.9) * 0.08
