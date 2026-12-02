extends RefCounted
## The arsenal: every tool and weapon tier, the ores and ingots they are forged from, and
## the forge recipes. crafting.gd merges these tables into its own, so this file is the
## one place to change the progression.
##
##   Stone    sticks and rocks, made at a crafting table
##   Iron     iron ore, smelted into iron ingots at a forge
##   Steel    iron ore refined with coal into steel ingots
##   Mythril  mythril ore (needs a steel pickaxe)
##   Ember    ember ore (needs a mythril pickaxe); every ember weapon burns
##   Sunsteel iron ore struck by Judgement Pillar or Lantern Beam starts to glow; mined (with
##            an ember pickaxe) it gives sunsteel ore, refined with crystal into ingots
##
## Every metal tool and weapon is made at a forge.

const TIERS := {
	"stone": {"name": "Stone", "rank": 1, "metal": "stone"},
	"iron": {"name": "Iron", "rank": 2, "metal": "iron_ingot"},
	"steel": {"name": "Steel", "rank": 3, "metal": "steel_ingot"},
	"mythril": {"name": "Mythril", "rank": 4, "metal": "mythril_ingot"},
	"ember": {"name": "Ember", "rank": 5, "metal": "ember_ingot"},
	"sunsteel": {"name": "Sunsteel", "rank": 6, "metal": "sunsteel_ingot"},
}

## The pickaxe rank each deposit needs.
const ORE_RANK := {"stone": 1, "coal": 1, "iron": 1, "crystal": 1, "mythril_ore": 3, "ember_ore": 4, "sunsteel_ore": 5}

## class: how it is held and swung. sword | axe | pickaxe | mace | lance | spear | halberd |
## warhammer | daggers | rapier | katana | staff | orb
const GEAR := {
	"makeshift_axe": {"name": "Makeshift axe", "class": "axe", "tier": "stone", "damage": 1, "reach": 2.2, "speed": 0.9},
	"stone_sword": {"name": "Stone sword", "class": "sword", "tier": "stone", "damage": 2, "reach": 2.4, "speed": 1.0},
	"stone_axe": {"name": "Stone axe", "class": "axe", "tier": "stone", "damage": 2, "reach": 2.2, "speed": 1.0},
	"stone_pickaxe": {"name": "Stone pickaxe", "class": "pickaxe", "tier": "stone", "damage": 2, "reach": 2.3, "speed": 0.9},
	"iron_blade": {"name": "Iron sword", "class": "sword", "tier": "iron", "damage": 3, "reach": 2.5, "speed": 1.05},
	"iron_axe": {"name": "Iron axe", "class": "axe", "tier": "iron", "damage": 3, "reach": 2.3, "speed": 1.05},
	"iron_pickaxe": {"name": "Iron pickaxe", "class": "pickaxe", "tier": "iron", "damage": 3, "reach": 2.4, "speed": 0.95},
	"steel_sword": {"name": "Steel sword", "class": "sword", "tier": "steel", "damage": 3, "reach": 2.6, "speed": 1.1},
	"steel_axe": {"name": "Steel axe", "class": "axe", "tier": "steel", "damage": 3, "reach": 2.3, "speed": 1.1},
	"steel_pickaxe": {"name": "Steel pickaxe", "class": "pickaxe", "tier": "steel", "damage": 3, "reach": 2.4, "speed": 1.0},
	"steel_lance": {"name": "Steel lance", "class": "lance", "tier": "steel", "damage": 4, "reach": 3.1, "speed": 0.95},
	"steel_halberd": {"name": "Steel halberd", "class": "halberd", "tier": "steel", "damage": 5, "reach": 3.0, "speed": 0.8},
	"steel_mace": {"name": "Steel mace", "class": "mace", "tier": "steel", "damage": 4, "reach": 2.3, "speed": 0.95},
	"mythril_sword": {"name": "Mythril sword", "class": "sword", "tier": "mythril", "damage": 4, "reach": 2.7, "speed": 1.15, "special": "mythril_arc"},
	"mythril_axe": {"name": "Mythril axe", "class": "axe", "tier": "mythril", "damage": 4, "reach": 2.3, "speed": 1.15},
	"mythril_pickaxe": {"name": "Mythril pickaxe", "class": "pickaxe", "tier": "mythril", "damage": 4, "reach": 2.4, "speed": 1.05},
	"mythril_spear": {"name": "Mythril spear", "class": "spear", "tier": "mythril", "damage": 4, "reach": 3.2, "speed": 1.05},
	"mythril_daggers": {"name": "Mythril daggers", "class": "daggers", "tier": "mythril", "damage": 2, "reach": 2.0, "speed": 1.6},
	"mythril_rapier": {"name": "Mythril rapier", "class": "rapier", "tier": "mythril", "damage": 4, "reach": 2.9, "speed": 1.3},
	"ember_sword": {"name": "Ember sword", "class": "sword", "tier": "ember", "damage": 5, "reach": 2.7, "speed": 1.15, "element": "fire", "special": "ember_phoenix"},
	"ember_axe": {"name": "Ember axe", "class": "axe", "tier": "ember", "damage": 5, "reach": 2.3, "speed": 1.15, "element": "fire"},
	"ember_pickaxe": {"name": "Ember pickaxe", "class": "pickaxe", "tier": "ember", "damage": 5, "reach": 2.4, "speed": 1.05, "element": "fire"},
	"ember_katana": {"name": "Flaming katana", "class": "katana", "tier": "ember", "damage": 5, "reach": 2.8, "speed": 1.25, "element": "fire"},
	"ember_warhammer": {"name": "Ember warhammer", "class": "warhammer", "tier": "ember", "damage": 7, "reach": 2.6, "speed": 0.7, "element": "fire"},
	"fire_staff": {"name": "Fire staff", "class": "staff", "tier": "ember", "damage": 0, "reach": 18.0, "speed": 1.0, "magic": true,
		"spells": ["staff_fireball", "staff_flamethrower", "staff_plasma_beam", "staff_meteor_shower"]},
	"sunsteel_sword": {"name": "Sunsteel sword", "class": "sword", "tier": "sunsteel", "damage": 6, "reach": 2.8, "speed": 1.2, "element": "light", "special": "sunsteel_judgement"},
	"sunsteel_axe": {"name": "Sunsteel axe", "class": "axe", "tier": "sunsteel", "damage": 6, "reach": 2.3, "speed": 1.2, "element": "light"},
	"sunsteel_pickaxe": {"name": "Sunsteel pickaxe", "class": "pickaxe", "tier": "sunsteel", "damage": 6, "reach": 2.4, "speed": 1.1, "element": "light"},
	"sunsteel_lance": {"name": "Sunsteel lance", "class": "lance", "tier": "sunsteel", "damage": 7, "reach": 3.4, "speed": 1.05, "element": "light", "special": "solar_railgun"},
	"sun_orb": {"name": "Sunsteel orb", "class": "orb", "tier": "sunsteel", "damage": 0, "reach": 18.0, "speed": 1.0, "magic": true,
		"spells": ["orb_black_hole", "orb_shadow_erase", "orb_spirit_bomb", "orb_seraph_rift"]},
	# Regional and legendary blades, kept from earlier versions.
	"obsidian_blade": {"name": "Obsidian blade", "class": "sword", "tier": "steel", "damage": 3, "reach": 2.6, "speed": 1.1, "look": "obsidian"},
	"prism_saber": {"name": "Prism saber", "class": "sword", "tier": "mythril", "damage": 4, "reach": 2.8, "speed": 1.15, "look": "prism"},
	"dawn_blade": {"name": "Dawn blade", "class": "sword", "tier": "mythril", "damage": 5, "reach": 2.85, "speed": 1.1, "look": "dawn"},
}

const SPECIALS := {
	"mythril_arc": {"name": "Mythril Arc", "cooldown": 7.0, "color": "#7fd2ff", "text": "A crescent of blue magic sweeps out ahead."},
	"ember_phoenix": {"name": "Phoenix Cross", "cooldown": 14.0, "color": "#ff7a2a", "text": "An X of fire, then a phoenix crashes down from the sky."},
	"solar_railgun": {"name": "Solar Railgun", "cooldown": 24.0, "color": "#ffd84a", "text": "The point spins up, splits into four rails and fires a charged beam of sunfire."},
	"sunsteel_judgement": {"name": "Final Judgement", "cooldown": 30.0, "color": "#ffe27a", "text": "Wings and halo lift you skyward; a colossal Judgement Pillar falls."},
}

const MATERIALS := {
	"coal": {"name": "Coal", "description": "Black seams in grey rock; mine it with any pickaxe. Burns hot enough to refine iron into steel.", "buy": 4, "sell": 1, "glyph": "●"},
	"iron_ingot": {"name": "Iron ingot", "description": "Iron ore smelted at a forge. Forge it into iron tools and weapons.", "buy": 16, "sell": 5, "glyph": "▬"},
	"steel_ingot": {"name": "Steel ingot", "description": "Iron ore refined with coal at a forge: harder and keener than iron.", "buy": 0, "sell": 9, "glyph": "▬"},
	"mythril_ore": {"name": "Mythril ore", "description": "Blue-glinting ore from deep, cold rock. Needs a steel pickaxe.", "buy": 0, "sell": 8, "glyph": "◆"},
	"mythril_ingot": {"name": "Mythril ingot", "description": "Mythril ore smelted with coal. Light, strong and faintly singing.", "buy": 0, "sell": 16, "glyph": "▬"},
	"ember_ingot": {"name": "Ember ingot", "description": "Ember ore smelted with coal. It never quite cools.", "buy": 0, "sell": 22, "glyph": "▬"},
	"sunsteel_ore": {"name": "Sunsteel ore", "description": "Iron ore that drank holy light until it glowed sun yellow. Needs an ember pickaxe to mine.", "buy": 0, "sell": 26, "glyph": "✹"},
	"sunsteel_ingot": {"name": "Sunsteel ingot", "description": "Sunsteel ore refined with crystal at a forge. Warm as a held sunrise.", "buy": 0, "sell": 40, "glyph": "▬"},
	"forge": {"name": "Forge", "description": "A stone forge and anvil. Place it, then smelt ore and forge every metal tool and weapon. Towns have one too.", "buy": 0, "sell": 6, "glyph": "▲"},
}

const NEW_INVENTORY := ["coal", "iron_ingot", "steel_ingot", "mythril_ore", "mythril_ingot", "ember_ingot", "sunsteel_ore", "sunsteel_ingot", "forge"]

## Shapes on the 3 × 3 grid. M is the tier's metal (stone for stone tools), S a stick,
## W timber, T string, C crystal, K coal.
const SHAPES := {
	"sword": [".M.", ".M.", ".S."],
	"axe": ["MM.", "MS.", ".S."],
	"pickaxe": ["MMM", ".S.", ".S."],
	"lance": ["..M", ".WM", "W.."],
	"halberd": ["MM.", "MW.", ".W."],
	"mace": ["M.M", ".M.", ".S."],
	"spear": ["..M", ".S.", "S.."],
	"daggers": ["M.M", "S.S"],
	"rapier": [".M.", ".M.", "MSM"],
	"katana": ["..M", ".M.", "T.."],
	"warhammer": ["MMM", "MW.", ".W."],
	"staff": ["MCM", ".W.", ".W."],
	"orb": [".M.", "MCM", ".M."],
}

const LEGACY_SHAPES := {
	"obsidian_blade": {"rows": [".O.", ".O.", "IS."], "cells": {"O": "obsidian", "I": "iron_ingot", "S": "stick"}},
	"prism_saber": {"rows": [".P.", "CP.", ".S."], "cells": {"P": "prism_shard", "C": "crystal", "S": "steel_ingot"}},
}

## Smelting and refining at the forge.
const SMELTING := {
	"iron_ingot": {"rows": ["I"], "cells": {"I": "iron"}, "amount": 1, "text": "Smelt one iron ore into an iron ingot."},
	"steel_ingot": {"rows": ["IK"], "cells": {"I": "iron", "K": "coal"}, "amount": 1, "text": "Refine iron ore with coal into a steel ingot."},
	"mythril_ingot": {"rows": ["MK"], "cells": {"M": "mythril_ore", "K": "coal"}, "amount": 1, "text": "Smelt mythril ore with coal into a mythril ingot."},
	"ember_ingot": {"rows": ["EK"], "cells": {"E": "ember_ore", "K": "coal"}, "amount": 1, "text": "Smelt ember ore with coal into an ember ingot."},
	"sunsteel_ingot": {"rows": ["SC"], "cells": {"S": "sunsteel_ore", "C": "crystal"}, "amount": 1, "text": "Refine sunsteel ore with crystal into a sunsteel ingot."},
}

const FORGE_RECIPE := {"rows": ["SSS", "SKS", "SSS"], "cells": {"S": "stone", "K": "coal"}}

const CLASS_NOUN := {"sword": "sword", "axe": "axe", "pickaxe": "pickaxe", "lance": "one-handed lance", "halberd": "halberd", "mace": "flanged mace",
	"spear": "spear", "daggers": "pair of daggers", "rapier": "rapier", "katana": "katana", "warhammer": "two-handed warhammer", "staff": "staff", "orb": "orb"}

static func gear(id: String) -> Dictionary:
	return GEAR.get(id, {})

static func rank(id: String) -> int:
	return int(TIERS.get(str(GEAR.get(id, {}).get("tier", "")), {}).get("rank", 0))

static func weapon_class(id: String) -> String:
	return str(GEAR.get(id, {}).get("class", "fists" if id == "fists" else ("grimoire" if id == "grimoire" else "")))

static func element(id: String) -> String:
	return str(GEAR.get(id, {}).get("element", ""))

static func special(id: String) -> Dictionary:
	var key := str(GEAR.get(id, {}).get("special", ""))
	if key == "": return {}
	var out: Dictionary = SPECIALS[key].duplicate()
	out["id"] = key
	return out

static func spells(id: String) -> Array:
	return GEAR.get(id, {}).get("spells", [])

static func is_caster(id: String) -> bool:
	return id == "grimoire" or bool(GEAR.get(id, {}).get("magic", false))

static func tier_name_for_rank(value: int) -> String:
	for key in TIERS:
		if int(TIERS[key].rank) == value: return str(TIERS[key].name).to_lower()
	return "stronger"

static func ore_rank(item: String) -> int:
	return int(ORE_RANK.get(item, 1))

static func _tool_of(id: String) -> String:
	var c := weapon_class(id)
	return c if c in ["axe", "pickaxe"] else ""

static func _description(id: String) -> String:
	var g: Dictionary = GEAR[id]
	var tier: Dictionary = TIERS[g.tier]
	var bits := []
	match str(g["class"]):
		"pickaxe": bits.append("Tier %d pickaxe: mines %s." % [tier.rank, _mines(int(tier.rank))])
		"axe": bits.append("Tier %d axe: fells trees in %s." % [tier.rank, "fewer blows" if int(tier.rank) > 1 else "a few blows"])
		"staff": bits.append("Holds four fire spells: Fireball, Flamethrower, Plasma Beam and Meteor Shower. You cannot use the grimoire while holding it.")
		"orb": bits.append("Holds four sunsteel spells: Black Hole, Shadow Erasure, Sun Bomb and the Seraph Rift.")
		_: bits.append("Tier %d %s. %d damage." % [tier.rank, CLASS_NOUN[g["class"]], int(g.damage)])
	if g.get("element", "") == "fire": bits.append("Sets foes burning.")
	if g.has("special"): bits.append("Special: " + str(SPECIALS[g.special].name) + " — " + str(SPECIALS[g.special].text))
	if g.tier == "stone": bits.append("Craft at a crafting table from stone and sticks.")
	else: bits.append("Forge it from %s." % _needs_text(id))
	return " ".join(bits)

static func _mines(rank_value: int) -> String:
	var names := []
	for item in ["stone", "coal", "iron", "mythril_ore", "ember_ore", "sunsteel_ore"]:
		if int(ORE_RANK[item]) <= rank_value: names.append({"stone": "stone", "coal": "coal", "iron": "iron", "mythril_ore": "mythril", "ember_ore": "ember", "sunsteel_ore": "sunsteel"}[item])
	return ", ".join(names)

static func _cells(id: String) -> Dictionary:
	var g: Dictionary = GEAR[id]
	var metal: String = TIERS[g.tier].metal
	if LEGACY_SHAPES.has(id): return {"rows": LEGACY_SHAPES[id].rows, "cells": LEGACY_SHAPES[id].cells}
	return {"rows": SHAPES[g["class"]], "cells": {"M": metal, "S": "stick", "W": "wood", "T": "string", "C": "crystal", "K": "coal"}}

static func _needs(rows: Array, cells: Dictionary) -> Dictionary:
	var needs := {}
	for row in rows:
		for symbol in row:
			if symbol == ".": continue
			var item: String = cells[symbol]
			needs[item] = int(needs.get(item, 0)) + 1
	return needs

static func _needs_text(id: String) -> String:
	var shape := _cells(id)
	var needs := _needs(shape.rows, shape.cells)
	var parts := []
	for item in needs:
		var label := str(MATERIALS.get(item, {}).get("name", {"stick": "stick", "wood": "timber", "string": "string", "crystal": "crystal", "stone": "stone", "obsidian": "obsidian", "prism_shard": "prism shard"}.get(item, item))).to_lower()
		parts.append("%d %s" % [int(needs[item]), label])
	return ", ".join(parts)

## ITEMS entries for crafting.gd.
static func items() -> Dictionary:
	var out := {}
	for id in MATERIALS: out[id] = MATERIALS[id].duplicate()
	for id in GEAR:
		out[id] = {"name": GEAR[id].name, "description": _description(id), "buy": 0, "sell": 0, "glyph": "✦"}
	return out

## WEAPONS entries for crafting.gd.
static func weapons() -> Dictionary:
	var out := {}
	for id in GEAR:
		var g: Dictionary = GEAR[id]
		var row := {"name": g.name, "damage": int(g.damage), "reach": float(g.reach), "speed": float(g.speed), "tool": _tool_of(id), "tier": rank(id), "class": g["class"]}
		if g.get("magic", false): row["magic"] = true
		if g.has("element"): row["element"] = g.element
		out[id] = row
	return out

static func _category(id: String) -> String:
	return "Tools" if _tool_of(id) != "" else "Weapons"

## RECIPES and PATTERNS entries for crafting.gd.
static func recipes() -> Dictionary:
	var out := {}
	for id in GEAR:
		if id in ["makeshift_axe", "dawn_blade"]: continue
		var shape := _cells(id)
		var forged: bool = GEAR[id].tier != "stone"
		out[id] = {"name": GEAR[id].name, "category": _category(id), "needs": _needs(shape.rows, shape.cells), "output": id, "amount": 1, "upgrade": false,
			"description": _description(id), "station": "forge" if forged else "bench", "size": 3}
	for id in SMELTING:
		var s: Dictionary = SMELTING[id]
		out[id] = {"name": MATERIALS[id].name, "category": "Smelting", "needs": _needs(s.rows, s.cells), "output": id, "amount": int(s.amount), "upgrade": false,
			"description": str(s.text), "station": "forge", "size": 2}
	out["forge"] = {"name": "Forge", "category": "Camp", "needs": _needs(FORGE_RECIPE.rows, FORGE_RECIPE.cells), "output": "forge", "amount": 1, "upgrade": false,
		"description": "Build a stone forge around a bed of coal: 8 stone, 1 coal.", "station": "bench", "size": 3}
	return out

static func patterns() -> Dictionary:
	var out := {}
	for id in GEAR:
		if id in ["makeshift_axe", "dawn_blade"]: continue
		out[id] = _pattern(_cells(id))
	for id in SMELTING: out[id] = _pattern(SMELTING[id])
	out["forge"] = _pattern(FORGE_RECIPE)
	return out

static func _pattern(shape: Dictionary) -> Dictionary:
	var cells := {}
	for symbol in shape.cells: cells[symbol] = {"item": shape.cells[symbol], "amount": 1}
	return {"rows": shape.rows, "cells": cells}

static func merged(base: Dictionary, extra: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for key in extra: out[key] = extra[key]
	return out
