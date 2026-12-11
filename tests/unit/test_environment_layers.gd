extends TestCase
## TacticalEnvironment and WaterReservoir without nodes: puddles, spreading, rivers, deep pools,
## conservation, ice, melting, steam and smoke placement and lifetime, sightline concealment,
## overshoot impacts, structure displacement, hazards and cloning.

const LEGEND := { ".": &"floor", "#": &"stone" }
# 14 x 9 room; (12, 7) is a one-tile pocket open only to the room through nothing (sealed).
const ROOM := [
	"################",
	"#..............#",
	"#..............#",
	"#..............#",
	"#..............#",
	"#..............#",
	"#..............#",
	"#.........######",
	"#.........###.##",
	"################",
]

var map: TerrainMap


func _env() -> TacticalEnvironment:
	map = TerrainMap.from_rows(PackedStringArray(ROOM), LEGEND)
	return TacticalEnvironment.new(map, EnvironmentConfig.new())


func test_unit_scale_follows_codex() -> void:
	var c := EnvironmentConfig.new()
	check_eq(c.units_per_full_tile, 3, "one full water tile = three puddles")
	check_eq(c.river_supply_per_tile, 3, "river supplies 3 units per tile per round")
	check_eq(c.steam_tiles_per_unit, 9, "one puddle -> nine steam tiles")
	check_near(c.steam_seconds, 60.0, 0.001, "steam lasts one minute")
	check_eq(c.steam_penalty_per_tile, 1, "steam -1 per tile")
	check_eq(c.smoke_penalty_per_tile, 2, "smoke -2 per tile")
	check_eq(c.vision_block_threshold, 10, "-10 blocks direct vision")


func test_puddles_do_not_stack_and_spread_nearest_first() -> void:
	var e := _env()
	var at := Vector2i(6, 4)
	var r := e.deposit_water(at, 1)
	check_eq(r.placed, [at], "one unit: one puddle on the tile")
	check_eq(e.liquid_units(at), 1, "a puddle holds one unit")
	r = e.deposit_water(at, 4)
	check_eq(r.placed.size(), 4, "four more units: four new puddles, none stacked")
	check_eq(e.liquid_units(at), 1, "the first puddle still holds one unit")
	for c: Vector2i in r.placed:
		check(Grid.NEIGHBORS_4.has(c - at), "excess goes to the nearest ring first (%s)" % c)
	check_eq(e.total_water_units(), 5, "no water created or lost")


func test_spreading_is_radial_not_a_line() -> void:
	var e := _env()
	var at := Vector2i(7, 4)
	e.deposit_water(at, 9)
	var cells := e.cells_on(TacticalEnvironment.Layer.LIQUID)
	check_eq(cells.size(), 9, "nine puddles")
	for c: Vector2i in cells:
		check(maxi(absi(c.x - at.x), absi(c.y - at.y)) <= 1, "nine units fill the 3x3 around the impact (%s)" % c)


func test_rivers_absorb_and_deep_pools_collect() -> void:
	var e := _env()
	var river := Vector2i(3, 3)
	e.set_river(river)
	var r := e.deposit_water(river, 5)
	check_eq(r.absorbed, 5, "water landing in a river is absorbed")
	check_eq(e.river_absorbed, 5, "absorption counted")
	check(e.cells_on(TacticalEnvironment.Layer.LIQUID).size() == 1, "no puddles beside the river")
	var pool := Vector2i(10, 2)
	e.set_deep_water(pool, 3)
	r = e.deposit_water(pool, 2)
	check_eq(r.pooled, 2, "deep water takes the deposit")
	check_eq(e.liquid_units(pool), 5, "pool grows (3 + 2)")


func test_sealed_pocket_pools_instead_of_losing_water() -> void:
	var e := _env()
	var pocket := Vector2i(13, 8)
	check(e.is_open(pocket), "pocket is open")
	var r := e.deposit_water(pocket, 3)
	check_eq(e.liquid_at(pocket), TacticalEnvironment.Liquid.DEEP, "nowhere to spread: it pools as deep water")
	check_eq(e.liquid_units(pocket), 3, "all three units kept")
	check_eq(r.pooled, 3, "reported as pooled")
	check_eq(e.total_water_units(), 3, "conserved")


func test_river_supply_refreshes_each_round_and_in_real_time() -> void:
	var e := _env()
	var river := Vector2i(2, 2)
	e.set_river(river)
	check_eq(e.take_water(river, 10), 3, "a river tile gives 3 units per round")
	check_eq(e.take_water(river, 1), 0, "empty until the next round")
	e.advance_round()
	check_eq(e.available_water(river), 3, "refreshed next round")
	e.take_water(river, 3)
	e.advance_seconds(5.9)
	check_eq(e.available_water(river), 0, "not yet (overworld: 6 s per round)")
	e.advance_seconds(0.2)
	check_eq(e.available_water(river), 3, "refreshed after 6 s of real time")
	check_eq(e.liquid_at(river), TacticalEnvironment.Liquid.RIVER, "a drained river stays a river")


func test_difficult_terrain() -> void:
	var e := _env()
	e.deposit_water(Vector2i(2, 2), 1)
	e.set_deep_water(Vector2i(3, 2))
	e.set_river(Vector2i(4, 2))
	e.add_ice(Vector2i(5, 2))
	check(not e.is_difficult(Vector2i(2, 2)), "puddles never hinder walking")
	check(e.is_difficult(Vector2i(3, 2)), "deep water is difficult")
	check(e.is_difficult(Vector2i(4, 2)), "a river is deep water: difficult")
	check(e.is_difficult(Vector2i(5, 2)), "ice is difficult")
	check(not e.is_difficult(Vector2i(6, 2)), "bare floor is not")


func test_ice_freezes_puddles_and_melts_back_within_30_feet() -> void:
	var e := _env()
	e.deposit_water(Vector2i(2, 2), 1)
	check(e.freeze_puddle(Vector2i(2, 2)), "puddle freezes")
	check(not e.has_puddle(Vector2i(2, 2)) and e.ice_units(Vector2i(2, 2)) == 1, "the puddle became one unit of ice")
	e.add_ice(Vector2i(4, 2), 2)
	e.add_ice(Vector2i(14, 6), 1)  # 12 tiles away: outside 30 ft
	check_eq(e.total_water_units(), 4, "ice counts as stored water")
	var melted := e.melt_ice_within(Vector2i(3, 2))
	check_eq(melted, 3, "all ice within 30 ft (6 tiles) melts")
	check(e.has_ice(Vector2i(14, 6)), "ice beyond 30 ft stays")
	check(e.has_puddle(Vector2i(2, 2)) and e.has_puddle(Vector2i(4, 2)), "melted ice is water on its tiles")
	check_eq(e.total_water_units(), 4, "melting conserves water")


func test_one_puddle_makes_a_3x3_steam_square_lasting_a_minute() -> void:
	var e := _env()
	var at := Vector2i(6, 4)
	e.deposit_water(at, 1)
	var v := e.vaporize(at, 1)
	check_eq(v.units, 1, "one puddle converted")
	check(not e.has_puddle(at), "the puddle is gone (turned to steam)")
	check_eq(v.cells.size(), 9, "nine steam tiles")
	for c: Vector2i in v.cells:
		check(maxi(absi(c.x - at.x), absi(c.y - at.y)) <= 1, "initially a 3x3 square (%s)" % c)
	check_eq(e.vaporized, 1, "vaporized water counted")
	for i in 9:
		e.advance_round()
	check(e.has_steam(at), "still there after 9 rounds (54 s)")
	e.advance_round()
	check(not e.has_steam(at), "gone after 10 rounds (60 s)")


func test_excess_steam_spreads_radially_and_does_not_stack() -> void:
	var e := _env()
	var at := Vector2i(7, 4)
	var cells := e.make_steam(at, 2)
	check_eq(cells.size(), 18, "two units: eighteen tiles")
	var far := 0.0
	for c: Vector2i in cells:
		far = maxf(far, Vector2(c - at).length())
	check(far <= 2.3, "the second unit rings the first in a circle, not a line (max %.2f)" % far)
	var more := e.make_steam(at, 1)
	check_eq(more.size(), 9, "new steam goes to fresh tiles")
	for c: Vector2i in more:
		check(not cells.has(c), "no stacking on existing steam")


func test_concealment_along_sightline() -> void:
	var e := _env()
	var a := Vector2i(1, 4)
	var b := Vector2i(10, 4)
	check_eq(e.concealment(a, b), 0, "clear air")
	for x in range(3, 6):
		e._atmos[Vector2i(x, 4)] = { TacticalEnvironment.STEAM: 60.0 }
	check_eq(e.concealment(a, b), 3, "three steam tiles: -3")
	e._atmos[Vector2i(7, 4)] = { TacticalEnvironment.SMOKE: 60.0 }
	check_eq(e.concealment(a, b), 5, "plus one smoke tile: -5")
	check(not e.blocks_vision(a, b), "-5 still sees")
	e._atmos[Vector2i(8, 4)] = { TacticalEnvironment.SMOKE: 60.0, TacticalEnvironment.STEAM: 60.0 }
	e._atmos[Vector2i(9, 4)] = { TacticalEnvironment.SMOKE: 60.0 }
	check_eq(e.concealment(a, b), 10, "steam + smoke on one tile add up: -10")
	check(e.blocks_vision(a, b), "-10 blocks direct vision")
	e._atmos[a] = { TacticalEnvironment.SMOKE: 60.0 }
	check_eq(e.concealment(a, b), 10, "the observer's own tile is not counted (default)")


func test_overshoot_lands_on_open_ground_before_a_wall() -> void:
	var e := _env()
	var rng := RandomNumberGenerator.new()
	for s in 20:
		rng.seed = s
		var c := e.overshoot_cell(Vector2i(3, 4), Vector2i(12, 4), rng, 6)
		check(e.is_open(c), "impact on open ground (seed %d: %s)" % [s, c])
		check(c.x >= 12, "beyond the target (seed %d: %s)" % [s, c])
	rng.seed = 3
	var a := e.overshoot_cell(Vector2i(3, 4), Vector2i(12, 4), rng, 6)
	rng.seed = 3
	check_eq(e.overshoot_cell(Vector2i(3, 4), Vector2i(12, 4), rng, 6), a, "same seed, same impact")


func test_collapse_displaces_water_and_clears_layers() -> void:
	var e := _env()
	var at := Vector2i(5, 5)
	e.deposit_water(at, 1)
	e.make_steam(at, 1)
	e.set_hazard_cells(TacticalEnvironment.COLLAPSE, [at])
	map.set_terrain(at, &"stone")
	check(not e.has_puddle(at) and not e.has_steam(at), "solid tile holds no water or steam")
	check(not e.is_hazard(at), "hazard cleared")
	check_eq(e.total_water_units(), 1, "the puddle's water moved next door, not deleted")


func test_hazards_and_clone() -> void:
	var e := _env()
	e.set_hazard_cells(TacticalEnvironment.COLLAPSE, [Vector2i(2, 2), Vector2i(3, 2)])
	check(e.is_hazard(Vector2i(2, 2), TacticalEnvironment.COLLAPSE), "collapse hazard set")
	check_eq(e.hazard_kinds(Vector2i(3, 2)), [TacticalEnvironment.COLLAPSE] as Array[StringName], "kind reported")
	var copy := e.clone()
	copy.deposit_water(Vector2i(6, 6), 3)
	copy.set_hazard_cells(TacticalEnvironment.COLLAPSE, [])
	check_eq(e.total_water_units(), 0, "the clone's water does not leak into the live environment")
	check(e.is_hazard(Vector2i(2, 2)), "live hazards unchanged")
	copy.detach()
	e.set_hazard_cells(TacticalEnvironment.COLLAPSE, [])
	check(not e.is_hazard(Vector2i(2, 2)), "hazards cleared")


func test_reservoir_refill_pour_and_weight() -> void:
	var e := _env()
	var river := Vector2i(2, 2)
	var pool := Vector2i(4, 2)
	e.set_river(river)
	e.set_deep_water(pool, 2)
	var res := WaterReservoir.new(5, 0)
	res.water_mass_per_unit = 1.0
	res.dry_weight = 1.0
	check_eq(res.refill_along(e, [Vector2i(1, 2), river, Vector2i(3, 2), pool]), 5, "walking through a river and a pool refills")
	check(res.is_full(), "full (3 from the river + 2 from the pool)")
	check_eq(e.liquid_at(pool), TacticalEnvironment.Liquid.NONE, "the pool was drained")
	check_near(res.total_weight(), 6.0, 0.001, "dry 1 kg + 5 units of water")
	var before := e.total_water_units()
	check_eq(res.pour(e, Vector2i(8, 4), 2), 2, "pours two units")
	check_eq(e.total_water_units(), before + 2, "poured water is on the map")
	var flask := WaterReservoir.new(1, 0)
	check_eq(res.transfer_to(flask, 3), 1, "transfer limited by the other container's space")
	check_eq(res.units, 2, "debited")
	check_eq(res.drink(5), 2, "potable: drinks what's there")
	check_eq(res.units, 0, "empty")
