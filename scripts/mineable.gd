extends Node3D
const Crafting = preload("res://scripts/crafting.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
## Ore seams drawn onto a rock: colour, metallic, glow.
const ORE_LOOK := {
	"coal": ["#191617", 0.15, 0.0], "iron": ["#b5653c", 0.35, 0.0], "mythril_ore": ["#8fd8ff", 0.3, 2.4],
	"ember_ore": ["#ff6a1e", 0.0, 3.2], "sunsteel_ore": ["#ffd84a", 0.0, 4.5],
}
const ORE_AMOUNT := {"coal": 3, "iron": 2, "mythril_ore": 2, "ember_ore": 2}
var world
var collider: StaticBody3D
var mined := false
var hits_left := 3
var _veins: Node3D

func _ready() -> void:
	add_to_group("mineable")
	add_to_group("interactable")
	add_to_group("batch_dynamic")
	set_meta("kind", "rock")
	if world != null and str(get_meta("item", "stone")) == "iron" and world.state.taken.has("sun_" + str(get_meta("id", ""))):
		set_meta("item", "sunsteel_ore")
	_label()
	if get_meta("dress_ore", false) or str(get_meta("item", "stone")) in ["mythril_ore", "ember_ore", "sunsteel_ore", "coal"]:
		call_deferred("dress")

func _label() -> void:
	var item := str(get_meta("item", "stone"))
	set_meta("label", ("Mine sun-touched iron" if item == "sunsteel_ore" else "Mine " + Crafting.item_name(item)))

## Which ore a scattered field rock holds: coal and iron anywhere, mythril in the crystal and
## grave lands, ember ore in Ashfall Caldera.
static func ore_for(id: String, region: int) -> String:
	var h := absi(hash(id + ":ore")) % 100
	if region == 13 and h < 14: return "ember_ore"
	if region in [14, 15] and h < 12: return "mythril_ore"
	if h >= 72 and h < 88: return "coal"
	if h >= 88: return "iron"
	return "stone"

func tier_needed() -> int:
	return Arsenal.ore_rank(str(get_meta("item", "stone")))

func pick_rank() -> int:
	if world == null: return 0
	var id: String = world.state.equipment
	if Crafting.weapon_metadata(id).get("tool", "") != "pickaxe": return 0
	return maxi(1, Arsenal.rank(id))

func can_mine() -> bool:
	return pick_rank() >= tier_needed()

## Seams of ore set into the rock's upper surface.
func dress() -> void:
	if not is_inside_tree() or mined: return
	if is_instance_valid(_veins): _veins.queue_free()
	var item := str(get_meta("item", "stone"))
	if not ORE_LOOK.has(item): return
	var centre := Vector3(0, 0.15, 0); var radius := 0.55
	if is_instance_valid(collider):
		for shape_node in collider.get_children():
			if shape_node is CollisionShape3D and shape_node.shape is SphereShape3D:
				centre = collider.position + shape_node.position; radius = shape_node.shape.radius
			elif shape_node is CollisionShape3D and shape_node.shape is BoxShape3D:
				centre = collider.position + shape_node.position; radius = shape_node.shape.size.length() * 0.3
	var look: Array = ORE_LOOK[item]
	var B = preload("res://scripts/build.gd")
	var material: Material = B.mat(look[0], look[1], look[2])
	_veins = Node3D.new(); _veins.name = "OreVeins"; add_child(_veins)
	var seed_value := absi(hash(str(get_meta("id", name))))
	var count := 7 if item != "coal" else 6
	for i in count:
		var a := float(i) * 2.39996 + float(seed_value % 360) * 0.0174
		var lift := 0.2 + 0.55 * fmod(float(i) * 0.618 + float(seed_value % 7) * 0.1, 1.0)
		var dir := Vector3(cos(a) * sqrt(1.0 - lift * lift), lift, sin(a) * sqrt(1.0 - lift * lift))
		var at := centre + dir * radius * 0.92
		var size := radius * (0.16 + 0.08 * float(i % 3))
		var piece: MeshInstance3D
		if item in ["mythril_ore", "sunsteel_ore"]:
			piece = B.facet(_veins, at + dir * size * 0.4, Vector3(size * 0.45, size * 1.4, size * 0.45), material)
			piece.look_at_from_position(piece.position, at + dir * 2.0, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
			piece.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
		else:
			piece = B.ball(_veins, at, Vector3(size * 1.4, size * 0.55, size), material)
			piece.look_at_from_position(at, at + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if float(look[2]) > 0.0:
		var light := OmniLight3D.new()
		light.light_color = Color(look[0]); light.light_energy = 0.9 if item != "sunsteel_ore" else 1.6
		light.omni_range = radius * 3.2 + 1.0; light.position = centre + Vector3.UP * radius
		light.distance_fade_enabled = true; light.distance_fade_begin = 30.0; light.distance_fade_length = 10.0
		_veins.add_child(light)

## Struck by Judgement Pillar or Lantern Beam: iron ore drinks in the light and glows sun-gold.
func sun_touch() -> bool:
	if mined or world == null or str(get_meta("item", "stone")) != "iron": return false
	world.state.taken["sun_" + str(get_meta("id", ""))] = true
	set_meta("item", "sunsteel_ore")
	_label()
	dress()
	return true

func hit(strength: int = 1) -> bool:
	if get_meta("kind", "") != "rock" or mined or strength <= 0 or world == null or Crafting.weapon_metadata(world.state.equipment).get("tool", "") != "pickaxe":
		return false
	if not can_mine():
		return false
	var next := maxi(0, hits_left - strength)
	if next == 0:
		var item := str(get_meta("item", "stone"))
		var amount := int(get_meta("amount", 4))
		if item == "sunsteel_ore": amount = 2
		if not world.state.harvest(str(get_meta("id", "")), item, amount):
			return false
		mined = true
		hits_left = 0
		remove_from_group("mineable")
		remove_from_group("interactable")
		if is_instance_valid(collider): collider.collision_layer = 0
		var guide = get_meta("ground_stone_art", false)
		if guide is WeakRef:
			var art = guide.get_ref()
			if is_instance_valid(art): art._hide(int(get_meta("ground_stone_index")))
		queue_free()
	else:
		hits_left = next
	return true
