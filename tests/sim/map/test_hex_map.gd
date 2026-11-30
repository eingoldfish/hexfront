extends GutTest

const RADIUS: int = 6

var _catalog: TerrainCatalog
var _map: HexMap


func before_all() -> void:
	_catalog = TerrainCatalog.load_default()


func before_each() -> void:
	_map = HexMap.create(RADIUS, _catalog)


## Turns the whole map into flat grassland so movement tests start from known ground.
func _make_land() -> void:
	for hex: Vector2i in _map.all_hexes():
		_map.set_climate(hex, &"grassland")


func _climate_cost(id: StringName) -> int:
	return _catalog.climates[_catalog.climate_index(id)].move_cost


func _relief_extra(id: StringName) -> int:
	return _catalog.reliefs[_catalog.relief_index(id)].extra_move_cost


func test_tile_count_is_hexagonal() -> void:
	for radius: int in [0, 1, 2, 14, 29]:
		assert_eq(HexMap.create(radius, _catalog).tile_count(), 3 * radius * (radius + 1) + 1)


func test_contains_matches_distance_from_center() -> void:
	for hex: Vector2i in HexMath.within(Vector2i.ZERO, RADIUS + 2):
		assert_eq(_map.contains(hex), HexMath.distance(Vector2i.ZERO, hex) <= RADIUS, str(hex))


func test_map_is_symmetric_hexagon() -> void:
	var corners: Array[Vector2i] = HexMath.ring(Vector2i.ZERO, RADIUS)
	for hex: Vector2i in corners:
		assert_true(_map.contains(hex))
		assert_true(_map.contains(-hex), "point symmetry at %s" % hex)


func test_index_and_hex_are_inverse() -> void:
	var seen: Dictionary[int, bool] = {}
	for hex: Vector2i in HexMath.within(Vector2i.ZERO, RADIUS):
		var index: int = _map.index_of(hex)
		assert_between(index, 0, _map.tile_count() - 1)
		assert_eq(_map.hex_at(index), hex)
		seen[index] = true
	assert_eq(seen.size(), _map.tile_count())
	assert_eq(_map.index_of(Vector2i(RADIUS + 1, 0)), -1)


func test_new_map_is_open_water() -> void:
	for hex: Vector2i in _map.all_hexes():
		assert_eq(_map.get_climate(hex).id, _catalog.default_climate_id)
		assert_eq(_map.get_relief(hex).id, _catalog.flat_relief_id)
		assert_false(_map.has_forest(hex))
		for other: Vector2i in HexMath.neighbors(hex):
			assert_false(_map.has_river(hex, other))


func test_layers_are_independent() -> void:
	var hex: Vector2i = Vector2i(2, -1)
	_map.set_climate(hex, &"tundra")
	_map.set_relief(hex, &"hills")
	_map.set_forest(hex, true)
	assert_eq(_map.get_climate(hex).id, &"tundra")
	assert_eq(_map.get_relief(hex).id, &"hills")
	assert_true(_map.has_forest(hex))
	assert_eq(_map.get_climate(Vector2i(2, 0)).id, _catalog.default_climate_id, "neighbour untouched")


func test_rivers_are_shared_by_both_sides_of_an_edge() -> void:
	var a: Vector2i = Vector2i(0, 0)
	for direction: int in HexMath.DIRECTION_COUNT:
		var b: Vector2i = HexMath.neighbor(a, direction)
		assert_true(_map.set_river(a, b, true))
		assert_true(_map.has_river(a, b), "dir %d forward" % direction)
		assert_true(_map.has_river(b, a), "dir %d backward" % direction)
		assert_true(_map.set_river(b, a, false))
		assert_false(_map.has_river(a, b), "dir %d cleared" % direction)


func test_rivers_on_different_edges_do_not_interfere() -> void:
	var a: Vector2i = Vector2i(1, 1)
	_map.set_river(a, HexMath.neighbor(a, 0), true)
	_map.set_river(a, HexMath.neighbor(a, 4), true)
	for direction: int in HexMath.DIRECTION_COUNT:
		assert_eq(_map.has_river(a, HexMath.neighbor(a, direction)), direction == 0 or direction == 4)


func test_river_needs_two_adjacent_tiles_on_the_map() -> void:
	var edge_hex: Vector2i = Vector2i(RADIUS, 0)
	assert_false(_map.set_river(edge_hex, Vector2i(RADIUS + 1, 0), true), "outside")
	assert_false(_map.set_river(Vector2i(0, 0), Vector2i(2, 0), true), "not adjacent")
	assert_false(_map.has_river(edge_hex, Vector2i(RADIUS + 1, 0)))


func test_land_move_cost_flat_ground() -> void:
	_make_land()
	assert_eq(_map.land_move_cost(Vector2i(0, 0), Vector2i(1, 0), false), _climate_cost(&"grassland"))


func test_water_and_off_map_are_impassable() -> void:
	_make_land()
	_map.set_climate(Vector2i(1, 0), &"shallow_water")
	assert_eq(_map.land_move_cost(Vector2i(0, 0), Vector2i(1, 0), true), HexPathfinder.IMPASSABLE)
	assert_eq(
		_map.land_move_cost(Vector2i(RADIUS, 0), Vector2i(RADIUS + 1, 0), true), HexPathfinder.IMPASSABLE
	)


func test_mountains_need_ability_and_high_mountains_block_everyone() -> void:
	_make_land()
	_map.set_relief(Vector2i(1, 0), &"mountains")
	_map.set_relief(Vector2i(0, 1), &"high_mountains")
	assert_eq(_map.land_move_cost(Vector2i.ZERO, Vector2i(1, 0), false), HexPathfinder.IMPASSABLE)
	assert_eq(
		_map.land_move_cost(Vector2i.ZERO, Vector2i(1, 0), true),
		_climate_cost(&"grassland") + _relief_extra(&"mountains")
	)
	assert_eq(_map.land_move_cost(Vector2i.ZERO, Vector2i(0, 1), true), HexPathfinder.IMPASSABLE)


func test_hills_forest_and_river_add_up() -> void:
	_make_land()
	var to: Vector2i = Vector2i(1, 0)
	_map.set_relief(to, &"hills")
	_map.set_forest(to, true)
	_map.set_river(Vector2i.ZERO, to, true)
	var expected: int = (
		_climate_cost(&"grassland")
		+ _relief_extra(&"hills")
		+ _catalog.forest_extra_move_cost
		+ _catalog.river_crossing_extra_cost
	)
	assert_eq(_map.land_move_cost(Vector2i.ZERO, to, false), expected)
	# The river only matters when crossing it, not when walking along it.
	assert_eq(
		_map.land_move_cost(Vector2i(1, -1), to, false), expected - _catalog.river_crossing_extra_cost
	)


func test_pathfinder_routes_around_a_mountain_wall() -> void:
	_make_land()
	# High mountains along q = 0 except the top tile, plus a lake in the gap's way.
	for r: int in range(-RADIUS + 1, RADIUS + 1):
		_map.set_relief(Vector2i(0, r), &"high_mountains")
	var step: Callable = func(from: Vector2i, to: Vector2i) -> int: return _map.land_move_cost(from, to, false)
	var path: Array[Vector2i] = HexPathfinder.find_path(Vector2i(-2, 1), Vector2i(2, -1), step)
	assert_true(path.has(Vector2i(0, -RADIUS)), "must use the pass")
	for hex: Vector2i in path:
		assert_false(_map.get_relief(hex).impassable)


func _sample_map() -> HexMap:
	_make_land()
	_map.set_climate(Vector2i(0, 0), &"desert")
	_map.set_climate(Vector2i(-3, 1), &"deep_ocean")
	_map.set_relief(Vector2i(1, 2), &"mountains")
	_map.set_forest(Vector2i(-1, 0), true)
	_map.set_river(Vector2i(2, -2), Vector2i(3, -2), true)
	_map.set_river(Vector2i(2, -2), Vector2i(1, -1), true)
	return _map


func test_json_roundtrip() -> void:
	var original: HexMap = _sample_map()
	var data: Variant = JSON.parse_string(JSON.stringify(original.to_dict()))
	assert_true(HexMap.is_valid_dict(data, _catalog))
	var restored: HexMap = HexMap.from_dict(data, _catalog)
	assert_eq(restored.to_dict(), original.to_dict())
	assert_true(restored.has_river(Vector2i(1, -1), Vector2i(2, -2)))


## ADR 0025: land radius up to 200. Such a map must still pass the save check, or the
## match could be played but never loaded again.
func test_the_biggest_choosable_map_can_be_saved() -> void:
	var settings: MapGenSettings = MapGenSettings.load_default()
	var biggest: int = settings.map_radius(settings.land_radius_max)
	assert_lte(biggest, HexMap.MAX_RADIUS)
	var data: Dictionary = HexMap.create(biggest, _catalog).to_dict()
	assert_true(HexMap.is_valid_dict(data, _catalog))
	var units: UnitCatalog = GameRules.load_default().units
	var army: Army = Army.create(1, 1, Vector2i(-biggest, biggest), [&"infantry"] as Array[StringName], units)
	assert_true(Army.is_valid_dict(army.to_dict(), units, 1), "a hex on the edge of that map")


func test_reordered_catalog_still_loads_old_data() -> void:
	var data: Dictionary = _sample_map().to_dict()
	var reordered: TerrainCatalog = _catalog.duplicate()
	var climates: Array[TerrainClimate] = _catalog.climates.duplicate()
	climates.reverse()
	reordered.climates = climates
	var restored: HexMap = HexMap.from_dict(data, reordered)
	for hex: Vector2i in _map.all_hexes():
		assert_eq(restored.get_climate(hex).id, _map.get_climate(hex).id, str(hex))


func test_damaged_data_is_rejected() -> void:
	var damage: Array[Callable] = [
		func(d: Dictionary) -> void: d["radius"] = -1,
		func(d: Dictionary) -> void: d["radius"] = 2.5,
		func(d: Dictionary) -> void: (d["climate_ids"] as Array).append("lava"),
		func(d: Dictionary) -> void: (d["climate"] as Array).pop_back(),
		func(d: Dictionary) -> void: (d["relief"] as Array)[0] = 99,
		func(d: Dictionary) -> void: (d["forest"] as Array)[0] = 2,
		func(d: Dictionary) -> void: (d["rivers"] as Array)[0] = 8,
		func(d: Dictionary) -> void: d.erase("rivers"),
		func(d: Dictionary) -> void: d["relief_ids"] = [],
	]
	for i: int in damage.size():
		var data: Dictionary = _sample_map().to_dict()
		damage[i].call(data)
		assert_false(HexMap.is_valid_dict(data, _catalog), "damage #%d not detected" % i)
