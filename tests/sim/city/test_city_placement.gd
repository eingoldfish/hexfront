extends GutTest
## Where the neutral cities go (ADR 0018).

var _catalog: TerrainCatalog
var _settings: MapGenSettings
var _rules: CityRules


func before_all() -> void:
	_catalog = TerrainCatalog.load_default()
	_settings = MapGenSettings.load_default()
	_rules = CityRules.load_default()


func _grassland(radius: int) -> HexMap:
	var map: HexMap = HexMap.create(radius, _catalog)
	for hex: Vector2i in map.all_hexes():
		map.set_climate(hex, &"grassland")
	return map


func _pick(map: HexMap, capitals: Array[Vector2i], seed_value: int, rules: CityRules = null) -> Array[Vector2i]:
	return CityPlacement.pick_neutral(map, capitals, GameRng.new(seed_value), rules if rules != null else _rules)


func test_real_maps_get_about_one_city_per_share_of_land() -> void:
	for case: Vector3i in [Vector3i(14, 3, 1), Vector3i(21, 5, 2), Vector3i(29, 8, 3)]:
		var map: HexMap = MapGenerator.generate(GameRng.new(case.z), case.x, _catalog, _settings)
		var capitals: Array[Vector2i] = StartPositions.pick(map, case.y, GameRng.new(case.z), _settings)
		var cities: Array[Vector2i] = _pick(map, capitals, case.z)
		var land: int = map.all_hexes().filter(func(hex: Vector2i) -> bool: return StartPositions.is_open_land(map, hex)).size()
		var wanted: int = land / _rules.land_tiles_per_city - capitals.size()
		assert_gt(cities.size(), 0, "radius %d" % case.x)
		assert_lte(cities.size(), wanted)
		# Crowded coasts may cost a city or two, not half of them.
		assert_gte(cities.size() * 2, wanted, "radius %d: %d of %d" % [case.x, cities.size(), wanted])


func test_cities_stand_on_open_land_and_keep_their_distance() -> void:
	var map: HexMap = MapGenerator.generate(GameRng.new(5), 21, _catalog, _settings)
	var capitals: Array[Vector2i] = StartPositions.pick(map, 4, GameRng.new(5), _settings)
	var cities: Array[Vector2i] = _pick(map, capitals, 5)
	var all: Array[Vector2i] = capitals + cities
	var sizes: Dictionary[Vector2i, int] = StartPositions.landmass_sizes(map)
	for city: Vector2i in cities:
		assert_true(StartPositions.is_open_land(map, city), str(city))
		assert_gte(sizes[city], _rules.min_landmass_tiles, "no city alone on a rock")
	for i: int in all.size():
		for j: int in range(i + 1, all.size()):
			if i >= capitals.size() or j >= capitals.size():
				assert_gte(HexMath.distance(all[i], all[j]), _rules.min_city_distance)


func test_same_seed_same_cities_other_seed_other_cities() -> void:
	var map: HexMap = _grassland(12)
	var capitals: Array[Vector2i] = [Vector2i(-8, 0), Vector2i(8, 0)]
	assert_eq(_pick(map, capitals, 9), _pick(map, capitals, 9))
	assert_ne(_pick(map, capitals, 9), _pick(map, capitals, 10))


func test_capitals_count_towards_the_number_of_cities() -> void:
	var map: HexMap = _grassland(5)
	var rules: CityRules = _rules.duplicate()
	rules.land_tiles_per_city = 30
	# 91 tiles: three cities in all.
	assert_eq(_pick(map, [Vector2i(-4, 0)] as Array[Vector2i], 1, rules).size(), 2)
	assert_eq(_pick(map, [Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, 4)] as Array[Vector2i], 1, rules).size(), 0)


func test_no_room_means_fewer_cities_not_a_crash() -> void:
	var map: HexMap = _grassland(2)
	var rules: CityRules = _rules.duplicate()
	rules.land_tiles_per_city = 1
	rules.min_city_distance = 4
	var cities: Array[Vector2i] = _pick(map, [Vector2i.ZERO] as Array[Vector2i], 1, rules)
	assert_eq(cities.size(), 0, "every tile is within 2 of the capital")


func test_water_only_map_gets_no_city() -> void:
	var map: HexMap = HexMap.create(4, _catalog)
	for hex: Vector2i in map.all_hexes():
		map.set_climate(hex, &"deep_ocean")
	assert_eq(_pick(map, [] as Array[Vector2i], 1).size(), 0)


func test_tiny_islands_get_no_city() -> void:
	var map: HexMap = HexMap.create(6, _catalog)
	for hex: Vector2i in map.all_hexes():
		map.set_climate(hex, &"deep_ocean")
	# A three-tile island and a mainland of radius 2 (19 tiles).
	for hex: Vector2i in [Vector2i(5, 0), Vector2i(5, 1), Vector2i(6, -1)]:
		map.set_climate(hex, &"grassland")
	for hex: Vector2i in HexMath.within(Vector2i(-3, 0), 2):
		map.set_climate(hex, &"grassland")
	var rules: CityRules = _rules.duplicate()
	rules.land_tiles_per_city = 5
	rules.min_city_distance = 2
	rules.min_landmass_tiles = 8
	var cities: Array[Vector2i] = _pick(map, [] as Array[Vector2i], 3, rules)
	assert_gt(cities.size(), 1)
	for city: Vector2i in cities:
		assert_lte(HexMath.distance(city, Vector2i(-3, 0)), 2, "on the mainland")
