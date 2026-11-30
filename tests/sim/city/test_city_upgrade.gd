extends GutTest
## Raising cities a level and choosing improvements afterwards (ADR 0018, question E).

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


func _upgrade(player_id: int = ME) -> UpgradeCityCommand:
	return UpgradeCityCommand.create(player_id, _city.id)


func _choose(improvement_id: StringName, player_id: int = ME) -> ChooseImprovementCommand:
	return ChooseImprovementCommand.create(player_id, _city.id, improvement_id)


# --- Data ---


func test_upgrade_rules_use_known_resources_and_get_harder() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_gt(rules.city.upgrades.size(), 0)
	var last_population: int = 0
	for step: CityLevelRule in rules.city.upgrades:
		assert_gt(step.required_population, last_population)
		last_population = step.required_population
		assert_true(rules.resources.is_amount_list(step.cost))
		assert_false(step.cost.is_empty())
	assert_true(rules.resources.is_amount_list(rules.city.further_upgrade_cost_step))
	assert_true(rules.resources.is_amount_list(rules.city.plain_upgrade_yield))
	assert_false(rules.city.plain_upgrade_yield.is_empty(), "endless upgrades bring something")


## Philipp, 2026-11-19: iron is hard to come by early, so the first two upgrades do without.
func test_the_first_two_upgrades_need_no_iron() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_gte(rules.city.upgrades.size(), 3)
	for i: int in 2:
		assert_false(rules.city.upgrades[i].cost.has(&"iron"), "upgrade %d" % (i + 1))
	assert_true(rules.city.upgrades[2].cost.has(&"iron"), "from the third on")


func test_improvements_are_distinct_and_do_something() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_gt(rules.city.improvements.size(), 0)
	var ids: Dictionary[StringName, bool] = {}
	for improvement: CityImprovement in rules.city.improvements:
		assert_false(ids.has(improvement.id))
		ids[improvement.id] = true
		assert_ne(improvement.display_name, "")
		assert_true(rules.resources.is_amount_list(improvement.yield_per_turn))
		assert_true(
			not improvement.yield_per_turn.is_empty() or improvement.extra_militia_units > 0
			or improvement.extra_sight > 0 or improvement.defense_bonus_percent > 0 or improvement.has_wall
			or improvement.morale_bonus > 0,
			"%s has no effect" % improvement.id
		)


func test_every_population_the_rules_ask_for_fits_into_the_territory() -> void:
	var rules: GameRules = GameRules.load_default()
	for i: int in rules.city.upgrades.size():
		var radius: int = rules.city.territory_radius(City.FIRST_LEVEL + i)
		var tiles: int = 3 * radius * (radius + 1)
		assert_lte(rules.city.upgrades[i].required_population, rules.economy.base_population + tiles, "upgrade %d" % i)


func test_the_militia_always_fits_into_one_army() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_between(rules.city.militia_units_max, 1, rules.army.max_units_per_army)
	var city: City = City.create(1, HOME, ME, false)
	city.level = 40
	for improvement: CityImprovement in rules.city.improvements:
		city.improvements.append(improvement.id)
	assert_eq(rules.city.militia_units_of(city), rules.city.militia_units_max)


# --- Upgrading ---


func test_a_grown_city_is_raised_and_owed_a_choice() -> void:
	_grow_to(_rules.upgrades[0].required_population)
	var command: UpgradeCityCommand = _upgrade()
	assert_true(command.validate(_state))
	var wood: int = _state.stockpile_of(ME).amount(&"wood")
	var events: Array[GameEvent] = command.apply(_state)
	assert_eq(_city.level, 2)
	assert_eq(_city.open_choices, 1)
	assert_eq(_city.improvements.size(), 0, "nothing is chosen for the player")
	assert_eq(_state.stockpile_of(ME).amount(&"wood"), wood - _rules.upgrades[0].cost[&"wood"])
	assert_true(events[0] is CityUpgradedEvent)
	assert_eq((events[0] as CityUpgradedEvent).new_level, 2)
	assert_true((events[0] as CityUpgradedEvent).has_open_choice)
	assert_eq((events[0] as CityUpgradedEvent).owner_id, ME)


func test_what_stops_an_upgrade() -> void:
	assert_false(_upgrade().validate(_state), "the city has not grown")
	_grow_to(_rules.upgrades[0].required_population)
	assert_true(_upgrade().validate(_state))
	assert_false(_upgrade(OTHER).validate(_state), "not their city, not their turn")
	assert_false(UpgradeCityCommand.create(ME, 99).validate(_state), "unknown city")
	_state.stockpiles.erase(ME)
	assert_false(_upgrade().validate(_state), "cannot pay")


func test_a_foreign_city_cannot_be_upgraded() -> void:
	_city.owner_id = OTHER
	_grow_to(_rules.upgrades[0].required_population)
	assert_false(_upgrade().validate(_state))


func test_cities_can_be_raised_without_end() -> void:
	_state.stockpile_of(ME).add({&"wood": 100000, &"iron": 100000} as Dictionary[StringName, int])
	for _i: int in _rules.upgrades.size() + 6:
		_grow_to(_rules.next_level(_city).required_population)
		assert_true(_upgrade().validate(_state), "level %d" % _city.level)
		_upgrade().apply(_state)
	assert_eq(_city.level, City.FIRST_LEVEL + _rules.upgrades.size() + 6)


func test_upgrades_beyond_the_list_cost_more_each_time() -> void:
	var last: CityLevelRule = _rules.upgrades.back()
	_city.level = City.FIRST_LEVEL + _rules.upgrades.size()
	var first_beyond: CityLevelRule = _rules.next_level(_city)
	_city.level += 1
	var second_beyond: CityLevelRule = _rules.next_level(_city)
	assert_eq(first_beyond.required_population, last.required_population)
	for resource_id: StringName in _rules.further_upgrade_cost_step:
		var step: int = _rules.further_upgrade_cost_step[resource_id]
		assert_eq(first_beyond.cost[resource_id], last.cost.get(resource_id, 0) + step)
		assert_eq(second_beyond.cost[resource_id], last.cost.get(resource_id, 0) + 2 * step)
	assert_eq(_rules.upgrades.back().cost, last.cost, "the rules themselves are not changed")


func test_once_every_improvement_is_taken_upgrades_bring_income() -> void:
	_state.stockpile_of(ME).add({&"wood": 100000, &"iron": 100000} as Dictionary[StringName, int])
	# Some improvements need a technology first.
	for tech: TechType in _state.rules.techs.techs:
		_state.research_of(ME).researched.append(tech.id)
	for improvement: CityImprovement in _rules.improvements:
		_grow_to(_rules.next_level(_city).required_population)
		assert_true(_upgrade().validate(_state))
		_upgrade().apply(_state)
		_choose(improvement.id).apply(_state)
	assert_false(Research.next_upgrade_brings_choice(_state, _city))
	var before: Dictionary[StringName, int] = Economy.income(_state, ME)
	var events: Array[GameEvent] = _upgrade().apply(_state)
	assert_eq(_city.open_choices, 0)
	assert_false((events[0] as CityUpgradedEvent).has_open_choice)
	assert_eq(_rules.plain_upgrades_of(_city), 1)
	var after: Dictionary[StringName, int] = Economy.income(_state, ME)
	for resource_id: StringName in _rules.plain_upgrade_yield:
		assert_eq(after[resource_id], before.get(resource_id, 0) + _rules.plain_upgrade_yield[resource_id])
	_upgrade().apply(_state)
	assert_eq(_rules.plain_upgrades_of(_city), 2)


# --- Choosing ---


func test_the_owner_chooses_the_improvement_after_the_upgrade() -> void:
	_grow_to(_rules.upgrades[0].required_population)
	assert_false(_choose(&"market").validate(_state), "nothing owed yet")
	_upgrade().apply(_state)
	assert_true(_choose(&"market").validate(_state))
	var events: Array[GameEvent] = _choose(&"market").apply(_state)
	assert_eq(_city.improvements, [&"market"] as Array[StringName])
	assert_eq(_city.open_choices, 0)
	assert_true(events[0] is CityImprovedEvent)
	assert_false(_choose(&"granary").validate(_state), "one choice per upgrade")


func test_what_stops_a_choice() -> void:
	_city.level = 2
	_city.open_choices = 1
	assert_false(_choose(&"palace").validate(_state), "unknown improvement")
	assert_false(_choose(&"market", OTHER).validate(_state), "not their city")
	assert_false(ChooseImprovementCommand.create(ME, 99, &"market").validate(_state), "unknown city")
	_city.improvements.append(&"market")
	assert_false(_choose(&"market").validate(_state), "each improvement once per city")
	assert_true(_choose(&"granary").validate(_state))


func test_a_choice_can_wait_and_several_can_be_open() -> void:
	_grow_to(_rules.upgrades[1].required_population)
	_upgrade().apply(_state)
	_upgrade().apply(_state)
	assert_eq(_city.open_choices, 2)
	EndTurnCommand.create(ME).apply(_state)
	EndTurnCommand.create(OTHER).apply(_state)
	assert_true(_choose(&"market").validate(_state))
	_choose(&"market").apply(_state)
	assert_true(_choose(&"barracks").validate(_state))


# --- Effects ---


func test_income_improvements_pay_every_turn() -> void:
	var before: Dictionary[StringName, int] = Economy.income(_state, ME)
	_city.level = 3
	_city.improvements.append(&"market")
	_city.improvements.append(&"workshop")
	var after: Dictionary[StringName, int] = Economy.income(_state, ME)
	assert_eq(after[&"gold"], before.get(&"gold", 0) + _rules.find_improvement(&"market").yield_per_turn[&"gold"])
	assert_eq(after[&"wood"], _rules.find_improvement(&"workshop").yield_per_turn[&"wood"])
	assert_eq(after[&"iron"], _rules.find_improvement(&"workshop").yield_per_turn[&"iron"])


func test_an_open_choice_is_no_plain_upgrade() -> void:
	_city.level = 2
	_city.open_choices = 1
	assert_eq(_rules.plain_upgrades_of(_city), 0)
	assert_eq(Economy.income(_state, ME), {&"gold": 1} as Dictionary[StringName, int])


func test_barracks_and_level_strengthen_the_militia() -> void:
	assert_eq(_rules.militia_units_of(_city), 1)
	_city.level = 2
	assert_eq(_rules.militia_units_of(_city), 2)
	_city.improvements.append(&"barracks")
	assert_eq(_rules.militia_units_of(_city), 3)
	assert_eq(CityMilitia.unit_type_ids(_city, _rules).size(), 3)


func test_a_watchtower_sees_farther_at_once() -> void:
	_state.explored.erase(ME)
	FogOfWar.reveal_visible(_state, ME)
	_city.level = 2
	_city.open_choices = 1
	var far: Vector2i = Vector2i(_rules.sight_radius(_city.level) + 1, 0)
	assert_false(FogOfWar.is_explored(_state, ME, far))
	_choose(&"watchtower").apply(_state)
	assert_true(FogOfWar.is_explored(_state, ME, far))
	assert_eq(_rules.sight_radius_of(_city), _rules.sight_radius(_city.level) + 1)


func test_the_territory_grows_at_the_level_the_rules_say() -> void:
	var small: int = Territory.tiles_of(_state, _city.id).size()
	_city.level = 2
	assert_eq(Territory.tiles_of(_state, _city.id).size(), small, "not yet")
	_city.level = 3
	assert_gt(Territory.tiles_of(_state, _city.id).size(), small)
	_city.level = 30
	var last: int = _rules.territory_radius_by_level.back()
	assert_eq(Territory.tiles_of(_state, _city.id).size(), 1 + 3 * last * (last + 1), "levels beyond the list keep the last radius")


func test_an_upgrade_explores_the_new_sight() -> void:
	_state.explored.erase(ME)
	FogOfWar.reveal_visible(_state, ME)
	_city.level = 2
	_grow_to(_rules.upgrades[1].required_population)
	var far: Vector2i = Vector2i(_rules.sight_radius(3), 0)
	assert_false(FogOfWar.is_explored(_state, ME, far))
	_upgrade().apply(_state)
	assert_true(FogOfWar.is_explored(_state, ME, far))


# --- City wall ---


func test_a_wall_protects_the_defenders_in_a_computed_battle() -> void:
	assert_eq(_rules.defense_bonus_percent_of(_city), 0)
	assert_false(_rules.has_wall(_city))
	_city.level = 2
	_city.improvements.append(&"wall")
	assert_gt(_rules.defense_bonus_percent_of(_city), 0)
	assert_true(_rules.has_wall(_city))


func test_a_walled_city_holds_out_better() -> void:
	# The same attack on the same militia, with and without the wall, over many battles.
	var figures_left: Dictionary[bool, int] = {false: 0, true: 0}
	for walled: bool in [false, true]:
		for seed_value: int in 30:
			var state: GameState = BattleTestWorld.state(seed_value)
			var city: City = state.add_city(Vector2i(1, 0), OTHER, false)
			city.level = 3
			if walled:
				city.improvements.append(&"wall")
			var attacker: Army = BattleTestWorld.army(state, ME, HOME, [&"infantry", &"infantry"])
			AttackArmyCommand.create(ME, attacker.id, Vector2i(1, 0)).apply(state)
			var result: BattleResolvedCommand = AutoResolve.resolve(state)
			for left: int in result.defender_figures:
				figures_left[walled] += left
	assert_gt(figures_left[true], figures_left[false])


# --- Save and codec ---


func test_level_improvements_and_open_choices_survive_saving() -> void:
	_city.level = 4
	_city.improvements.append(&"market")
	_city.improvements.append(&"barracks")
	_city.open_choices = 1
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var restored: City = GameState.from_dict(data).find_city(_city.id)
	assert_eq(restored.level, 4)
	assert_eq(restored.improvements, [&"market", &"barracks"] as Array[StringName])
	assert_eq(restored.open_choices, 1)


func test_a_very_high_level_is_a_valid_save() -> void:
	_city.level = 37
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))


func test_saves_with_impossible_cities_are_rejected() -> void:
	_city.level = 2
	_city.improvements.append(&"market")
	for change: Callable in [
		func(d: Dictionary) -> void: d["cities"][0]["improvements"] = ["palace"],
		func(d: Dictionary) -> void: d["cities"][0]["improvements"] = ["market", "granary"],
		func(d: Dictionary) -> void: d["cities"][0]["open_choices"] = 1,
		func(d: Dictionary) -> void: d["cities"][0]["level"] = 3; d["cities"][0]["improvements"] = ["market", "market"],
		func(d: Dictionary) -> void: d["cities"][0]["level"] = 40; d["cities"][0]["open_choices"] = 30,
		func(d: Dictionary) -> void: d["cities"][0].erase("improvements"),
		func(d: Dictionary) -> void: d["cities"][0].erase("open_choices"),
		func(d: Dictionary) -> void: d["cities"][0]["improvements"] = [3],
	]:
		var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
		change.call(data)
		assert_false(GameState.is_valid_dict(data))


func test_both_commands_survive_the_codec() -> void:
	_grow_to(_rules.upgrades[0].required_population)
	var upgrade: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(_upgrade().to_dict())))
	assert_true(upgrade is UpgradeCityCommand)
	assert_true(upgrade.validate(_state))
	upgrade.apply(_state)
	var choice: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(_choose(&"granary").to_dict())))
	assert_true(choice is ChooseImprovementCommand)
	assert_eq((choice as ChooseImprovementCommand).improvement_id, &"granary")
	assert_true(choice.validate(_state))


# --- A third ring of territory with the last improvement (Philipp, 2026-11-19) ---


## The level at which a city has every improvement open from the start: one upgrade for each
## of them. Improvements behind a technology (the theater, ADR 0027) do not move the third ring.
func _full_level() -> int:
	var open: int = _rules.improvements.filter(
		func(improvement: CityImprovement) -> bool: return _state.rules.techs.unlocking_tech_of_improvement(improvement.id) == null
	).size()
	return City.FIRST_LEVEL + open


func test_the_last_improvement_widens_the_territory_to_three_tiles() -> void:
	var widest: int = 0
	for level: int in range(City.FIRST_LEVEL, _full_level()):
		widest = maxi(widest, _rules.territory_radius(level))
	assert_eq(widest, 2, "two tiles at most before the last improvement")
	assert_eq(_rules.territory_radius(_full_level()), 3)
	assert_eq(_rules.territory_radius(_full_level() + 5), 3, "and it stays at three: later upgrades only bring gold")


func test_a_city_at_the_last_level_owns_and_sees_the_third_ring() -> void:
	var outer: Vector2i = Vector2i(3, 0)
	_city.level = _full_level() - 1
	assert_false(Territory.city_by_hex(_state).has(outer))
	_city.level = _full_level()
	assert_eq(Territory.city_by_hex(_state).get(outer, -1), _city.id)
	assert_eq(Territory.tiles_of(_state, _city.id).size(), 1 + 3 * 3 * 4, "the city's tile and three full rings")
	assert_eq(_rules.sight_radius(_full_level()), 3 + _rules.sight_beyond_territory, "the city sees one tile beyond, as before")
	# The new land can be built on like the rest.
	assert_true(BuildOnTileCommand.create(ME, outer, &"farm").validate(_state))

