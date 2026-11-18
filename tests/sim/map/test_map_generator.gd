extends GutTest
## Checks the rules of ADR 0005 as properties over several seeds and all map sizes.

## Computed on macOS. CI runs on Linux, so a match there proves the generator gives the same
## map on different platforms. Update only on purpose, when the generator or its data change.
const PINNED_SEED: int = 20261116
const PINNED_RADIUS: int = 14
const PINNED_HASH: String = "363e4e156ad09262f359a3e0d56e7f8ef3ddde11dfcbfbf9e0b0c24215c78d3d"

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
		for ring: int in range(map.radius - _settings.ocean_border_rings + 1, map.radius + 1):
			for hex: Vector2i in HexMath.ring(HexMap.ORIGIN, ring):
				assert_true(map.get_climate(hex).is_water, "%s: land at border %s" % [_label(m), hex])


func test_relief_is_staggered_between_neighbouring_land_tiles() -> void:
	for m: int in _maps.size():
		var map: HexMap = _maps[m]
		for hex: Vector2i in map.all_hexes():
			if not _is_land(map, hex):
				continue
			for n: Vector2i in HexMath.neighbors(hex):
				if map.contains(n) and _is_land(map, n):
					var step: int = absi(map.get_relief(hex).elevation_level - map.get_relief(n).elevation_level)
					assert_true(step <= 1, "%s: cliff between %s and %s" % [_label(m), hex, n])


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
			if id == _settings.ice_id:
				assert_true(lat >= _settings.ice_latitude_percent, "%s: ice at %s" % [_label(m), hex])
			elif id == _settings.tundra_id:
				assert_true(lat >= _settings.tundra_latitude_percent, "%s: tundra at %s" % [_label(m), hex])
			elif id == _settings.desert_id:
				assert_between(
					lat, _settings.desert_latitude_min_percent, _settings.desert_latitude_max_percent,
					"%s: desert at %s" % [_label(m), hex]
				)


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
