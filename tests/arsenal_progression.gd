extends SceneTree
## Walks the whole tool progression on a fresh save: stone gear at a crafting table, the
## forge, then every metal tier smelted and smithed at the forge. Also checks the
## stations, pickaxe tiers against each ore, weapon spells and the arsenal's models.

const State = preload("res://scripts/state.gd")
const Crafting = preload("res://scripts/crafting.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
const Models = preload("res://scripts/weapon_models.gd")
const WeaponSpells = preload("res://scripts/weapon_spells.gd")
const Spellbook = preload("res://scripts/spellbook.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", what)

func craft(state, id: String, bench := false) -> bool:
	return state.craft_recipe(id, false, bench)

func run() -> void:
	var s = State.new()
	s.items["stone"] = 64; s.items["stick"] = 40; s.items["wood"] = 30
	# Stone tier needs a table, not a forge.
	for id in ["stone_sword", "stone_axe", "stone_pickaxe"]:
		check(not craft(s, id, false), id + " needs a table")
		check(craft(s, id, true), id + " crafts at a table")
		check(s.unlocked.get(id, false) == true, id + " unlocked")
	# The forge itself: stone and coal at a table.
	s.items["coal"] = 40
	check(craft(s, "forge", true), "forge crafts at a table")
	check(int(s.items.get("forge", 0)) == 1, "forge item made")
	# Metalwork needs the forge.
	s.items["iron"] = 64
	s.forge_access = false
	check(not craft(s, "iron_ingot", true), "iron ingot refused without a forge")
	s.forge_access = true
	var tiers := {"iron": ["iron_blade", "iron_axe", "iron_pickaxe"],
		"steel": ["steel_sword", "steel_axe", "steel_pickaxe", "steel_lance", "steel_halberd", "steel_mace"],
		"mythril": ["mythril_sword", "mythril_axe", "mythril_pickaxe", "mythril_spear", "mythril_daggers", "mythril_rapier"],
		"ember": ["ember_sword", "ember_axe", "ember_pickaxe", "ember_katana", "ember_warhammer", "fire_staff"],
		"sunsteel": ["sunsteel_sword", "sunsteel_axe", "sunsteel_pickaxe", "sunsteel_lance", "sun_orb"]}
	var ores := {"mythril": "mythril_ore", "ember": "ember_ore", "sunsteel": "sunsteel_ore"}
	for tier in ["iron", "steel", "mythril", "ember", "sunsteel"]:
		# Store the previous tier's gear (the bag has limited slots).
		for done in tiers:
			if done == tier: break
			for old in tiers[done]: s.unlocked.erase(old)
		for old in ["stone_sword", "stone_axe", "stone_pickaxe"]: s.unlocked.erase(old)
		s.inventory_slots()
		if ores.has(tier): s.items[ores[tier]] = 60
		s.items["iron"] = 64; s.items["coal"] = 64
		s.items["crystal"] = 60
		var ingot: String = tier + "_ingot"
		for i in 26:
			check(craft(s, ingot), "smelt %s #%d" % [ingot, i])
		for id in tiers[tier]:
			check(Arsenal.GEAR.has(id), id + " is arsenal gear")
			if not Crafting.RECIPES.has(id):
				check(false, id + " has a recipe"); continue
			check(str(Crafting.RECIPES[id].station) == "forge", id + " is forged")
			s.items["stick"] = 40; s.items["wood"] = 30; s.items["string"] = 20; s.items["planks"] = 20
			var ok: bool = craft(s, id)
			if not ok: print("  needs ", Crafting.RECIPES[id].needs, " have ", s.items.get(ingot, 0))
			check(ok, id + " forges")
			check(Crafting.WEAPONS.has(id), id + " in weapon table")
	# Pickaxe tiers against each ore.
	var expect := {"stone_pickaxe": ["stone", "coal", "iron"], "iron_pickaxe": ["iron"], "steel_pickaxe": ["mythril_ore"],
		"mythril_pickaxe": ["ember_ore"], "ember_pickaxe": ["sunsteel_ore"]}
	for pick in expect:
		for ore in expect[pick]:
			check(Arsenal.rank(pick) >= Arsenal.ore_rank(ore), "%s mines %s" % [pick, ore])
	check(Arsenal.rank("stone_pickaxe") < Arsenal.ore_rank("mythril_ore"), "stone pick can't mine mythril")
	check(Arsenal.rank("iron_pickaxe") < Arsenal.ore_rank("mythril_ore"), "iron pick can't mine mythril")
	check(Arsenal.rank("steel_pickaxe") < Arsenal.ore_rank("ember_ore"), "steel pick can't mine ember")
	check(Arsenal.rank("mythril_pickaxe") < Arsenal.ore_rank("sunsteel_ore"), "mythril pick can't mine sunsteel")
	# Specials and caster spells.
	for id in ["mythril_sword", "ember_sword", "sunsteel_sword"]:
		check(not Arsenal.special(id).is_empty(), id + " has a special")
	for weapon in ["fire_staff", "sun_orb"]:
		var spells: Array = Arsenal.spells(weapon)
		check(spells.size() == 4, weapon + " has four spells")
		for spell_id in spells:
			var recipe: Dictionary = WeaponSpells.recipe(spell_id)
			check(not recipe.is_empty(), spell_id + " is a valid spell")
			check(Spellbook.cost(recipe) <= Spellbook.MAX_MANA, spell_id + " affordable at full mana")
	# Holding a caster weapon swaps in its spells.
	s.unlocked["fire_staff"] = true
	check(s.equip_weapon("fire_staff"), "equip staff")
	check(s.slot_ids() == Arsenal.spells("fire_staff"), "staff spells in the slots")
	# Every gear id builds a model.
	for id in Arsenal.GEAR:
		var holder := Node3D.new(); root.add_child(holder)
		check(Models.build(holder, id), id + " builds a model")
		holder.queue_free()
	# A round trip through the save keeps the new materials, gear and the placed forge.
	s.forge_placed = true; s.forge_position = Vector3(3, 4, 5)
	var path := "user://arsenal_progression_test.json"
	check(s.save_game(path), "save with arsenal state")
	var back = State.new()
	check(back.load_game(path) if back.has_method("load_game") else false, "load arsenal save")
	check(back.forge_placed and back.forge_position.distance_to(Vector3(3, 4, 5)) < 0.01, "forge placement kept")
	check(back.unlocked.get("sun_orb", false) == true or back.unlocked.get("fire_staff", false) == true, "caster weapon kept")
	check(int(back.items.get("coal", 0)) == int(s.items.get("coal", 0)), "coal kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("ARSENAL_PROGRESSION ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(0 if failures == 0 else 1)
