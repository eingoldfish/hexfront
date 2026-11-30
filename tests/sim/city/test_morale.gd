extends GutTest
## The morale of cities (ADR 0027): factors, target, drift, garrison and unrest, tax.

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
const HOME: Vector2i = Vector2i(-5, 0)

var _state: GameState
var _rules: MoraleRules
var _capital: City


func before_each() -> void:
	_state = BattleTestWorld.state()
	_rules = _state.rules.morale
	_capital = _state.add_city(HOME, ME, true)
	_state.stockpile_of(ME).add({&"food": 5} as Dictionary[StringName, int])


func _factor(city: City, id: StringName) -> int:
	var sum: int = 0
	for factor: Morale.Factor in Morale.factors(_state, city):
		if factor.id == id:
			sum += factor.amount
	return sum


func _end_round() -> void:
	# The other player's turn, then mine again.
	EndTurnCommand.create(ME).apply(_state)
	EndTurnCommand.create(OTHER).apply(_state)


# --- Factors and target (questions A and B) ---


func test_the_data_holds_the_agreed_starting_values() -> void:
	assert_eq(_rules.base, 60)
	assert_eq(_rules.drift_per_round, 5)
	assert_eq(_rules.garrison_thresholds, [70, 50, 30] as Array[int])
	assert_eq(_state.rules.city.find_improvement(&"theater").morale_bonus, 15)
	assert_eq(_state.rules.techs.unlocking_tech_of_improvement(&"theater").id, &"stagecraft")


func test_a_capital_stands_above_the_base() -> void:
	assert_eq(Morale.target(_state, _capital), 75)
	assert_eq(_factor(_capital, Morale.CAPITAL), 15)
	assert_eq(Morale.current(_state, _capital), 75, "a city with no morale yet stands at its target")


func test_distance_to_the_capital_costs_up_to_a_maximum() -> void:
	var near: City = _state.add_city(HOME + Vector2i(4, 0), ME, false)
	var middle: City = _state.add_city(HOME + Vector2i(5, 0), ME, false)
	var far: City = _state.add_city(HOME + Vector2i(10, 0), ME, false)
	assert_eq(_factor(near, Morale.DISTANCE), 0)
	assert_eq(_factor(middle, Morale.DISTANCE), -2)
	assert_eq(_factor(far, Morale.DISTANCE), -4)
	assert_eq(Morale.target(_state, far), 56)
	_capital.owner_id = OTHER
	assert_eq(_factor(far, Morale.DISTANCE), -_rules.distance_penalty_max, "without a capital the most")
	assert_eq(_factor(_capital, Morale.CAPITAL), 0, "someone else's capital does not cheer its new owner")


func test_improvements_hunger_and_enemies_move_the_target() -> void:
	_capital.improvements.append(&"granary")
	_capital.improvements.append(&"market")
	_capital.improvements.append(&"wall")
	assert_eq(Morale.target(_state, _capital), 95, "granary and market +10 each, the wall nothing")
	_state.stockpile_of(ME).pay({&"food": 5} as Dictionary[StringName, int])
	assert_eq(_factor(_capital, Morale.HUNGER), -20)
	BattleTestWorld.army(_state, OTHER, HOME + Vector2i(1, 0), [&"infantry"])
	assert_eq(_factor(_capital, Morale.ENEMY_IN_TERRITORY), -10)
	assert_eq(Morale.target(_state, _capital), 65)


func test_an_enemy_outside_the_territory_and_own_troops_do_not_count() -> void:
	BattleTestWorld.army(_state, ME, HOME + Vector2i(1, 0), [&"infantry"])
	BattleTestWorld.army(_state, OTHER, HOME + Vector2i(4, 0), [&"infantry"])
	assert_eq(_factor(_capital, Morale.ENEMY_IN_TERRITORY), 0)


func test_the_target_stays_on_the_scale() -> void:
	_capital.capital_of = City.NO_OWNER
	_capital.conquered_round = _state.turn
	_state.stockpile_of(ME).pay({&"food": 5} as Dictionary[StringName, int])
	BattleTestWorld.army(_state, OTHER, HOME + Vector2i(1, 0), [&"infantry"])
	assert_eq(Morale.target(_state, _capital), 0, "60 - 30 - 20 - 10 - 15 is below the scale")


# --- Conquest ---


func test_a_conquered_city_gets_over_it_round_by_round() -> void:
	var town: City = _state.add_city(Vector2i(1, 0), OTHER, false)
	var attacker: Army = BattleTestWorld.army(_state, ME, Vector2i.ZERO, [&"infantry"])
	AttackArmyCommand.create(ME, attacker.id, town.hex).apply(_state)
	var defender: Army = _state.find_army(_state.pending_battle.defender_army_id)
	var theirs: Array[int] = []
	theirs.resize(defender.units.size())
	theirs.fill(0)
	BattleResolvedCommand.create(ME, BattleOutcome.ATTACKER_WON, [8] as Array[int], theirs).apply(_state)
	assert_eq(town.owner_id, ME)
	assert_eq(town.conquered_round, _state.turn)
	assert_eq(town.morale, City.MORALE_UNSET, "it starts at its target")
	assert_eq(_factor(town, Morale.CONQUERED), -30)
	_state.turn += 1
	assert_eq(_factor(town, Morale.CONQUERED), -27)
	_state.turn += 9
	assert_eq(_factor(town, Morale.CONQUERED), 0, "forgotten after ten rounds")


# --- Drift, garrison and unrest (questions A and C) ---


func test_morale_moves_towards_the_target_by_a_few_points() -> void:
	BattleTestWorld.army(_state, ME, HOME, [&"infantry", &"infantry", &"infantry"])
	_capital.morale = 30
	assert_eq(Morale.next_value(_state, _capital), 35)
	_capital.morale = 100
	assert_eq(Morale.next_value(_state, _capital), 95)
	_capital.morale = 73
	assert_eq(Morale.next_value(_state, _capital), 75, "no further than the target")


func test_lower_morale_wants_more_troops() -> void:
	for pair: Array in [[100, 0], [70, 0], [69, 1], [50, 1], [49, 2], [30, 2], [29, 3], [0, 3]]:
		_capital.morale = pair[0]
		assert_eq(Morale.required_garrison(_state, _capital), pair[1], "morale %d" % pair[0])


func test_every_missing_troop_costs_five_more_each_round() -> void:
	_capital.morale = 45
	assert_eq(Morale.missing_troops(_state, _capital), 2)
	assert_true(Morale.has_unrest(_state, _capital))
	assert_eq(Morale.next_value(_state, _capital), 45 + 5 - 10)
	BattleTestWorld.army(_state, ME, HOME, [&"infantry"])
	assert_eq(Morale.missing_troops(_state, _capital), 1)
	assert_eq(Morale.next_value(_state, _capital), 45 + 5 - 5)
	_state.army_at(HOME).units.append(_state.army_at(HOME).units[0])
	assert_false(Morale.has_unrest(_state, _capital))


func test_unrest_drives_morale_below_the_target_down_to_zero() -> void:
	_capital.morale = 4
	assert_eq(Morale.next_value(_state, _capital), 0)


func test_a_foreign_army_on_the_tile_is_no_garrison() -> void:
	_capital.morale = 60
	BattleTestWorld.army(_state, OTHER, HOME, [&"infantry"])
	assert_eq(Morale.garrison(_state, _capital), 0)


func test_morale_moves_at_the_start_of_the_owners_turn() -> void:
	var theirs: City = _state.add_city(Vector2i(5, 0), OTHER, true)
	_capital.morale = 40
	theirs.morale = 40
	EndTurnCommand.create(ME).apply(_state)
	assert_eq(_capital.morale, 40, "not in the other player's turn")
	assert_eq(theirs.morale, 40 + 5 - 2 * 5, "theirs at the start of theirs: two troops missing")
	EndTurnCommand.create(OTHER).apply(_state)
	assert_eq(_capital.morale, 40 + 5 - 2 * 5)


func test_a_city_without_morale_takes_its_target_at_the_first_turn() -> void:
	BattleTestWorld.army(_state, ME, HOME, [&"infantry"])
	_end_round()
	assert_eq(_capital.morale, 75)


func test_neutral_cities_have_no_unrest() -> void:
	var neutral: City = _state.add_city(Vector2i(5, 0), City.NO_OWNER, false)
	assert_false(Morale.has_unrest(_state, neutral))
	assert_eq(Morale.tax_percent(_state, neutral), 100)


# --- Tax (question D) ---


func test_low_morale_halves_the_tax_of_that_city() -> void:
	var town: City = _state.add_city(HOME + Vector2i(4, 0), ME, false)
	var gold: StringName = _state.rules.economy.tax_resource_id
	var full: int = Economy.income(_state, ME).get(gold, 0)
	assert_eq(full, 2, "one inhabitant each")
	town.morale = 29
	assert_eq(Morale.tax_percent(_state, town), 50)
	_state.buildings[HOME + Vector2i(5, 0)] = &"farm"
	var with_farm: int = Economy.income(_state, ME).get(gold, 0)
	town.morale = 30
	assert_gt(Economy.income(_state, ME).get(gold, 0), with_farm, "from 30 on the whole tax again")


# --- Saving ---


func test_morale_survives_saving_and_old_saves_load() -> void:
	_capital.morale = 42
	_capital.conquered_round = 3
	var data: Dictionary = JSON.parse_string(JSON.stringify(_capital.to_dict()))
	assert_true(City.is_valid_dict(data))
	var loaded: City = City.from_dict(data)
	assert_eq(loaded.morale, 42)
	assert_eq(loaded.conquered_round, 3)
	data.erase("morale")
	data.erase("conquered_round")
	assert_true(City.is_valid_dict(data), "saves from before morale")
	assert_eq(City.from_dict(data).morale, City.MORALE_UNSET)
	data["morale"] = -5
	assert_false(City.is_valid_dict(data))
