extends GutTest
## City data, its rules and its place in the GameState and the save (ADR 0018).

const SEED: int = 4711


func _players() -> Array[PlayerState]:
	return [
		PlayerState.create(10, "Player", false),
		PlayerState.create(20, "Bot A", true),
		PlayerState.create(30, "Bot B", true),
	] as Array[PlayerState]


func test_city_roundtrip() -> void:
	var city: City = City.create(7, Vector2i(-3, 5), 20, true)
	city.level = 2
	var data: Dictionary = JSON.parse_string(JSON.stringify(city.to_dict()))
	assert_true(City.is_valid_dict(data))
	var restored: City = City.from_dict(data)
	assert_eq(restored.id, 7)
	assert_eq(restored.hex, Vector2i(-3, 5))
	assert_eq(restored.owner_id, 20)
	assert_true(restored.is_capital)
	assert_eq(restored.level, 2)


func test_neutral_city_roundtrip() -> void:
	var city: City = City.create(1, Vector2i.ZERO, City.NO_OWNER, false)
	assert_true(city.is_neutral())
	var data: Dictionary = JSON.parse_string(JSON.stringify(city.to_dict()))
	assert_true(City.is_valid_dict(data))
	assert_true(City.from_dict(data).is_neutral())


func test_broken_city_data_is_rejected() -> void:
	var good: Dictionary = City.create(1, Vector2i.ZERO, 10, false).to_dict()
	for change: Callable in [
		func(d: Dictionary) -> void: d.erase("hex"),
		func(d: Dictionary) -> void: d["owner_id"] = -2,
		func(d: Dictionary) -> void: d["level"] = 0,
		func(d: Dictionary) -> void: d["is_capital"] = 1,
		func(d: Dictionary) -> void: d["hex"] = [0],
	]:
		var data: Dictionary = good.duplicate(true)
		change.call(data)
		assert_false(City.is_valid_dict(data))


func test_default_rules_are_usable() -> void:
	var rules: CityRules = CityRules.load_default()
	assert_gt(rules.land_tiles_per_city, 0)
	assert_gt(rules.min_city_distance, 0)
	assert_gt(rules.territory_radius(City.FIRST_LEVEL), 0)
	assert_gt(rules.sight_radius(City.FIRST_LEVEL), rules.territory_radius(City.FIRST_LEVEL))


func test_territory_radius_uses_the_last_entry_beyond_the_list() -> void:
	var rules: CityRules = CityRules.new()
	rules.territory_radius_by_level = [1, 2] as Array[int]
	assert_eq(rules.territory_radius(1), 1)
	assert_eq(rules.territory_radius(2), 2)
	assert_eq(rules.territory_radius(9), 2)
	rules.territory_radius_by_level = [] as Array[int]
	assert_eq(rules.territory_radius(1), 0)


func test_every_player_starts_with_a_capital_under_the_first_army() -> void:
	var state: GameState = GameState.new_game(SEED, _players(), 14)
	for player: PlayerState in state.players:
		var own: Array[City] = state.cities_of(player.id)
		assert_eq(own.size(), 1)
		assert_true(own[0].is_capital)
		assert_eq(own[0].hex, state.armies_of(player.id)[0].hex)


func test_small_map_has_neutral_cities_to_conquer() -> void:
	var state: GameState = GameState.new_game(SEED, _players(), 14)
	var neutral: Array[City] = state.cities_of(City.NO_OWNER)
	assert_gt(neutral.size(), 2)
	for city: City in neutral:
		assert_false(city.is_capital)


func test_city_lookup() -> void:
	var state: GameState = GameState.new_game(SEED, _players(), 14)
	var city: City = state.cities[1]
	assert_same(state.find_city(city.id), city)
	assert_same(state.city_at(city.hex), city)
	assert_null(state.find_city(999))
	assert_eq(state.next_city_id, state.cities.size() + 1)


func test_same_seed_gives_the_same_cities() -> void:
	var a: GameState = GameState.new_game(SEED, _players(), 14)
	var b: GameState = GameState.new_game(SEED, _players(), 14)
	assert_eq(JSON.stringify(a.to_dict()["cities"]), JSON.stringify(b.to_dict()["cities"]))
	var c: GameState = GameState.new_game(SEED + 1, _players(), 14)
	assert_ne(JSON.stringify(a.to_dict()["cities"]), JSON.stringify(c.to_dict()["cities"]))


func test_cities_survive_saving_and_loading() -> void:
	var state: GameState = GameState.new_game(SEED, _players(), 8)
	state.cities[0].level = 2
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var restored: GameState = GameState.from_dict(data)
	assert_eq(JSON.stringify(restored.to_dict()["cities"]), JSON.stringify(state.to_dict()["cities"]))
	assert_eq(restored.next_city_id, state.next_city_id)


func test_saves_with_broken_cities_are_rejected() -> void:
	var state: GameState = GameState.new_game(SEED, _players(), 8)
	assert_gt(state.cities.size(), 1)
	for change: Callable in [
		func(d: Dictionary) -> void: d.erase("cities"),
		func(d: Dictionary) -> void: d["next_city_id"] = 1,
		func(d: Dictionary) -> void: d["cities"][0]["owner_id"] = 99,
		func(d: Dictionary) -> void: d["cities"][0]["hex"] = [50, 50],
		func(d: Dictionary) -> void: d["cities"][1]["hex"] = d["cities"][0]["hex"],
		func(d: Dictionary) -> void: d["cities"][1]["id"] = d["cities"][0]["id"],
	]:
		var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
		change.call(data)
		assert_false(GameState.is_valid_dict(data))
