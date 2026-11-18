extends GutTest
## Battle sites (ADR 0014): what a tile tells its site, and what the generator makes of it.

const SEEDS: int = 12
const EAST: int = 0
const WEST: int = 3

var _rules: BattleSiteRules


func before_all() -> void:
	_rules = BattleSiteRules.load_default()


func _profile(forest: bool = false, height: int = 0) -> BattleSiteProfile:
	var profile: BattleSiteProfile = BattleSiteProfile.new()
	profile.has_forest = forest
	profile.height_steps = height
	return profile


func _site(profile: BattleSiteProfile, seed_value: int = 1) -> BattleSite:
	return BattleSiteGenerator.generate(profile, _rules, GameRng.new(seed_value))


func _cells(site: BattleSite) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for row: int in site.rows:
		for column: int in site.columns:
			if site.is_inside(Vector2i(column, row)):
				cells.append(Vector2i(column, row))
	return cells


## Share of the site's cells for which `test` is true, in percent.
func _percent(site: BattleSite, test: Callable) -> int:
	var cells: Array[Vector2i] = _cells(site)
	var matching: int = 0
	for cell: Vector2i in cells:
		if test.call(cell):
			matching += 1
	return matching * 100 / cells.size()


func _is_forest(site: BattleSite) -> Callable:
	return func(cell: Vector2i) -> bool: return site.terrain_at(cell).id == _rules.forest_terrain_id


## One string per site, to compare two sites cell by cell.
func _fingerprint(site: BattleSite) -> String:
	var text: String = ""
	for cell: Vector2i in _cells(site):
		text += "%s%d%d%d," % [site.terrain_at(cell).id, site.level_at(cell), int(site.is_ramp(cell)), int(site.has_obstacle(cell))]
	return text


# --- Data ---


func test_site_rules_of_the_game_are_usable() -> void:
	assert_eq(", ".join(_rules.problems()), "")
	assert_gte(_rules.ramp_count, 2, "a plateau needs at least two ways up (ADR 0014, D4)")


func test_terrain_speed_depends_on_tags_not_names() -> void:
	var forest: BattleTerrainType = _rules.terrains[_rules.terrain_index(_rules.forest_terrain_id)]
	var on_foot: int = forest.speed_percent_for([&"foot"] as Array[StringName])
	var mounted: int = forest.speed_percent_for([&"mounted"] as Array[StringName])
	assert_lt(mounted, on_foot, "riders are slower in a forest than men on foot")
	assert_eq(forest.speed_percent_for([&"never_heard_of"] as Array[StringName]), forest.speed_percent)
	assert_true(forest.blocks_sight)
	assert_gt(forest.cover_percent, 0)


func test_water_cannot_be_entered_but_a_river_can() -> void:
	assert_false(_rules.terrains[_rules.terrain_index(_rules.water_terrain_id)].passable)
	var river: BattleTerrainType = _rules.terrains[_rules.terrain_index(_rules.river_terrain_id)]
	assert_true(river.passable)
	assert_lt(river.speed_percent, 100, "a river slows down")
	assert_eq(river.cover_percent, 0)


# --- Guidelines from the tile ---


func test_profile_reads_the_tile_and_its_neighbours() -> void:
	var map: HexMap = BattleTestWorld.state().map
	var tile: Vector2i = Vector2i(1, 1)
	map.set_forest(tile, true)
	map.set_relief(tile, &"hills")
	map.set_river(tile, HexMath.neighbor(tile, EAST), true)
	map.set_climate(HexMath.neighbor(tile, WEST), &"shallow_water")
	map.set_forest(HexMath.neighbor(tile, 1), true)
	var profile: BattleSiteProfile = BattleSiteProfile.from_tile(map, tile)
	assert_true(profile.has_forest)
	assert_eq(profile.height_steps, 1)
	assert_eq(profile.climate_id, &"grassland")
	assert_eq(profile.river_sides, [true, false, false, false, false, false] as Array[bool])
	assert_eq(profile.shore_sides, [false, false, false, true, false, false] as Array[bool])
	assert_eq(profile.forest_sides, [false, true, false, false, false, false] as Array[bool])


func test_profile_of_plain_open_land_asks_for_nothing() -> void:
	var profile: BattleSiteProfile = BattleSiteProfile.from_tile(BattleTestWorld.state().map, Vector2i.ZERO)
	assert_false(profile.has_forest)
	assert_eq(profile.height_steps, 0)
	assert_false(profile.river_sides.has(true) or profile.shore_sides.has(true) or profile.forest_sides.has(true))


func test_tile_at_the_edge_of_the_map_has_no_neighbour_features_there() -> void:
	var map: HexMap = BattleTestWorld.state().map
	var profile: BattleSiteProfile = BattleSiteProfile.from_tile(map, Vector2i(BattleTestWorld.RADIUS, 0))
	assert_false(profile.shore_sides[EAST], "beyond the map is not a shore")


# --- The site ---


func test_site_has_the_size_from_the_rules() -> void:
	var site: BattleSite = _site(_profile())
	assert_eq(site.columns * _rules.cell_cm, 14000, "about 140 metres wide")
	assert_eq(site.rows * _rules.cell_cm, 16000, "160 metres high")
	assert_true(site.is_inside(site.cell_at(Vector2i.ZERO)))
	assert_false(site.is_inside(Vector2i(0, 0)), "the corners of the grid lie outside the hexagon")
	assert_false(site.is_walkable(Vector2i(0, 0)))
	assert_false(site.is_inside(Vector2i(-1, 5)))


func test_cells_and_positions_convert_both_ways() -> void:
	var site: BattleSite = _site(_profile())
	for cell: Vector2i in [Vector2i(0, 0), Vector2i(34, 40), Vector2i(35, 39), Vector2i(69, 79)]:
		assert_eq(site.cell_at(site.cell_center(cell)), cell)
	assert_eq(site.cell_at(Vector2i(-1, -1)), site.cell_at(Vector2i(-199, -199)), "no seam at zero")


func test_same_tile_gives_the_same_site() -> void:
	var state: GameState = BattleTestWorld.state(99)
	state.map.set_forest(Vector2i(2, -1), true)
	var first: BattleSite = BattleSiteGenerator.for_tile(state, Vector2i(2, -1))
	var again: BattleSite = BattleSiteGenerator.for_tile(state, Vector2i(2, -1))
	assert_eq(_fingerprint(first), _fingerprint(again))
	assert_eq(first.obstacle_x, again.obstacle_x)


func test_every_tile_gets_its_own_site() -> void:
	var state: GameState = BattleTestWorld.state(99)
	var here: BattleSite = BattleSiteGenerator.for_tile(state, Vector2i(2, -1))
	var there: BattleSite = BattleSiteGenerator.for_tile(state, Vector2i(-1, 3))
	assert_ne(_fingerprint(here), _fingerprint(there), "same kind of tile, different place")


func test_generating_a_site_leaves_the_match_random_stream_alone() -> void:
	var state: GameState = BattleTestWorld.state(99)
	var before: Dictionary = state.rng.to_dict()
	BattleSiteGenerator.for_tile(state, Vector2i.ZERO)
	assert_eq(state.rng.to_dict(), before)


func test_open_land_is_mostly_open_and_flat() -> void:
	for seed_value: int in range(1, SEEDS + 1):
		var site: BattleSite = _site(_profile(), seed_value)
		assert_lt(_percent(site, _is_forest(site)), 12, "seed %d" % seed_value)
		assert_eq(_percent(site, func(cell: Vector2i) -> bool: return site.level_at(cell) > 0), 0)
		assert_gt(site.obstacle_kinds.size(), 0, "single trees and rocks")


func test_forest_tile_is_wooded_with_clearings() -> void:
	for seed_value: int in range(1, SEEDS + 1):
		var site: BattleSite = _site(_profile(true), seed_value)
		var wooded: int = _percent(site, _is_forest(site))
		assert_between(wooded, 30, 60, "seed %d" % seed_value)


func test_neighbouring_forest_reaches_in_on_its_side_only() -> void:
	var profile: BattleSiteProfile = _profile()
	profile.forest_sides[WEST] = true
	# Wooded share of the outer strip on the forest's side and on the side opposite, over
	# many sites: a single site may happen to have a grove of its own in the east.
	var strip: Dictionary[int, int] = {WEST: 0, EAST: 0}
	var wooded: Dictionary[int, int] = {WEST: 0, EAST: 0}
	for seed_value: int in range(1, SEEDS + 1):
		var site: BattleSite = _site(profile, seed_value)
		for cell: Vector2i in _cells(site):
			var x: int = site.cell_center(cell).x
			if absi(x) < 5000:
				continue
			var side: int = WEST if x < 0 else EAST
			strip[side] += 1
			if site.terrain_at(cell).id == _rules.forest_terrain_id:
				wooded[side] += 1
	var west_percent: int = wooded[WEST] * 100 / strip[WEST]
	var east_percent: int = wooded[EAST] * 100 / strip[EAST]
	assert_gt(west_percent, east_percent + 25, "%d%% against %d%%" % [west_percent, east_percent])
	assert_lt(east_percent, 15, "the far side stays as open as any open tile")


func test_river_lies_between_its_side_and_the_middle() -> void:
	var profile: BattleSiteProfile = _profile(true)
	profile.river_sides[EAST] = true
	for seed_value: int in range(1, SEEDS + 1):
		var site: BattleSite = _site(profile, seed_value)
		var river_cells: int = 0
		for cell: Vector2i in _cells(site):
			if site.terrain_at(cell).id == _rules.river_terrain_id:
				river_cells += 1
				assert_gt(site.cell_center(cell).x, 2000, "on the east side")
		assert_gt(river_cells, 100)
		# Without stepping into the river there is no way from the attacker's start to the middle.
		var dry: BattleSite = _site(profile, seed_value)
		var water: int = _rules.terrain_index(_rules.water_terrain_id)
		for cell: Vector2i in _cells(dry):
			if dry.terrain_at(cell).id == _rules.river_terrain_id:
				dry.set_terrain(cell, water)
		var reached: PackedByteArray = dry.reachable_cells(dry.cell_at(dry.attacker_centers[EAST]))
		assert_eq(reached[dry.cell_index(dry.cell_at(dry.defender_center))], 0, "an attacker from the east must cross the river")
		assert_eq(reached[dry.cell_index(dry.cell_at(dry.attacker_centers[EAST]))], 1)


func test_shore_is_water_on_its_side_only() -> void:
	var profile: BattleSiteProfile = _profile()
	profile.shore_sides[WEST] = true
	var site: BattleSite = _site(profile)
	var water_cells: int = 0
	for cell: Vector2i in _cells(site):
		if site.terrain_at(cell).id == _rules.water_terrain_id:
			water_cells += 1
			assert_lt(site.cell_center(cell).x, -4000)
			assert_false(site.is_walkable(cell))
	assert_gt(water_cells, 100)


func test_hills_have_a_plateau_with_walls_and_the_defender_on_top() -> void:
	for seed_value: int in range(1, SEEDS + 1):
		var site: BattleSite = _site(_profile(false, 1), seed_value)
		var top: Vector2i = site.cell_at(site.defender_center)
		assert_eq(site.level_at(top), 1, "the defender starts on the plateau")
		assert_eq(site.level_at(site.cell_at(site.attacker_centers[EAST])), 0, "the attacker starts below")
		var walls: int = 0
		var ramp_crossings: int = 0
		for cell: Vector2i in _cells(site):
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var next: Vector2i = cell + step
				if not site.is_walkable(cell) or not site.is_walkable(next) or site.level_at(cell) == site.level_at(next):
					continue
				if site.can_step(cell, next):
					ramp_crossings += 1
					assert_true(site.is_ramp(cell) or site.is_ramp(next))
				else:
					walls += 1
					assert_false(site.can_step(next, cell), "a wall blocks both ways")
		assert_gt(walls, 30, "seed %d: most of the rim is wall" % seed_value)
		assert_gt(ramp_crossings, 2, "seed %d: but there are ways up" % seed_value)
		assert_gt(walls, ramp_crossings)


func test_plateau_has_at_least_two_separate_ways_up() -> void:
	for seed_value: int in range(1, SEEDS + 1):
		var site: BattleSite = _site(_profile(false, 1), seed_value)
		# Collect ramp cells into connected groups.
		var seen: Dictionary[Vector2i, bool] = {}
		var groups: int = 0
		for cell: Vector2i in _cells(site):
			if not site.is_ramp(cell) or seen.has(cell):
				continue
			groups += 1
			var open: Array[Vector2i] = [cell]
			seen[cell] = true
			while not open.is_empty():
				var current: Vector2i = open.pop_back()
				for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var next: Vector2i = current + step
					if site.is_ramp(next) and not seen.has(next):
						seen[next] = true
						open.append(next)
		assert_gte(groups, 2, "seed %d" % seed_value)


func test_every_attacker_can_reach_the_defender() -> void:
	# All guidelines at once, on many sites: nobody may be walled or watered in.
	for seed_value: int in range(1, SEEDS * 2 + 1):
		var profile: BattleSiteProfile = _profile(seed_value % 2 == 0, seed_value % 3 / 2 + seed_value % 2)
		profile.river_sides[seed_value % 6] = true
		profile.river_sides[(seed_value + 1) % 6] = true
		profile.shore_sides[(seed_value + 3) % 6] = true
		profile.forest_sides[(seed_value + 4) % 6] = true
		var site: BattleSite = _site(profile, seed_value)
		var reached: PackedByteArray = site.reachable_cells(site.cell_at(site.defender_center))
		for side: int in BattleSiteProfile.SIDES:
			if profile.shore_sides[side]:
				continue
			var start: Vector2i = site.cell_at(site.attacker_centers[side])
			assert_true(site.is_walkable(start), "seed %d side %d: start is free" % [seed_value, side])
			assert_eq(reached[site.cell_index(start)], 1, "seed %d side %d: path to the defender" % [seed_value, side])


func test_starting_places_are_free_of_obstacles() -> void:
	var clear: int = _rules.deploy_clear_radius_cm
	for seed_value: int in range(1, SEEDS + 1):
		var site: BattleSite = _site(_profile(false, seed_value % 2), seed_value)
		var centers: Array[Vector2i] = site.attacker_centers.duplicate()
		centers.append(site.defender_center)
		for cell: Vector2i in _cells(site):
			if not site.has_obstacle(cell):
				continue
			for center: Vector2i in centers:
				var offset: Vector2i = site.cell_center(cell) - center
				assert_gt(offset.x * offset.x + offset.y * offset.y, clear * clear, "seed %d: blocked cell near %s" % [seed_value, center])


func test_obstacles_stand_on_open_ground_and_block_their_cell() -> void:
	var site: BattleSite = _site(_profile(true, 1), 3)
	assert_gt(site.obstacle_kinds.size(), 0)
	for i: int in site.obstacle_kinds.size():
		var cell: Vector2i = site.cell_at(Vector2i(site.obstacle_x[i], site.obstacle_y[i]))
		assert_true(site.is_inside(cell))
		assert_true(site.has_obstacle(cell))
		assert_false(site.is_walkable(cell), "figures walk around it")
		assert_eq(site.terrain_at(cell).id, _rules.open_terrain_id, "forest zones have their own trees")
		assert_false(site.is_ramp(cell), "ways up stay free")
		assert_between(site.obstacle_kinds[i], 0, _rules.obstacles.size() - 1)


## Kinds with weight 0 are only placed on purpose (houses of a town) and never scattered.
func test_every_scattered_kind_of_obstacle_appears() -> void:
	var kinds: Dictionary[int, bool] = {}
	var site: BattleSite = _site(_profile(), 4)
	for kind: int in site.obstacle_kinds:
		kinds[kind] = true
		assert_gt(_rules.obstacles[kind].weight, 0)
	var scattered: int = _rules.obstacles.filter(func(kind: BattleObstacleType) -> bool: return kind.weight > 0).size()
	assert_eq(kinds.size(), scattered)


# --- Town ---


func _town_profile(height: int = 0) -> BattleSiteProfile:
	var profile: BattleSiteProfile = _profile(false, height)
	profile.has_town = true
	return profile


func _houses(site: BattleSite) -> Array[Vector2i]:
	var house: int = _rules.obstacle_index(_rules.town_house_id)
	var points: Array[Vector2i] = []
	for i: int in site.obstacle_kinds.size():
		if site.obstacle_kinds[i] == house:
			points.append(Vector2i(site.obstacle_x[i], site.obstacle_y[i]))
	return points


func test_a_city_tile_gets_houses_around_the_defender() -> void:
	for seed_value: int in SEEDS:
		var site: BattleSite = _site(_town_profile(), seed_value)
		var houses: Array[Vector2i] = _houses(site)
		assert_gt(houses.size(), 8, "seed %d" % seed_value)
		for point: Vector2i in houses:
			var offset: Vector2i = point - site.defender_center
			assert_lte(offset.length_squared(), _rules.town_radius_cm * _rules.town_radius_cm)
			assert_true(site.has_obstacle(site.cell_at(point)))


func test_a_tile_without_city_has_no_houses_and_stays_as_it_was() -> void:
	var plain: BattleSite = _site(_profile(), 3)
	assert_eq(_houses(plain).size(), 0)
	# The town must not shift the random numbers of everything generated before it.
	var town: BattleSite = _site(_town_profile(), 3)
	for cell: Vector2i in _cells(plain):
		assert_eq(town.terrain_at(cell).id, plain.terrain_at(cell).id)


func test_houses_leave_the_starting_places_free_and_reachable() -> void:
	for seed_value: int in SEEDS:
		for height: int in [0, 1]:
			var site: BattleSite = _site(_town_profile(height), seed_value)
			var start: Vector2i = site.cell_at(site.defender_center)
			assert_false(site.has_obstacle(start))
			var reach: PackedByteArray = site.reachable_cells(start)
			for center: Vector2i in site.attacker_centers:
				assert_eq(reach[site.cell_index(site.cell_at(center))], 1, "seed %d height %d" % [seed_value, height])


func test_houses_block_the_view_trees_do_not() -> void:
	var site: BattleSite = _site(_town_profile(), 2)
	var house: int = _rules.obstacle_index(_rules.town_house_id)
	for i: int in site.obstacle_kinds.size():
		var index: int = site.index_at(Vector2i(site.obstacle_x[i], site.obstacle_y[i]))
		assert_eq(site.blocks_sight_index(index), site.obstacle_kinds[i] == house)


func test_the_site_of_a_city_tile_in_a_match_has_houses() -> void:
	var state: GameState = BattleTestWorld.state()
	state.add_city(Vector2i(1, 0), BattleTestWorld.OTHER, false)
	assert_gt(_houses(BattleSiteGenerator.for_tile(state, Vector2i(1, 0))).size(), 0)
	assert_eq(_houses(BattleSiteGenerator.for_tile(state, Vector2i(2, 0))).size(), 0)


# --- Town wall ---


func _walled_profile(height: int = 0) -> BattleSiteProfile:
	var profile: BattleSiteProfile = _town_profile(height)
	profile.has_wall = true
	return profile


func _wall_pieces(site: BattleSite) -> Array[Vector2i]:
	var wall: int = _rules.obstacle_index(_rules.wall_obstacle_id)
	var points: Array[Vector2i] = []
	for i: int in site.obstacle_kinds.size():
		if site.obstacle_kinds[i] == wall:
			points.append(Vector2i(site.obstacle_x[i], site.obstacle_y[i]))
	return points


func test_a_walled_city_gets_a_ring_around_the_town() -> void:
	for seed_value: int in SEEDS:
		var site: BattleSite = _site(_walled_profile(), seed_value)
		var pieces: Array[Vector2i] = _wall_pieces(site)
		assert_gt(pieces.size(), 40, "seed %d" % seed_value)
		for point: Vector2i in pieces:
			var distance: float = Vector2(point - site.defender_center).length()
			assert_almost_eq(distance, float(_rules.wall_radius_cm), _rules.wall_radius_cm * 0.01)
			var index: int = site.index_at(point)
			assert_true(site.has_obstacle(site.cell_at(point)))
			assert_true(site.blocks_sight_index(index), "nobody shoots through the wall")


func test_the_town_stands_inside_the_wall() -> void:
	var site: BattleSite = _site(_walled_profile(), 5)
	for house: Vector2i in _houses(site):
		assert_lt(Vector2(house - site.defender_center).length(), float(_rules.wall_radius_cm))


func test_the_wall_has_gates_and_every_attacker_gets_in() -> void:
	for seed_value: int in SEEDS:
		for height: int in [0, 1]:
			var site: BattleSite = _site(_walled_profile(height), seed_value)
			var full_ring: int = _rules.wall_radius_cm * 6283 / 1000 / _rules.wall_piece_spacing_cm
			assert_lt(_wall_pieces(site).size(), full_ring, "gates leave pieces out")
			var reach: PackedByteArray = site.reachable_cells(site.cell_at(site.defender_center))
			for center: Vector2i in site.attacker_centers:
				assert_eq(reach[site.cell_index(site.cell_at(center))], 1, "seed %d height %d" % [seed_value, height])


func test_the_wall_really_closes_the_ring_between_the_gates() -> void:
	# Without gates nobody gets in: the pieces stand close enough to leave no gap.
	var rules: BattleSiteRules = _rules.duplicate()
	rules.wall_gate_width_cm = 0
	rules.wall_gate_count = 1
	rules.town_house_percent = 0
	rules.obstacle_percent = 0
	var site: BattleSite = BattleSiteGenerator.generate(_walled_profile(), rules, GameRng.new(3))
	var reach: PackedByteArray = site.reachable_cells(site.cell_at(site.defender_center))
	var outside: int = 0
	for center: Vector2i in site.attacker_centers:
		outside += reach[site.cell_index(site.cell_at(center))]
	# One piece is always left out where the gate would begin; that is too narrow to pass
	# only if the pieces overlap, which is what this test pins down.
	assert_eq(outside, 0)


func test_no_wall_without_the_improvement_and_nothing_else_changes() -> void:
	var town: BattleSite = _site(_town_profile(), 3)
	assert_eq(_wall_pieces(town).size(), 0)
	var walled: BattleSite = _site(_walled_profile(), 3)
	assert_eq(_houses(walled), _houses(town), "the wall does not move the houses")


func test_a_walled_city_in_a_match_has_its_wall_on_the_site() -> void:
	var state: GameState = BattleTestWorld.state()
	var city: City = state.add_city(Vector2i(1, 0), BattleTestWorld.OTHER, false)
	assert_eq(_wall_pieces(BattleSiteGenerator.for_tile(state, Vector2i(1, 0))).size(), 0)
	city.level = 2
	city.improvements.append(&"wall")
	assert_gt(_wall_pieces(BattleSiteGenerator.for_tile(state, Vector2i(1, 0))).size(), 0)
