extends RefCounted
## Spells carried by weapons: the fire staff's four and the sunsteel orb's four.
## (Recipes and custom behaviour are filled in by the arsenal update.)

## custom id -> [mana cost, cooldown seconds]
const COSTS := {"flamethrower": [18.0, 2.5], "black_hole": [45.0, 9.0], "shadow_erase": [40.0, 10.0], "sun_bomb": [60.0, 14.0], "seraph_rift": [100.0, 60.0]}

static func recipe(_id: String) -> Dictionary:
	return {}
