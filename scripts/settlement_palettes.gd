extends RefCounted

const VALLEY := {"wall": "#e5dbcb", "roof": ["#294975", "#355988", "#314f78", "#41628b"], "trim": "#51362a", "base": "#8a827c", "accent": "#604537"}
const FROST := {"wall": "#e2eaf0", "roof": ["#3d607d", "#4c7390", "#365977", "#507591"], "trim": "#526172", "base": "#9aaab3", "accent": "#83a8b5"}
const CANDY := {"wall": "#f1b9ce", "roof": ["#aa5474", "#8d577f", "#b86383", "#805681"], "trim": "#795040", "base": "#b5825d", "accent": "#84cbb1"}
const PLAINS := {"wall": "#eee0c3", "roof": ["#a7463a", "#97392f", "#b55444", "#8c4036"], "trim": "#795740", "base": "#a49a84", "accent": "#67747a"}
const DESERT := {"wall": "#ddba87", "roof": ["#a97546", "#bc8c56", "#ad7948", "#c29462"], "trim": "#614333", "base": "#b38e64", "accent": "#ddc399"}
const CRYSTAL := {"wall": "#dbd6e7", "roof": ["#697fa2", "#847da7", "#647f9b", "#81739a"], "trim": "#796d8e", "base": "#9591a9", "accent": "#9ecbcb"}

const REGIONAL_ROOFS := {
	9: "#354f72",
	10: "#924563",
	11: "#a24e3c",
	12: "#a97448",
	13: "#554648",
	14: "#393749",
	15: "#627a9b",
}

static func roof_for(region: int, fallback: String = "#354f72") -> String:
	return REGIONAL_ROOFS.get(region, fallback)

static func for_building(region: int, identity: String) -> Dictionary:
	if identity.begins_with("frostharbor"): return FROST
	return {9: VALLEY, 10: CANDY, 11: PLAINS, 12: DESERT, 15: CRYSTAL}.get(region, {})
