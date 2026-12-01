extends RefCounted
## Dresses the townsfolk. Each person is one of the baked bodies (race x sex x outfit, made by
## tools/bake_townsfolk.gd) with rigid head pieces (hair, beard, hat) on the head bone, and a
## palette of skin, hair and cloth colours fed to the townsfolk shader.
##
## Clothing colours follow what village dyers had: undyed linen and wool, woad blues, madder
## reds and russets, weld yellows, walnut browns and greens from woad over weld, with the
## richer and darker dyes kept for merchants, scholars and the watch.

const DIR := "res://assets/cast/townsfolk/"
const SHADER := preload("res://shaders/townsfolk.gdshader")
const Appearance = preload("res://scripts/resident_appearance.gd")

static var _scenes: Dictionary = {}
static var _pieces: Dictionary = {}
static var _materials: Dictionary = {}

const FEMALE_NAMES := ["Ada", "Cora", "Della", "Fenna", "Hesta", "Junia", "Lira", "Nessa", "Pella", "Rhea", "Tamsin", "Una", "Willa", "Juniper", "Tansy", "Lethiel", "Nim", "Rowan", "Mira", "Elsa", "Greta", "Hilde", "Ida", "Maren", "Odile", "Rosa", "Sela", "Thea", "Vera"]
const MALE_NAMES := ["Bram", "Bramm", "Edric", "Galen", "Ivo", "Kellan", "Milo", "Orin", "Orrin", "Soren", "Venn", "Tobin", "Pip", "Aldo", "Bernt", "Cass", "Dorian", "Ewan", "Finn", "Gus", "Hob", "Jory", "Lew", "Mort", "Ned", "Osric", "Piet", "Rolf", "Sten", "Tam", "Ulf", "Wim"]
const RACES := ["human", "elf", "dwarf", "orc", "smallfolk"]
const OUTFITS := ["work", "smith", "apron", "merchant", "robe", "guard", "traveller"]

const OUTFIT_FOR := {"smith": "smith", "workshop": "smith", "baker": "apron", "bakery": "apron", "gardener": "apron",
	"merchant": "merchant", "stores": "merchant", "inn": "merchant", "innkeeper": "merchant", "clerk": "merchant",
	"wizard": "robe", "library": "robe", "weaver": "robe", "herbalist": "robe", "scholar": "robe",
	"guard": "guard", "forester": "traveller", "porter": "traveller", "ranger": "traveller", "traveller": "traveller"}

const SKIN_TONES := {
	"human": ["#f1c9a5", "#e0ac83", "#c68a62", "#a86d4a", "#7f4f35", "#5c3a28"],
	"elf": ["#f3d8c0", "#e8c4a2", "#d9b28f", "#c79a76"],
	"dwarf": ["#e9b896", "#d39a74", "#b77c58", "#93603f"],
	"orc": ["#7d8f5a", "#6e8456", "#8a9466", "#6a7a5c", "#94875e"],
	"smallfolk": ["#f0c7a1", "#e2b088", "#cf9a72", "#a97350"],
}
const HAIR_TONES := ["#2b211b", "#3d2a1e", "#5a3b26", "#7a5232", "#9c6a3a", "#b98a4e", "#d7b674", "#8a3a22", "#1d1d22", "#6a6560"]
const GREY := ["#b9b6ae", "#d4d1c8", "#9c9890"]
const HAIR_STYLES := {
	"human": {"m": ["crop", "swept", "curls", "fringe_bald", "long", "ponytail"], "f": ["bun", "long", "braids", "low_bun", "waves", "ponytail"]},
	"elf": {"m": ["long", "silver_long", "ponytail", "swept"], "f": ["long", "waves", "braids", "low_bun"]},
	"dwarf": {"m": ["crop", "fringe_bald", "swept", "long"], "f": ["braids", "bun", "low_bun"]},
	"orc": {"m": ["topknot", "crop", "ponytail"], "f": ["topknot", "braids", "ponytail"]},
	"smallfolk": {"m": ["curls", "mop"], "f": ["curls", "mop", "low_bun"]},
}
const BEARDS := {"human": ["", "short", "full", "goatee", "moustache", "short"], "elf": [""], "dwarf": ["braided", "long", "full"],
	"orc": [""], "smallfolk": [""]}
## Dyes: [linen/shirt, lower, outer, trim, leather]
const DYES := {
	"plain": ["#e4dccb", "#6b5a48", "#7d8b63", "#c9a45c", "#5e4030"],
	"woad": ["#e8e1d2", "#4d4a46", "#4f6f93", "#d6b25e", "#5a3c2b"],
	"madder": ["#ede3d2", "#5c4b3d", "#a2483a", "#e0c27a", "#4e3426"],
	"weld": ["#efe7d6", "#6a5f52", "#c79a3a", "#7d5a8a", "#5b3e2a"],
	"walnut": ["#ddd2bf", "#4f4034", "#7a5a3e", "#b98d4a", "#3f2a1e"],
	"green": ["#e6e0cf", "#5a4c3e", "#5f7c4a", "#c7a35a", "#4d3424"],
	"russet": ["#eadfcb", "#4e4239", "#8a5233", "#d9b870", "#47301f"],
	"slate": ["#e3ded3", "#3e3c3c", "#596872", "#b7b9bb", "#3a2a20"],
}
const RICH := {
	"merchant": ["#f0e8da", "#3b3330", "#6a2f45", "#d9b45a", "#3b2618"],
	"robe": ["#4a5a86", "#3a3a4a", "#2f3a5e", "#d9c27a", "#3b2a1e"],
	"guard": ["#cfc6b2", "#3f3a35", "#7a2f2f", "#e0c070", "#3c2a1d"],
}


static func _pick(list: Array, seed: int, salt: int):
	return list[posmod(seed * 31 + salt * 977 + salt * salt * 13, list.size())]


## Everything about how a person looks, from their id, race and role.
static func look(id: String, race: String, role: String, coat: Color, name := "") -> Dictionary:
	if not race in RACES: race = "human"
	var d: Dictionary = Appearance.design(id, race, role, coat)
	var seed := absi(hash(id))
	var female: bool = d.feminine
	# Go by the first name where it is clearly a man's or a woman's.
	for word in name.split(" "):
		if word in FEMALE_NAMES or word in ["Auntie", "Mistress", "Madam", "Granny"]: female = true; break
		if word in MALE_NAMES or word in ["Uncle", "Master", "Sir", "Old"]: female = false; break
	var outfit: String = OUTFIT_FOR.get(role, "work")
	match str(d.costume):
		"spellwright_robe", "herbalist_layers", "layered_tunic": outfit = "robe"
		"smith_apron", "bramm_apron", "hester_apron": outfit = "smith"
		"linen_apron", "honey_apron": outfit = "apron"
		"rowan_shawl", "market_coat": outfit = "merchant"
		"watch_coat": outfit = "guard"
	var sex := "f" if female else "m"
	var hair: String = _pick(HAIR_STYLES[race][sex], seed, 1)
	var beard := ""
	if not female: beard = _pick(BEARDS[race], seed, 2)
	var hat := ""
	match outfit:
		"guard": hat = "helmet"
		"apron": hat = ("baker" if role in ["baker", "bakery"] else ("straw" if role == "gardener" else ("kerchief" if female else "")))
		"robe": hat = "wizard" if role == "wizard" else ""
		"merchant": hat = "coif" if female and seed % 3 == 0 else ("flat_cap" if not female and seed % 4 == 0 else "")
		"traveller": hat = "straw" if seed % 5 == 0 else ""
		"work": hat = "flat_cap" if not female and seed % 5 == 1 else ("kerchief" if female and seed % 4 == 1 else "")
	if hat in ["wizard", "helmet", "baker"] and hair in ["topknot", "silver_long"]: hair = "crop"
	# Long-haired men keep a beard so they read as men at a distance.
	if not female and race == "human" and beard == "" and hair in ["long", "ponytail"]: beard = "short"
	if str(d.hair) == "silver_beard": hair = "silver_long"; beard = "" if female else "long"
	if str(d.hair) in ["silver_bun", "dark_bun", "honey_curls"]: hair = {"silver_bun": "bun", "dark_bun": "bun", "honey_curls": "curls"}[str(d.hair)]
	if str(d.hair) == "copper_braids": hair = "braids"
	if str(d.hair) == "braided_beard":
		if female: hair = "braids"
		else: beard = "braided"
	if str(d.hair) == "long_waves": hair = "waves"
	if str(d.hair) == "tied_orc": hair = "topknot" if hat == "" else "crop"
	var skin := Color(_pick(SKIN_TONES[race], seed, 3))
	if race == "orc" and str(d.id) == "brindlewick_smith": skin = Color("#7a8053")
	var hair_color := Color(_pick(HAIR_TONES, seed, 4))
	if int(d.age) >= 2: hair_color = Color(_pick(GREY, seed, 5))
	if str(d.id) in ["brindlewick_merchant", "brindlewick_baker", "ironbell_smith", "brindlewick_gardener", "ironbell_merchant", "brindlewick_smith"]:
		hair_color = d.hair_color; skin = d.skin
	if race == "elf" and seed % 3 == 0: hair_color = Color(["#e8dcae", "#d8d2c4", "#c9a35e"][seed % 3])
	var dye: Array = RICH.get(outfit, _pick(DYES.values(), seed, 6))
	var cloth_a := Color(dye[0]); var cloth_b := Color(dye[1]); var cloth_c := Color(dye[2]); var trim := Color(dye[3]); var leather := Color(dye[4])
	# The game's own coat colour for this person tints their outer garment.
	cloth_c = cloth_c.lerp(coat, 0.35)
	if outfit == "robe" and role != "wizard": cloth_a = Color(_pick(["#5f7c4a", "#7a5a3e", "#4f6f93", "#8a5233", "#6b4f7a"], seed, 7)); cloth_c = cloth_a.darkened(0.25)
	if d.region == "sunspire": cloth_a = cloth_a.lightened(0.1); cloth_c = cloth_c.lightened(0.12)
	elif d.region == "frostharbor": cloth_c = cloth_c.darkened(0.1); cloth_b = cloth_b.darkened(0.1)
	var palette := {"skin": skin, "hair": hair_color, "cloth_a": cloth_a, "cloth_b": cloth_b, "cloth_c": cloth_c, "trim": trim, "leather": leather, "metal": Color("#a8a8a2") if outfit == "guard" else Color("#b8a26a")}
	var body := "%s_%s_%s" % [race, sex, outfit]
	var size := 1.0 + (float(seed % 9) - 4.0) * 0.008
	return {"id": d.id, "race": race, "female": female, "outfit": outfit, "body": body, "hair": hair, "beard": beard, "hat": hat,
		"palette": palette, "size": size, "region": d.region, "role": role}


static func material(palette: Dictionary) -> ShaderMaterial:
	var key := ""
	for k in palette: key += (palette[k] as Color).to_html(false)
	if _materials.has(key): return _materials[key]
	var m := ShaderMaterial.new(); m.shader = SHADER
	for k in palette: m.set_shader_parameter(k, palette[k])
	if _materials.size() > 96: _materials.erase(_materials.keys()[0])
	_materials[key] = m
	return m


static func available() -> bool:
	return ResourceLoader.exists(DIR + "human_m_work.scn")


## Builds the person's rig under `parent`. Returns the rig root (with Armature/Skeleton3D and
## the ResidentMotion player), or null if the body is missing.
static func dress(parent: Node3D, l: Dictionary) -> Node3D:
	var path: String = DIR + str(l.body) + ".scn"
	if not _scenes.has(path): _scenes[path] = load(path) if ResourceLoader.exists(path) else null
	if _scenes[path] == null: return null
	var rig: Node3D = _scenes[path].instantiate()
	parent.add_child(rig)
	rig.scale = Vector3.ONE * float(l.size)
	var mat := material(l.palette)
	var skeleton: Skeleton3D = rig.find_children("*", "Skeleton3D", true, false)[0]
	(skeleton.get_node("Body") as MeshInstance3D).material_override = mat
	var head := BoneAttachment3D.new(); head.name = "HeadPieces"; head.bone_name = "Head"; skeleton.add_child(head)
	# Pieces are modelled in the rig's axes about the head; undo this rig's head bone rest turn.
	var unturn := Transform3D(skeleton.get_bone_global_rest(skeleton.find_bone("Head")).basis.inverse(), Vector3.ZERO)
	for kind in ["hair", "beard", "hat"]:
		var style: String = l.get(kind, "")
		if style == "": continue
		var piece_path := DIR + "pieces/%s_%s_%s.res" % [l.race, kind, style]
		if not _pieces.has(piece_path): _pieces[piece_path] = load(piece_path) if ResourceLoader.exists(piece_path) else null
		if _pieces[piece_path] == null: continue
		var mi := MeshInstance3D.new(); mi.name = kind.capitalize(); mi.mesh = _pieces[piece_path]; mi.material_override = mat
		mi.transform = unturn
		head.add_child(mi)
	rig.set_meta("look", l)
	return rig
