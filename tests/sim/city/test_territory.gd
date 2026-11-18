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
