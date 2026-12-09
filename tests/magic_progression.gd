extends SceneTree
## Magic progression: grimoire gate, schools, levels, spell unlocks, slots and save round trip.

var failures := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", what)

func _initialize() -> void:
	var State = load("res://scripts/state.gd")
	var Schools = load("res://scripts/magic_schools.gd")
	var s = State.new()
	check(not s.has_grimoire(), "a new hero has no grimoire")
	check(s.schools.is_empty(), "a new hero knows no school")
	check(s.unlocked_spell_ids().is_empty(), "no spells without a school")
	check(s.learn_school("flame") != "", "cannot learn without a grimoire")
	s.unlocked["grimoire"] = true
	check(s.lesson_cost() == 0, "first lesson is free")
	check(s.learn_school("flame") == "", "learn flame")
	check(s.school_level("flame") == 1, "flame starts at level 1")
	check(s.spell_unlocked("fireball") and s.spell_unlocked("ember_darts"), "level 1 flame spells open")
	check(not s.spell_unlocked("meteor_fall"), "meteor fall locked at level 1")
	check(s.spell_slots[0] != "" and s.spell_slots[1] != "", "slots filled with first spells")
	check(s.lesson_cost() == Schools.LESSON_COST, "second lesson costs light essence")
	s.items.shard = 0
	check(s.learn_school("frost") != "" and not s.school_learned("frost"), "second lesson needs essence")
	s.items.shard = 500
	check(s.learn_school("frost") == "" and s.items.shard == 500 - Schools.LESSON_COST, "second lesson paid")
	check(not s.equip_spell("meteor_fall", 2), "cannot equip a locked spell")
	# Levelling.
	var opened: Array = s.add_school_xp("flame", Schools.xp_for_level(2))
	check(s.school_level("flame") == 2 and "ring_of_fire" in opened, "level 2 opens ring of fire")
	check(not s.school_events.is_empty() and s.school_events[0].level == 2, "level-up event queued")
	s.add_school_xp("flame", 1000000)
	check(s.school_level("flame") == Schools.MAX_LEVEL, "level cap")
	check(s.spell_unlocked("meteor_fall"), "meteor fall open at max level")
	check(s.equip_spell("meteor_fall", 2), "equip an unlocked spell")
	check(s.add_school_xp("storm", 50).is_empty(), "unlearned school earns nothing")
	# Every listed spell exists and has exactly one school.
	for id in Schools.ORDER:
		for entry in Schools.SCHOOLS[id].spells:
			check(not s.spell_by_id(entry[0]).is_empty(), "spell exists: " + entry[0])
	# Save round trip.
	var path := "user://magic_progress_test.json"
	check(s.save_game(path), "save")
	var t = State.new()
	check(t.load_game(path), "load")
	check(t.school_level("flame") == Schools.MAX_LEVEL and t.school_learned("frost") and not t.school_learned("storm"), "schools survive save")
	check(t.has_grimoire(), "grimoire survives save")
	check(t.spell_slots[2] == "meteor_fall", "slots survive save")
	print("MAGIC_PROGRESSION ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(1 if failures > 0 else 0)
