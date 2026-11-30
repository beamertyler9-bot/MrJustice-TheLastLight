extends RefCounted
const Resources = preload("res://scripts/creature_resources.gd")
const Art = preload("res://scripts/cast_art.gd")
const NAMES = {"moth": "Starwing Moth", "hare": "Fernhare", "deer": "Glimmerstag", "fox": "Mistrunner Fox", "bird": "Dawnbell Songbird", "boar": "Mossbrow Boar"}
const MOTH_COLORS = ["#303b67", "#275a63", "#624365", "#414f56", "#344c74", "#635040", "#4c406e", "#684850", "#365951"]
static func build(body: Node3D, species: String, _index: int = 0) -> Dictionary:
 var data = Resources.attach(body, "wild_" + species)
 body.name = NAMES[species]
 return data.rig
static var wing_materials := {}
## The moth's wings carry a pale painted pattern; each region tints it its own colour.
static func moth_wing_material(region: int) -> StandardMaterial3D:
 var r := clampi(region, 0, MOTH_COLORS.size() - 1)
 if wing_materials.has(r): return wing_materials[r]
 var m := StandardMaterial3D.new()
 m.vertex_color_use_as_albedo = true
 m.albedo_color = Color(MOTH_COLORS[r]).lightened(0.42)
 m.roughness = 0.9
 m.emission_enabled = true
 m.emission = Color(MOTH_COLORS[r]).lightened(0.5)
 m.emission_energy_multiplier = 0.08
 wing_materials[r] = m
 return m
