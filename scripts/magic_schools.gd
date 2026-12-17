extends RefCounted
## Magic progression (0.91). The grimoire is found or bought; the Wizard teaches a school
## of magic (the first is free); using a school and defeating foes with it raises its level,
## and every level can unlock a stronger spell. Schools are listed here with the level at
## which each of their spells opens: [spell id, level].

const MAX_LEVEL := 10
const FIRST_LESSON_FREE := true
const LESSON_COST := 80          # per school already learned, in Light Essence

const SCHOOLS := {
	"flame": {"name": "Flame", "color": "#ff7a2f", "accent": "#ffd36a",
		"blurb": "Fire that burns, flings and falls from the sky. Raw damage and area control.",
		"spells": [["ember_darts", 1], ["fireball", 1], ["ring_of_fire", 2], ["cinder_ward", 3], ["inferno_wave", 4], ["phoenix_dive", 6], ["meteor_fall", 8]]},
	"frost": {"name": "Frost", "color": "#8fd8ff", "accent": "#e8fbff",
		"blurb": "Ice that slows, shatters and walls things off. Patient, powerful control.",
		"spells": [["ice_shard", 1], ["frost_breath", 1], ["ice_wall", 2], ["frozen_orbit", 3], ["frost_nova", 4], ["glacier_spike", 6], ["blizzard", 8]]},
	"storm": {"name": "Storm", "color": "#a9a1ff", "accent": "#fff6a0",
		"blurb": "Lightning that chains between foes and splits the sky. Fast and hard-hitting.",
		"spells": [["spark_jolt", 1], ["skybolt", 1], ["static_field", 2], ["thunder_lance", 3], ["chain_tempest", 4], ["storm_crown", 6], ["thunderclap", 8]]},
	"light": {"name": "Light", "color": "#ffe27a", "accent": "#ffffff",
		"blurb": "Holy radiance that pierces, mends and protects. Beams and blessed ground.",
		"spells": [["glimmer", 1], ["lantern_beam", 1], ["halo_ward", 2], ["radiant_mend", 3], ["prism_fan", 4], ["sunburst", 6], ["judgement_pillar", 8]]},
	"wind": {"name": "Wind", "color": "#9df2c8", "accent": "#e6fff4",
		"blurb": "Air that lifts, pushes and cuts. Mobility and crowd control.",
		"spells": [["gust", 1], ["levitation", 1], ["zephyr_dash", 2], ["updraft", 3], ["gale_ring", 4], ["cyclone_blades", 6], ["tornado", 8]]},
	"earth": {"name": "Earth", "color": "#c9a063", "accent": "#f0d9a8",
		"blurb": "Stone that shields, crushes and shakes the ground. Heavy and dependable.",
		"spells": [["pebble_spray", 1], ["rock_throw", 1], ["stone_skin", 2], ["stone_wall", 3], ["boulder_crash", 4], ["landslide", 6], ["earthquake", 8]]},
	"shadow": {"name": "Shadow", "color": "#9b6bd6", "accent": "#e2c6ff",
		"blurb": "Darkness that slips, snares and swarms. Tricks, traps and fear.",
		"spells": [["shade_bolt", 1], ["shadow_step", 1], ["umbral_trap", 2], ["night_swarm", 3], ["shade_familiar", 4], ["dread_cone", 6], ["eclipse", 8]]},
	"grove": {"name": "Grove", "color": "#7be08a", "accent": "#f4ffd0",
		"blurb": "Living magic that heals, entangles and summons. Support and nature's army.",
		"spells": [["thorn_shot", 1], ["bloom_mend", 1], ["vine_snare", 2], ["seed_barrage", 3], ["petal_storm", 4], ["treant_guardian", 6], ["overgrowth", 8]]},
}

const ORDER := ["flame", "frost", "storm", "light", "wind", "earth", "shadow", "grove"]

## Experience needed to REACH a level (level 1 is where every school starts).
static func xp_for_level(level: int) -> int:
	if level <= 1: return 0
	return 25 * (level - 1) * (level - 1)

static func level_for_xp(xp: int) -> int:
	var level := 1
	while level < MAX_LEVEL and xp >= xp_for_level(level + 1): level += 1
	return level

## Progress through the current level as 0..1 (1 at the maximum level).
static func level_progress(xp: int) -> float:
	var level := level_for_xp(xp)
	if level >= MAX_LEVEL: return 1.0
	var low := xp_for_level(level)
	return clampf(float(xp - low) / float(xp_for_level(level + 1) - low), 0.0, 1.0)

static func school_of_spell(spell_id: String) -> String:
	for school in ORDER:
		for entry in SCHOOLS[school].spells:
			if entry[0] == spell_id: return school
	return ""

## Level at which a spell unlocks (0 if it belongs to no school).
static func unlock_level(spell_id: String) -> int:
	for school in ORDER:
		for entry in SCHOOLS[school].spells:
			if entry[0] == spell_id: return int(entry[1])
	return 0

static func spells_at(school: String, level: int) -> Array:
	var result: Array = []
	if not SCHOOLS.has(school): return result
	for entry in SCHOOLS[school].spells:
		if int(entry[1]) == level: result.append(entry[0])
	return result

static func lesson_cost(already_learned: int) -> int:
	if already_learned <= 0 and FIRST_LESSON_FREE: return 0
	return LESSON_COST * maxi(1, already_learned)

static func color(school: String) -> Color:
	return Color(str(SCHOOLS.get(school, {}).get("color", "#ffffff")))
