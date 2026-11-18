extends GutTest
## Raising cities a level and choosing improvements (ADR 0018, question E).

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
const HOME: Vector2i = Vector2i.ZERO

var _state: GameState
var _city: City
var _rules: CityRules


func before_each() -> void:
	_state = BattleTestWorld.state()
	_rules = _state.rules.city
	_city = _state.add_city(HOME, ME, true)
	_state.stockpile_of(ME).add({&"wood": 100, &"iron": 100} as Dictionary[StringName, int])


## Puts buildings around the city until it has `population` inhabitants.
func _grow_to(population: int) -> void:
	var tiles: Array[Vector2i] = HexMath.within(HOME, 2)
	var next: int = 0
	while Economy.population(_state, _city) < population and next < tiles.size():
		if tiles[next] != HOME and Territory.city_by_hex(_state).get(tiles[next], -1) == _city.id:
			_state.buildings[tiles[next]] = &"farm"
		next += 1
	assert_gte(Economy.population(_state, _city), population, "test setup: not enough room to grow")


func _upgrade(improvement_id: StringName, player_id: int = ME) -> UpgradeCityCommand:
	return UpgradeCityCommand.create(player_id, _city.id, improvement_id)


# --- Data ---


func test_upgrade_rules_use_known_resources_and_get_harder() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_gt(rules.city.upgrades.size(), 0)
	assert_eq(rules.city.max_level(), City.FIRST_LEVEL + rules.city.upgrades.size())
	var last_population: int = 0
	for step: CityLevelRule in rules.city.upgrades:
		assert_gt(step.required_population, last_population)
		last_population = step.required_population
		assert_true(rules.resources.is_amount_list(step.cost))
		assert_false(step.cost.is_empty())
	assert_gte(rules.city.territory_radius_by_level.size(), rules.city.max_level())


func test_improvements_are_distinct_and_do_something() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_gte(rules.city.improvements.size(), rules.city.upgrades.size(), "every upgrade has a choice left")
	var ids: Dictionary[StringName, bool] = {}
	for improvement: CityImprovement in rules.city.improvements:
		assert_false(ids.has(improvement.id))
		ids[improvement.id] = true
		assert_ne(improvement.display_name, "")
		assert_true(rules.resources.is_amount_list(improvement.yield_per_turn))
		assert_true(
			not improvement.yield_per_turn.is_empty() or improvement.extra_militia_units > 0 or improvement.extra_sight > 0,
			"%s has no effect" % improvement.id
		)


func test_the_highest_level_can_be_reached_inside_the_territory() -> void:
	var rules: GameRules = GameRules.load_default()
	var last: CityLevelRule = rules.city.upgrades.back()
	var radius: int = rules.city.territory_radius(rules.city.max_level() - 1)
	var tiles: int = 3 * radius * (radius + 1)
	assert_lte(last.required_population, rules.economy.base_population + tiles)


# --- Command ---


func test_a_grown_city_is_raised_and_gets_the_improvement() -> void:
	_grow_to(_rules.upgrades[0].required_population)
	var command: UpgradeCityCommand = _upgrade(&"market")
	assert_true(command.validate(_state))
	var wood: int = _state.stockpile_of(ME).amount(&"wood")
	var events: Array[GameEvent] = command.apply(_state)
	assert_eq(_city.level, 2)
	assert_eq(_city.improvements, [&"market"] as Array[StringName])
	assert_eq(_state.stockpile_of(ME).amount(&"wood"), wood - _rules.upgrades[0].cost[&"wood"])
	assert_true(events[0] is CityUpgradedEvent)
	assert_eq((events[0] as CityUpgradedEvent).new_level, 2)


func test_what_stops_an_upgrade() -> void:
	assert_false(_upgrade(&"market").validate(_state), "the city has not grown")
	_grow_to(_rules.upgrades[0].required_population)
	assert_false(_upgrade(&"palace").validate(_state), "unknown improvement")
	assert_false(_upgrade(&"market", OTHER).validate(_state), "not their city, not their turn")
	assert_false(UpgradeCityCommand.create(ME, 99, &"market").validate(_state), "unknown city")
	_state.stockpiles.erase(ME)
	assert_false(_upgrade(&"market").validate(_state), "cannot pay")


func test_each_improvement_once_per_city() -> void:
	_grow_to(_rules.upgrades[1].required_population)
	_upgrade(&"market").apply(_state)
	assert_false(_upgrade(&"market").validate(_state))
	assert_true(_upgrade(&"granary").validate(_state))


func test_no_upgrade_beyond_the_highest_level() -> void:
	_city.level = _rules.max_level()
	_grow_to(_rules.upgrades.back().required_population)
	assert_false(_upgrade(&"market").validate(_state))


func test_a_foreign_city_cannot_be_upgraded() -> void:
	_city.owner_id = OTHER
	_grow_to(_rules.upgrades[0].required_population)
	assert_false(_upgrade(&"market").validate(_state))


# --- Effects ---


func test_income_improvements_pay_every_turn() -> void:
	var before: Dictionary[StringName, int] = Economy.income(_state, ME)
	_city.improvements.append(&"market")
	_city.improvements.append(&"workshop")
	var after: Dictionary[StringName, int] = Economy.income(_state, ME)
	assert_eq(after[&"gold"], before.get(&"gold", 0) + _rules.find_improvement(&"market").yield_per_turn[&"gold"])
	assert_eq(after[&"wood"], _rules.find_improvement(&"workshop").yield_per_turn[&"wood"])
	assert_eq(after[&"iron"], _rules.find_improvement(&"workshop").yield_per_turn[&"iron"])


func test_barracks_and_level_strengthen_the_militia() -> void:
	assert_eq(_rules.militia_units_of(_city), 1)
	_city.level = 2
	assert_eq(_rules.militia_units_of(_city), 2)
	_city.improvements.append(&"barracks")
	assert_eq(_rules.militia_units_of(_city), 3)
	assert_eq(CityMilitia.unit_type_ids(_city, _rules).size(), 3)


func test_a_watchtower_sees_farther() -> void:
	_state.explored.erase(ME)
	var before: int = FogOfWar.visible_hexes(_state, ME).size()
	_city.improvements.append(&"watchtower")
	assert_gt(FogOfWar.visible_hexes(_state, ME).size(), before)
	assert_eq(_rules.sight_radius_of(_city), _rules.sight_radius(_city.level) + 1)


func test_the_territory_grows_at_the_level_the_rules_say() -> void:
	var small: int = Territory.tiles_of(_state, _city.id).size()
	_city.level = 2
	assert_eq(Territory.tiles_of(_state, _city.id).size(), small, "not yet")
	_city.level = 3
	assert_gt(Territory.tiles_of(_state, _city.id).size(), small)


func test_an_upgrade_explores_the_new_sight() -> void:
	_state.explored.erase(ME)
	FogOfWar.reveal_visible(_state, ME)
	_city.level = 2
	_grow_to(_rules.upgrades[1].required_population)
	var far: Vector2i = Vector2i(_rules.sight_radius(3), 0)
	assert_false(FogOfWar.is_explored(_state, ME, far))
	_upgrade(&"market").apply(_state)
	assert_true(FogOfWar.is_explored(_state, ME, far))


# --- Save and codec ---


func test_level_and_improvements_survive_saving() -> void:
	_city.level = 3
	_city.improvements.append(&"market")
	_city.improvements.append(&"barracks")
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var restored: City = GameState.from_dict(data).find_city(_city.id)
	assert_eq(restored.level, 3)
	assert_eq(restored.improvements, [&"market", &"barracks"] as Array[StringName])


func test_saves_with_impossible_cities_are_rejected() -> void:
	_city.level = 2
	_city.improvements.append(&"market")
	for change: Callable in [
		func(d: Dictionary) -> void: d["cities"][0]["improvements"] = ["palace"],
		func(d: Dictionary) -> void: d["cities"][0]["improvements"] = ["market", "granary"],
		func(d: Dictionary) -> void: d["cities"][0]["level"] = 3; d["cities"][0]["improvements"] = ["market", "market"],
		func(d: Dictionary) -> void: d["cities"][0]["level"] = _rules.max_level() + 1,
		func(d: Dictionary) -> void: d["cities"][0].erase("improvements"),
		func(d: Dictionary) -> void: d["cities"][0]["improvements"] = [3],
	]:
		var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
		change.call(data)
		assert_false(GameState.is_valid_dict(data))


func test_upgrade_command_survives_the_codec() -> void:
	_grow_to(_rules.upgrades[0].required_population)
	var decoded: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(_upgrade(&"granary").to_dict())))
	assert_true(decoded is UpgradeCityCommand)
	assert_eq((decoded as UpgradeCityCommand).improvement_id, &"granary")
	assert_true(decoded.validate(_state))
