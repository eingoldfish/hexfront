extends GutTest
## Checks the rules of ADR 0005 as properties over several seeds and all map sizes.

## Computed on macOS. CI runs on Linux, so a match there proves the generator gives the same
## map on different platforms. Update only on purpose, when the generator or its data change.
const PINNED_SEED: int = 20261116
const PINNED_RADIUS: int = 14
const PINNED_HASH: String = "884cacdb985e8e6fdf5280e05efb121639e0b099bdeae9b3bb173f33905e2cfe"

const CASES: Array[Vector2i] = [
	Vector2i(14, 1), Vector2i(14, 2), Vector2i(21, 1), Vector2i(21, 2), Vector2i(21, 3), Vector2i(29, 7),
]

var _catalog: TerrainCatalog
var _settings: MapGenSettings
var _maps: Array[HexMap] = []


func before_all() -> void:
	_catalog = TerrainCatalog.load_default()
	_settings = MapGenSettings.load_default()
	for case: Vector2i in CASES:
		_maps.append(_generate(case.y, case.x))


func _generate(seed_value: int, radius: int) -> HexMap:
	return MapGenerator.generate(GameRng.new(seed_value), radius, _catalog, _settings)


func _label(map_index: int) -> String:
	return "radius %d seed %d" % [CASES[map_index].x, CASES[map_index].y]


func _is_land(map: HexMap, hex: Vector2i) -> bool:
	return not map.get_climate(hex).is_water


func _latitude(map: HexMap, hex: Vector2i) -> int:
	@warning_ignore("integer_division")
	return absi(hex.y) * 100 / map.radius


func test_same_seed_gives_same_map() -> void:
	assert_eq(_generate(1, 14).to_dict(), _generate(1, 14).to_dict())


func test_different_seeds_give_different_maps() -> void:
	assert_ne(_generate(1, 14).to_dict(), _generate(2, 14).to_dict())


func test_pinned_map_is_identical_on_every_platform() -> void:
	var map: HexMap = _generate(PINNED_SEED, PINNED_RADIUS)
	assert_eq(JSON.stringify(map.to_dict()).sha256_text(), PINNED_HASH)


func test_generation_does_not_consume_the_match_rng() -> void:
	var used: GameRng = GameRng.new(5)
	MapGenerator.generate(used, 14, _catalog, _settings)
	assert_eq(used.next_u32(), GameRng.new(5).next_u32(), "map uses its own derived stream")


## About half of the whole map is land (Philipp, 2026-11-19: more land than before), and
## there is still enough sea for seafaring to matter. The range is wide on purpose: whole
## plates become land, so single maps differ.
func test_land_share_leaves_room_for_land_and_sea() -> void:
	for m: int in _maps.size():
		var land: int = _maps[m].all_hexes().filter(func(h: Vector2i) -> bool: return _is_land(_maps[m], h)).size()
		assert_between(land * 100 / _maps[m].tile_count(), 40, 72, _label(m))


func test_world_ends_in_deep_ocean() -> void:
	for m: int in _maps.size():
		var map: HexMap = _maps[m]
		for ring: int in range(map.radius - MapGenerator.ocean_border_rings(map.radius, _settings) + 1, map.radius + 1):
			for hex: Vector2i in HexMath.ring(HexMap.ORIGIN, ring):
				assert_true(map.get_climate(hex).is_water, "%s: land at border %s" % [_label(m), hex])


## High mountains never stand next to flat land or hills: mountains lie in between. The
## mountains themselves stand free, without a ring of hills (ADR 0005, addendum 2026-11-20).
func test_high_mountains_stand_only_among_mountains() -> void:
	for m: int in _maps.size():
		var map: HexMap = _maps[m]
		for hex: Vector2i in map.all_hexes():
			if not _is_land(map, hex) or map.get_relief(hex).elevation_level < 3:
				continue
			for n: Vector2i in HexMath.neighbors(hex):
				if map.contains(n) and _is_land(map, n):
					assert_true(map.get_relief(n).elevation_level >= 2, "%s: cliff between %s and %s" % [_label(m), hex, n])


func test_chains_are_not_ringed_by_hills() -> void:
	var ringed: MapGenSettings = _settings.duplicate()
	ringed.mountain_foothills = true
	var flat_beside_mountains: int = 0
	var bare_hills: int = 0
	var ringed_hills: int = 0
	for seed_value: int in range(1, 6):
		var bare: HexMap = _generate(seed_value, 21)
		var with_foothills: HexMap = MapGenerator.generate(GameRng.new(seed_value), 21, _catalog, ringed)
		assert_lt(_hill_count(bare), _hill_count(with_foothills), "seed %d: fewer hills without the rings" % seed_value)
		bare_hills += _hill_count(bare)
		ringed_hills += _hill_count(with_foothills)
		assert_eq(_mountain_tiles(bare).size() > 0, true)
		for hex: Vector2i in _mountain_tiles(bare):
			for n: Vector2i in HexMath.neighbors(hex):
				if bare.contains(n) and _is_land(bare, n) and bare.get_relief(n).elevation_level == 0:
					flat_beside_mountains += 1
		# With foothills the old rule holds: no step of more than one level.
		for hex: Vector2i in with_foothills.all_hexes():
			if not _is_land(with_foothills, hex):
				continue
			for n: Vector2i in HexMath.neighbors(hex):
				if with_foothills.contains(n) and _is_land(with_foothills, n):
					assert_true(absi(with_foothills.get_relief(hex).elevation_level - with_foothills.get_relief(n).elevation_level) <= 1)
	assert_gt(flat_beside_mountains, 50, "mountains rise straight from flat land")
	assert_lt(bare_hills * 5, ringed_hills * 4, "the rings were a good share of all hills")


func test_hills_are_still_spread_over_the_map() -> void:
	for m: int in _maps.size():
		var map: HexMap = _maps[m]
		var land: int = 0
		for hex: Vector2i in map.all_hexes():
			if _is_land(map, hex):
				land += 1
		assert_gt(_hill_count(map) * 100, land * 3, "%s: hill country and scattered hills remain" % _label(m))


func _hill_count(map: HexMap) -> int:
	var count: int = 0
	for hex: Vector2i in map.all_hexes():
		if _is_land(map, hex) and map.get_relief(hex).elevation_level == 1:
			count += 1
	return count


func test_all_relief_kinds_appear() -> void:
	var levels: Dictionary[int, bool] = {}
	for map: HexMap in _maps:
		for hex: Vector2i in map.all_hexes():
			if _is_land(map, hex):
				levels[map.get_relief(hex).elevation_level] = true
	for level: int in [0, 1, 2, 3]:
		assert_true(levels.has(level), "relief level %d never generated" % level)


func test_water_is_flat_and_shallow_only_near_land() -> void:
	for m: int in _maps.size():
		var map: HexMap = _maps[m]
		for hex: Vector2i in map.all_hexes():
			if _is_land(map, hex):
				continue
			assert_eq(map.get_relief(hex).id, _catalog.flat_relief_id)
			assert_false(map.has_forest(hex))
			var near_land: bool = HexMath.neighbors(hex).any(
				func(n: Vector2i) -> bool: return map.contains(n) and _is_land(map, n)
			)
			var expected: StringName = _settings.shallow_water_id if near_land else _settings.deep_water_id
			assert_eq(map.get_climate(hex).id, expected, "%s at %s" % [_label(m), hex])


func test_forest_only_where_climate_and_relief_allow() -> void:
	for map: HexMap in _maps:
		for hex: Vector2i in map.all_hexes():
			if map.has_forest(hex):
				assert_true(map.get_relief(hex).allows_forest, "forest on %s" % map.get_relief(hex).id)
				assert_gt(map.get_climate(hex).forest_percent, 0, "forest on %s" % map.get_climate(hex).id)


func test_climate_zones_follow_latitude() -> void:
	for m: int in _maps.size():
		var map: HexMap = _maps[m]
		for hex: Vector2i in map.all_hexes():
			var id: StringName = map.get_climate(hex).id
			var lat: int = _latitude(map, hex)
			# The edge of the cold zones lies up to cold_shift_percent to either side.
			if id == _settings.ice_id:
				assert_true(lat >= _settings.ice_latitude_percent - _settings.cold_shift_percent, "%s: ice at %s" % [_label(m), hex])
			elif id == _settings.tundra_id:
				assert_true(lat >= _settings.tundra_latitude_percent - _settings.cold_shift_percent, "%s: tundra at %s" % [_label(m), hex])
			elif lat >= _settings.tundra_latitude_percent + _settings.cold_shift_percent and _is_land(map, hex):
				fail_test("%s: %s at %s, deep in the cold" % [_label(m), id, hex])
			elif id == _settings.desert_id:
				assert_between(
					lat, _settings.desert_latitude_min_percent, _settings.desert_latitude_max_percent,
					"%s: desert at %s" % [_label(m), hex]
				)


## Lowest latitude at which a map has tundra or ice in the north (index 0) and south (1);
## 1000 where it has none.
func _cold_reach(map: HexMap) -> Array[int]:
	var reach: Array[int] = [1000, 1000]
	for hex: Vector2i in map.all_hexes():
		var id: StringName = map.get_climate(hex).id
		if id == _settings.tundra_id or id == _settings.ice_id:
			var half: int = 0 if hex.y < 0 else 1
			reach[half] = mini(reach[half], _latitude(map, hex))
	return reach


func test_the_cold_zones_reach_differently_far_from_map_to_map() -> void:
	var reaches: Dictionary[int, bool] = {}
	var uneven: int = 0
	var with_ice: int = 0
	for seed_value: int in range(1, 13):
		var map: HexMap = _generate(seed_value, 21)
		var reach: Array[int] = _cold_reach(map)
		for half: int in 2:
			reaches[reach[half]] = true
		if reach[0] != reach[1]:
			uneven += 1
		for hex: Vector2i in map.all_hexes():
			if map.get_climate(hex).id == _settings.ice_id:
				with_ice += 1
				break
	assert_gt(reaches.size(), 3, "the cold starts at different latitudes on different maps")
	assert_gt(uneven, 6, "and mostly not at the same one in north and south")
	assert_gt(with_ice, 2, "some maps have ice")


func test_the_edge_of_the_cold_is_not_a_straight_line() -> void:
	# Along one map the cold begins at different latitudes from west to east.
	var map: HexMap = _generate(3, 29)
	var first_cold_row: Dictionary[int, int] = {}
	for hex: Vector2i in map.all_hexes():
		var id: StringName = map.get_climate(hex).id
		if hex.y < 0 and (id == _settings.tundra_id or id == _settings.ice_id):
			var column: int = 2 * hex.x + hex.y
			first_cold_row[column] = maxi(first_cold_row.get(column, -1000), hex.y)
	var rows: Dictionary[int, bool] = {}
	for column: int in first_cold_row:
		rows[first_cold_row[column]] = true
	assert_gt(rows.size(), 3, "the edge moves up and down along the map")


func test_without_a_shift_the_cold_zones_are_cut_off_straight() -> void:
	var straight: MapGenSettings = _settings.duplicate()
	straight.cold_shift_percent = 0
	var map: HexMap = MapGenerator.generate(GameRng.new(3), 21, _catalog, straight)
	for hex: Vector2i in map.all_hexes():
		if not _is_land(map, hex):
			continue
		var cold: bool = map.get_climate(hex).id == _settings.tundra_id or map.get_climate(hex).id == _settings.ice_id
		assert_eq(cold, _latitude(map, hex) >= _settings.tundra_latitude_percent, "at %s" % hex)


func test_rivers_run_between_land_tiles_and_exist() -> void:
	for m: int in _maps.size():
		var map: HexMap = _maps[m]
		var river_edges: int = 0
		for hex: Vector2i in map.all_hexes():
			for direction: int in HexMap.OWNED_EDGE_DIRECTIONS:
				var n: Vector2i = HexMath.neighbor(hex, direction)
				if map.contains(n) and map.has_river(hex, n):
					river_edges += 1
					assert_true(_is_land(map, hex) and _is_land(map, n), "%s: river touching water at %s" % [_label(m), hex])
		assert_gt(river_edges, 0, "%s has no rivers" % _label(m))


func test_tiny_maps_generate_without_errors() -> void:
	# Tests use tiny maps for speed; the generator must cope with a single tile.
	for radius: int in [0, 1, 2, 3]:
		var map: HexMap = _generate(1, radius)
		assert_eq(map.tile_count(), 3 * radius * (radius + 1) + 1)


func test_large_map_generates_quickly() -> void:
	var start: int = Time.get_ticks_msec()
	_generate(99, 29)
	# About 0.15 s on a laptop; the generous limit only catches accidental slowdowns.
	assert_lt(Time.get_ticks_msec() - start, 3000)


# --- Mountain chains ---


## The tiles of mountains and high mountains of a map.
func _mountain_tiles(map: HexMap) -> Dictionary[Vector2i, bool]:
	var tiles: Dictionary[Vector2i, bool] = {}
	for hex: Vector2i in map.all_hexes():
		if _is_land(map, hex) and map.get_relief(hex).elevation_level >= 2:
			tiles[hex] = true
	return tiles


## Philipp, 2026-11-19: mountains only in a few chains. They are a small part of the land,
## not a landscape of their own.
func test_mountains_are_a_small_part_of_the_land() -> void:
	for m: int in _maps.size():
		var land: int = _maps[m].all_hexes().filter(func(h: Vector2i) -> bool: return _is_land(_maps[m], h)).size()
		var mountains: int = _mountain_tiles(_maps[m]).size()
		assert_gt(mountains, 0, _label(m))
		assert_lt(mountains * 100 / land, 16, _label(m))


## A chain may be long but stays narrow: at most three tiles of mountains across. A tile
## whose whole surroundings two tiles deep are mountains would sit in a massif five wide.
func test_mountain_chains_are_narrow() -> void:
	for seed_value: int in 12:
		for radius: int in [14, 21, 29]:
			var map: HexMap = _generate(700 + seed_value, radius)
			var mountains: Dictionary[Vector2i, bool] = _mountain_tiles(map)
			var deep: int = 0
			var crowded: int = 0
			for hex: Vector2i in mountains:
				if HexMath.within(hex, 2).all(func(n: Vector2i) -> bool: return mountains.has(n)):
					deep += 1
				if HexMath.neighbors(hex).all(func(n: Vector2i) -> bool: return mountains.has(n)):
					crowded += 1
			assert_eq(deep, 0, "radius %d seed %d: a massif" % [radius, 700 + seed_value])
			# A tile ringed by mountains is the middle of a three-wide stretch or a bend:
			# fine now and then, not the rule.
			assert_lt(crowded * 100, mountains.size() * 25, "radius %d seed %d: too many tiles ringed by mountains" % [radius, 700 + seed_value])


## High mountains are the ridge of a chain: every one has mountains or high mountains on
## all its land sides (the stagger rule), and there are far fewer of them than mountains.
func test_high_mountains_are_ridges_inside_chains() -> void:
	for m: int in _maps.size():
		var map: HexMap = _maps[m]
		var high: int = 0
		var mountains: int = _mountain_tiles(map).size()
		for hex: Vector2i in map.all_hexes():
			if _is_land(map, hex) and map.get_relief(hex).elevation_level == 3:
				high += 1
		assert_lt(high * 2, mountains, _label(m))


## A medium map has two to four chains (four per 1000 land tiles, give or take one). Pieces
## of mountains are counted: passes cut a chain, so there are more pieces than chains, but
## never dozens of them scattered over the map.
func test_a_map_has_few_mountain_chains() -> void:
	for seed_value: int in 10:
		var map: HexMap = _generate(800 + seed_value, 21)
		var mountains: Dictionary[Vector2i, bool] = _mountain_tiles(map)
		var seen: Dictionary[Vector2i, bool] = {}
		var pieces: int = 0
		for start: Vector2i in mountains:
			if seen.has(start):
				continue
			pieces += 1
			var queue: Array[Vector2i] = [start]
			seen[start] = true
			var head: int = 0
			while head < queue.size():
				for n: Vector2i in HexMath.neighbors(queue[head]):
					if mountains.has(n) and not seen.has(n):
						seen[n] = true
						queue.append(n)
				head += 1
		assert_between(pieces, 1, 12, "seed %d" % (800 + seed_value))


func test_chain_settings_are_usable() -> void:
	assert_gt(_settings.mountain_chains_per_1000_land_tiles, 0)
	assert_gte(_settings.mountain_chain_min_tiles, 3)
	assert_gte(_settings.mountain_chain_separation, 4, "closer chains would grow together through their slopes")
	assert_between(_settings.mountain_pass_spacing_min, 2, _settings.mountain_pass_spacing_max)
	assert_between(_settings.mountain_chain_bend_percent, 1, 100, "without bends chains are straight lines")
	assert_between(_settings.mountain_chain_max_bend, 1, 2, "a wider bend lets a chain curl back onto itself")
	assert_gte(_settings.high_mountain_max_run, 1)
	assert_gte(_settings.high_mountain_min_gap, 1)


# --- Open sea around the land and a frayed land edge (Philipp, 2026-11-19) ---


func _land_in_ring(map: HexMap, ring: int) -> int:
	return HexMath.ring(HexMap.ORIGIN, ring).filter(func(h: Vector2i) -> bool: return _is_land(map, h)).size()


func test_bigger_maps_get_more_rings_of_open_sea() -> void:
	assert_eq(MapGenerator.ocean_border_rings(16, _settings), 2, "small")
	assert_eq(MapGenerator.ocean_border_rings(24, _settings), 3, "medium")
	assert_eq(MapGenerator.ocean_border_rings(33, _settings), 4, "large")
	assert_eq(MapGenerator.ocean_border_rings(3, _settings), _settings.ocean_border_rings, "never fewer than the minimum")


func test_the_open_sea_can_be_sailed_all_the_way_round() -> void:
	for radius: int in [16, 24, 33]:
		var map: HexMap = _generate(5, radius)
		for ring: int in range(radius - MapGenerator.ocean_border_rings(radius, _settings) + 1, radius + 1):
			assert_eq(_land_in_ring(map, ring), 0, "radius %d ring %d" % [radius, ring])


## Land may reach the last ring before the open sea, but thinned out: no continent ends in a
## straight line along the map's hexagon.
func test_the_land_frays_out_towards_the_open_sea() -> void:
	var reached: int = 0
	for seed_value: int in 8:
		var map: HexMap = _generate(900 + seed_value, 24)
		var last: int = 24 - MapGenerator.ocean_border_rings(24, _settings)
		var outer: int = _land_in_ring(map, last)
		var inner: int = _land_in_ring(map, last - 3)
		reached += 1 if outer > 0 else 0
		# The ring is longer than the one three tiles further in, and still holds less land.
		assert_lt(outer * 100 / (6 * last), maxi(inner * 100 / (6 * (last - 3)), 1), "seed %d: the edge is as full as the inland" % (900 + seed_value))
		# No side of the hexagon is a closed wall of land.
		var longest: int = 0
		var run: int = 0
		for hex: Vector2i in HexMath.ring(HexMap.ORIGIN, last):
			run = run + 1 if _is_land(map, hex) else 0
			longest = maxi(longest, run)
		assert_lt(longest, 8, "seed %d: a straight coast of %d tiles along the edge" % [900 + seed_value, longest])
	assert_gt(reached, 4, "land should usually reach the edge of the land area")


func test_tiny_maps_keep_their_land_whole() -> void:
	assert_eq(MapGenerator.coast_fade_rings(6, _settings), 0, "too small to spare rings for a frayed edge")
	assert_eq(MapGenerator.coast_fade_rings(24, _settings), _settings.coast_fade_percents.size())
	assert_eq(MapGenerator.settled_radius(24, _settings), 24 - 3 - 2)


func test_no_city_stands_on_the_frayed_edge() -> void:
	for seed_value: int in 6:
		var state: GameState = GameState.new_game(950 + seed_value, [
			PlayerState.create(1, "A", false), PlayerState.create(2, "B", true), PlayerState.create(3, "C", true),
		] as Array[PlayerState], 24)
		var settled: int = MapGenerator.settled_radius(24, _settings)
		assert_gt(state.cities.size(), 10, "seed %d" % (950 + seed_value))
		for city: City in state.cities:
			assert_lte(HexMath.distance(HexMap.ORIGIN, city.hex), settled, "seed %d: a city at %s" % [950 + seed_value, city.hex])

