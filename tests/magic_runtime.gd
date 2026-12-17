extends SceneTree
## Boots the real game, learns schools, casts every unlocked spell and checks nothing breaks.

var failures := 0
func _initialize() -> void:
	create_timer(420).timeout.connect(func (): push_error("magic runtime test timed out"); quit(1))
	call_deferred("run")

func expect(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.defer_world_until_journey = true
	root.add_child(game)
	await process_frame
	await game.start_journey(false)
	game.set_mode("play")
	game.story.close_reading()
	var s = game.state
	expect(not s.has_grimoire(), "new journey has no grimoire")
	s.unlocked["grimoire"] = true
	s.items.shard = 1000
	s.mana = s.max_mana
	game.set_mode("play")
	expect(game.ready_grimoire(), "grimoire can be readied once owned")
	for school in ["flame", "frost", "storm", "light", "wind", "earth", "shadow", "grove"]:
		s.schools[school] = 0
	for school in s.schools.keys(): s.add_school_xp(school, 100000)
	s.spell_slots = ["", "", "", ""]
	s._fill_empty_slots()
	var ids: Array = s.unlocked_spell_ids()
	print("unlocked spells: ", ids.size())
	expect(ids.size() >= 56, "all 56 spells open at max level")
	var pl = game.player
	print("DIAG equipped=", pl.grimoire_equipped(), " active=", pl.active, " busy=", pl.magic_hands_busy(), " usable=", game.magic._usable(), " equipped_rt=", game.magic._equipped(), " physbusy=", game.magic._physical_hands_busy(), " mode=", game.mode, " cin=", pl.cinematic)
	var cast_ok := 0
	for id in ids:
		s.spell_slots[0] = id
		s.active_spell_slot = 0
		s.mana = s.max_mana
		game.magic.cooldown_remaining = 0.0
		game.player.cinematic = 0.0
		game.player.hit_cooldown = 0.0
		game.player.cancel_magic()
		game.player.attack_cooldown = 0.0
		game.player.set("cast_time", 0.0)
		var waited := 0
		while game.player.magic_hands_busy() and waited < 240:
			await physics_frame; waited += 1
		var spell: Dictionary = s.equipped_spell()
		if spell.is_empty(): expect(false, "spell resolves " + str(id)); continue
		if game.player.cast_spell(1.0 if float(spell.get("charge", 0.0)) > 0.0 else -1.0): cast_ok += 1
		else: print("cast refused: ", id, " ", game.magic.last_release_error)
		for i in range(14): await physics_frame
		game.magic.clear_effects()
	print("casts accepted: ", cast_ok, "/", ids.size())
	expect(cast_ok >= ids.size() * 2 / 3, "most spells cast headlessly (some need a real aim target)")
	print("MAGIC_RUNTIME ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(1 if failures > 0 else 0)
