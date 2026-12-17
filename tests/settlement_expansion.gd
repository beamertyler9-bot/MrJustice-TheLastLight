extends SceneTree
const World = preload("res://scripts/world.gd")
const State = preload("res://scripts/state.gd")
const Regional = preload("res://scripts/regional_settlements.gd")
const Fixed = preload("res://scripts/fixed_world.gd")
const Expansion = preload("res://scripts/settlement_expansion.gd")
const Water = preload("res://scripts/water_profile.gd")

func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var state := State.new()
	state.expanded_world = true
	var world := World.new()
	world.setup(state)
	root.add_child(world)
	world.set_process(false)
	var regional := Regional.new()
	world.add_child(regional)
	regional.setup(world)
	var failures := 0
	for site in world.atlas.sites():
		if not Expansion.LEGACY_DISTRICTS.has(site.id): continue
		var plan := Regional.plan(world.atlas, site)
		var expected: Array = {"bellcrown": [261, 1050], "alderhaven": [264, 1100], "ironbell": [50, 184]}[site.id]
		if plan.plots.size() != expected[0] or plan.population.size() != expected[1]:
			failures += 1
		var uncovered := 0
		for plot in plan.plots:
			if not plot.get("expansion", false): continue
			if not Fixed.reserved(site.pos + plot.p): failures += 1
			if not plan.districts.any(func (d): return d.index == plot.district): failures += 1
			if not Expansion.layout(site.id).roads.any(func (r):
				return plot.approach.distance_to(Geometry2D.get_closest_point_to_segment(plot.approach, r.a, r.b)) <= r.width * 0.5 + 0.15):
				uncovered += 1
		failures += uncovered
		var wet := 0
		var steep := 0
		for road in Expansion.layout(site.id).roads:
			var n := maxi(1, ceili(road.a.distance_to(road.b) / 2))
			var last := Water.terrain_height(site.pos + road.a)
			for i in range(n + 1):
				var p: Vector2 = site.pos + road.a.lerp(road.b, float(i) / n)
				var liquid := Water.sample(p)
				var h := Water.terrain_height(p)
				if not liquid.is_empty() and float(liquid.height) > h: wet += 1
				if absf(h - last) > 1.45: steep += 1
				last = h
		failures += wet + steep
		var center: Vector2 = site.pos
		regional.stream_at(Vector3(center.x, world.surface_height_at(center.x, center.y) + 1.5, center.y), false)
		var art = regional.get(site.id + "_art")
		if not is_instance_valid(art): failures += 1
		if site.id == "alderhaven":
			var bridge = art.get_node_or_null("TradeBridge")
			if bridge == null or art.get_node_or_null("CrownCitadel") == null or art.get_node_or_null("RiverLanding") == null:
				failures += 1
			else:
				var middle := center + Vector2(-87, 36)
				var river := Water.sample(middle)
				if river.is_empty() or world.surface_height_at(middle.x, middle.y) >= float(river.height) or float(bridge.get_meta("deck_height")) < float(river.height) + 2:
					failures += 1
				print("Alderhaven bridge water=", river.get("height"), " deck=", bridge.get_meta("deck_height"))
		print("CITY_QA ", site.id, " plots=", plan.plots.size(), " roster=", plan.population.size(), " sectors=", plan.districts.size(), " wet=", wet, " steep=", steep, " no_frontage=", uncovered)
	regional.free()
	world.free()
	print("CITY_RESTORATION_QA failures=", failures)
	quit(1 if failures else 0)
