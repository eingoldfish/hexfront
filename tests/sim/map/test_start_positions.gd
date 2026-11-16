extends GutTest

var _catalog: TerrainCatalog
var _settings: MapGenSettings


func before_all() -> void:
	_catalog = TerrainCatalog.load_default()
	_settings = MapGenSettings.load_default()


func _map(seed_value: int, radius: int) -> HexMap:
	return MapGenerator.generate(GameRng.new(seed_value), radius, _catalog, _settings)


func _pick(map: HexMap, count: int, seed_value: int) -> Array[Vector2i]:
	return StartPositions.pick(map, count, GameRng.new(seed_value), _settings)


func _is_open_land(map: HexMap, hex: Vector2i) -> bool:
	var relief: TerrainRelief = map.get_relief(hex)
	return not map.get_climate(hex).is_water and not relief.impassable and not relief.requires_mountain_ability


func test_real_maps_give_good_spread_out_starts() -> void:
	# Small map with 3 players, medium with 5, large with 8 (max players per ADR 0005 sizes).
	for case: Vector3i in [Vector3i(14, 3, 1), Vector3i(14, 3, 2), Vector3i(21, 5, 3), Vector3i(21, 5, 4), Vector3i(29, 8, 5)]:
		var map: HexMap = _map(case.z, case.x)
		var starts: Array[Vector2i] = _pick(map, case.y, case.z)
		assert_eq(starts.size(), case.y)
		for i: int in starts.size():
			assert_true(_is_open_land(map, starts[i]), "start on bad tile %s" % starts[i])
			for j: int in range(i + 1, starts.size()):
				assert_gt(HexMath.distance(starts[i], starts[j]), 3, "starts %s and %s too close" % [starts[i], starts[j]])


func test_same_seed_same_starts() -> void:
	var map: HexMap = _map(7, 21)
	assert_eq(_pick(map, 4, 9), _pick(map, 4, 9))


func test_starts_are_distinct() -> void:
	var map: HexMap = _map(3, 21)
	var starts: Array[Vector2i] = _pick(map, 5, 1)
	var unique: Dictionary[Vector2i, bool] = {}
	for hex: Vector2i in starts:
		unique[hex] = true
	assert_eq(unique.size(), starts.size())


func test_tiny_water_map_still_gives_a_start_per_player() -> void:
	# Test maps can be all water; picking must degrade instead of failing.
	var water: HexMap = HexMap.create(2, _catalog)
	assert_eq(_pick(water, 3, 1).size(), 3)
