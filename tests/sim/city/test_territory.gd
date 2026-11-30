extends GutTest
## Which tiles belong to which city, and what a city sees (ADR 0018).

const RADIUS: int = 8
const ME: int = 1
const OTHER: int = 2

var _state: GameState


func before_each() -> void:
	_state = GameState.new()
	_state.players = [PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true)] as Array[PlayerState]
	_state.map = HexMap.create(RADIUS, TerrainCatalog.load_default())
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	_state.rules.city = CityRules.new()
	_state.rules.city.territory_radius_by_level = [1, 2] as Array[int]
	_state.rules.city.sight_beyond_territory = 1


func test_a_city_owns_the_tiles_around_it() -> void:
	var city: City = _state.add_city(Vector2i.ZERO, ME, true)
	var tiles: Array[Vector2i] = Territory.tiles_of(_state, city.id)
	assert_eq(tiles.size(), 7)
	for hex: Vector2i in HexMath.within(Vector2i.ZERO, 1):
		assert_has(tiles, hex)


func test_a_bigger_city_owns_more() -> void:
	var city: City = _state.add_city(Vector2i.ZERO, ME, true)
	city.level = 2
	assert_eq(Territory.tiles_of(_state, city.id).size(), 19)


func test_territory_ends_at_the_edge_of_the_map() -> void:
	var city: City = _state.add_city(Vector2i(RADIUS, 0), ME, true)
	for hex: Vector2i in Territory.tiles_of(_state, city.id):
		assert_true(_state.map.contains(hex))
	assert_eq(Territory.tiles_of(_state, city.id).size(), 4)


func test_overlap_goes_to_the_nearer_city() -> void:
	var big: City = _state.add_city(Vector2i.ZERO, ME, true)
	big.level = 2
	var small: City = _state.add_city(Vector2i(3, 0), OTHER, true)
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(_state)
	assert_eq(owners[Vector2i(2, 0)], small.id, "one step from the small city, two from the big one")
	assert_eq(owners[Vector2i(1, 0)], big.id)
	assert_eq(owners[Vector2i(3, 0)], small.id, "a city always keeps its own tile")


func test_a_tie_goes_to_the_older_city() -> void:
	var first: City = _state.add_city(Vector2i.ZERO, ME, true)
	var second: City = _state.add_city(Vector2i(2, 0), OTHER, true)
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(_state)
	assert_eq(owners[Vector2i(1, 0)], first.id)
	assert_eq(owners[Vector2i(2, 0)], second.id)


func test_tiles_outside_every_territory_have_no_city() -> void:
	_state.add_city(Vector2i.ZERO, ME, true)
	assert_false(Territory.city_by_hex(_state).has(Vector2i(4, 0)))


func test_a_city_sees_its_territory_and_one_tile_beyond() -> void:
	_state.add_city(Vector2i.ZERO, ME, true)
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(_state, ME)
	assert_eq(visible.size(), 19)
	assert_true(visible.has(Vector2i(2, 0)))
	assert_false(visible.has(Vector2i(3, 0)))


func test_foreign_and_neutral_cities_show_nothing() -> void:
	_state.add_city(Vector2i.ZERO, OTHER, true)
	_state.add_city(Vector2i(5, 0), City.NO_OWNER, false)
	assert_eq(FogOfWar.visible_hexes(_state, ME).size(), 0)


func test_a_city_explores_what_it_sees() -> void:
	_state.add_city(Vector2i.ZERO, ME, true)
	FogOfWar.reveal_visible(_state, ME)
	assert_true(FogOfWar.is_explored(_state, ME, Vector2i(2, 0)))
	assert_false(FogOfWar.is_explored(_state, ME, Vector2i(3, 0)))


# --- Kept between calls (big maps, ADR 0025) ---


## Territories are kept in the state until the cities change; every change that moves a
## border must show at once.
func test_kept_territories_follow_every_change_of_the_cities() -> void:
	var city: City = _state.add_city(Vector2i.ZERO, ME, true)
	assert_eq(Territory.city_by_hex(_state).size(), 7)
	city.level = 2
	assert_eq(Territory.city_by_hex(_state).size(), 19, "a city that grew")
	var other: City = _state.add_city(Vector2i(6, 0), OTHER, true)
	assert_eq(Territory.city_by_hex(_state).get(Vector2i(6, 0)), other.id, "a new city")
	other.hex = Vector2i(-6, 0)
	assert_eq(Territory.city_by_hex(_state).get(Vector2i(-6, 0)), other.id, "a moved city")
	assert_false(Territory.city_by_hex(_state).has(Vector2i(6, 0)))
	_state.cities.erase(other)
	assert_false(Territory.city_by_hex(_state).has(Vector2i(-6, 0)), "a removed city")
	_state.map = HexMap.create(1, TerrainCatalog.load_default())
	assert_eq(Territory.city_by_hex(_state).size(), 7, "another map")


func test_the_kept_territory_cannot_be_changed_by_a_caller() -> void:
	_state.add_city(Vector2i.ZERO, ME, true)
	assert_true(Territory.city_by_hex(_state).is_read_only())


func test_cities_are_found_by_id_and_tile_after_every_change() -> void:
	var first: City = _state.add_city(Vector2i.ZERO, ME, true)
	assert_eq(_state.find_city(first.id), first)
	assert_eq(_state.city_at(Vector2i.ZERO), first)
	var second: City = _state.add_city(Vector2i(3, 0), OTHER, true)
	assert_eq(_state.city_at(Vector2i(3, 0)), second, "a new city")
	second.hex = Vector2i(0, 3)
	assert_null(_state.city_at(Vector2i(3, 0)), "a moved city is gone from its old tile")
	assert_eq(_state.city_at(Vector2i(0, 3)), second, "and found on its new one")
	_state.cities.erase(first)
	assert_null(_state.find_city(first.id), "a removed city")
	assert_null(_state.city_at(Vector2i.ZERO))
