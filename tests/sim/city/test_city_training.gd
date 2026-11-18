extends GutTest
## Training troops in cities (ADR 0020).

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
const HOME: Vector2i = Vector2i.ZERO

var _state: GameState
var _city: City


func before_each() -> void:
	_state = BattleTestWorld.state()
	_city = _state.add_city(HOME, ME, true)
	_state.stockpile_of(ME).add({&"gold": 100, &"food": 100, &"wood": 100, &"iron": 100} as Dictionary[StringName, int])
	# These tests are about training, not research: every troop is open.
	BattleTestWorld.unlock_all_troops(_state, ME)


func _train(type_id: StringName, repeat: bool = false, player_id: int = ME) -> TrainUnitCommand:
	return TrainUnitCommand.create(player_id, _city.id, type_id, repeat)


func _type(type_id: StringName) -> UnitType:
	return _state.rules.units.find(type_id)


## Both players end their turn: it is ME's turn again, one round later.
func _next_round() -> Array[GameEvent]:
	EndTurnCommand.create(ME).apply(_state)
	return EndTurnCommand.create(OTHER).apply(_state)


# --- Data ---


func test_trainable_troops_have_a_price_and_a_time() -> void:
	var rules: GameRules = GameRules.load_default()
	var trainable: int = 0
	for type: UnitType in rules.units.unit_types:
		assert_true(rules.resources.is_amount_list(type.cost), String(type.id))
		if type.is_trainable:
			trainable += 1
			assert_false(type.cost.is_empty(), "%s is free" % type.id)
			assert_gte(type.training_turns, 1, String(type.id))
	assert_gte(trainable, 3)
	assert_false(rules.units.find(rules.city.militia_unit_id).is_trainable, "the militia is called up, not trained")


func test_troops_move_at_different_speeds() -> void:
	var units: UnitCatalog = UnitCatalog.load_default()
	assert_gt(units.find(&"cavalry").movement_points, units.find(&"infantry").movement_points)
	assert_lt(units.find(&"artillery").movement_points, units.find(&"infantry").movement_points)


func test_players_start_with_troops_they_can_train() -> void:
	var rules: GameRules = GameRules.load_default()
	for type_id: StringName in rules.army.starting_units:
		assert_true(rules.units.find(type_id).is_trainable, String(type_id))


func test_the_starting_stockpile_pays_for_a_first_troop() -> void:
	var rules: GameRules = GameRules.load_default()
	var start: Stockpile = Stockpile.create(rules.economy.starting_stockpile)
	assert_true(rules.units.unit_types.any(func(type: UnitType) -> bool: return type.is_trainable and start.can_pay(type.cost)))


# --- Ordering ---


func test_an_order_is_paid_at_once_and_takes_its_time() -> void:
	var gold: int = _state.stockpile_of(ME).amount(&"gold")
	var command: TrainUnitCommand = _train(&"cavalry")
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_eq(_city.training_unit_id, &"cavalry")
	assert_eq(_city.training_turns_left, _type(&"cavalry").training_turns)
	assert_eq(_state.stockpile_of(ME).amount(&"gold"), gold - _type(&"cavalry").cost[&"gold"])
	assert_true(events[0] is TrainingChangedEvent)
	assert_eq(_state.armies.size(), 0, "nothing stands there yet")


func test_what_stops_an_order() -> void:
	assert_false(_train(&"militia").validate(_state), "not a troop cities train")
	assert_false(_train(&"dragoons").validate(_state), "unknown troop")
	assert_false(_train(&"infantry", false, OTHER).validate(_state), "not their city, not their turn")
	assert_false(TrainUnitCommand.create(ME, 99, &"infantry").validate(_state), "unknown city")
	_train(&"infantry").apply(_state)
	assert_false(_train(&"cavalry").validate(_state), "one troop at a time")
	_city.clear_training()
	_state.stockpiles.erase(ME)
	assert_false(_train(&"infantry").validate(_state), "cannot pay")


func test_a_foreign_city_takes_no_orders() -> void:
	_city.owner_id = City.NO_OWNER
	assert_false(_train(&"infantry").validate(_state))


# --- Becoming ready ---


func test_a_simple_troop_stands_in_the_city_next_turn() -> void:
	_train(&"infantry").apply(_state)
	var events: Array[GameEvent] = _next_round()
	var army: Army = _state.army_at(HOME)
	assert_not_null(army)
	assert_eq(army.owner_id, ME)
	assert_eq(army.units.size(), 1)
	assert_eq(army.units[0].type_id, &"infantry")
	assert_eq(army.units[0].figures, _type(&"infantry").full_figures())
	assert_eq(army.movement_left, army.movement_points(_state.rules.units), "ready to move")
	assert_false(_city.is_training(), "done, and not set to repeat")
	assert_true(events.any(func(event: GameEvent) -> bool: return event is UnitTrainedEvent))


func test_a_costly_troop_takes_longer() -> void:
	var turns: int = _type(&"artillery").training_turns
	assert_gt(turns, 1)
	_train(&"artillery").apply(_state)
	for _i: int in turns - 1:
		_next_round()
		assert_null(_state.army_at(HOME))
	_next_round()
	assert_not_null(_state.army_at(HOME))


func test_training_moves_on_only_in_the_owners_turn() -> void:
	_train(&"infantry").apply(_state)
	EndTurnCommand.create(ME).apply(_state)
	assert_null(_state.army_at(HOME), "the other player's turn began, not mine")


func test_the_troop_joins_the_army_in_the_city() -> void:
	var garrison: Army = BattleTestWorld.army(_state, ME, HOME, [&"infantry"])
	_train(&"cavalry").apply(_state)
	for _i: int in _type(&"cavalry").training_turns:
		_next_round()
	assert_eq(_state.armies.size(), 1)
	assert_eq(garrison.units.size(), 2)
	assert_eq(garrison.units[1].type_id, &"cavalry")


func test_a_slower_troop_slows_the_army_at_once() -> void:
	var garrison: Army = BattleTestWorld.army(_state, ME, HOME, [&"cavalry"])
	_train(&"artillery").apply(_state)
	for _i: int in _type(&"artillery").training_turns:
		_next_round()
	assert_eq(garrison.movement_left, _type(&"artillery").movement_points)


func test_a_full_army_makes_the_troop_wait() -> void:
	var garrison: Army = BattleTestWorld.army(_state, ME, HOME, [&"infantry", &"infantry", &"infantry", &"infantry"])
	assert_eq(garrison.units.size(), _state.rules.army.max_units_per_army)
	_train(&"infantry").apply(_state)
	_next_round()
	assert_eq(garrison.units.size(), 4)
	assert_true(_city.is_training(), "the troop waits")
	assert_eq(_city.training_turns_left, 0)
	assert_false(_train(&"cavalry").validate(_state), "nothing new while it waits")
	MoveArmyCommand.create(ME, garrison.id, Vector2i(1, 0)).apply(_state)
	_next_round()
	assert_eq(_state.army_at(HOME).units.size(), 1, "room at last")
	assert_false(_city.is_training())


func test_the_new_army_explores_what_it_sees() -> void:
	_state.explored.erase(ME)
	FogOfWar.reveal_visible(_state, ME)
	_train(&"infantry").apply(_state)
	_next_round()
	assert_true(FogOfWar.is_explored(_state, ME, Vector2i(2, 0)))


# --- Repeating ---


func test_a_repeating_city_orders_again_and_pays_again() -> void:
	_train(&"infantry", true).apply(_state)
	var gold: int = _state.stockpile_of(ME).amount(&"gold")
	var income: int = Economy.income(_state, ME).get(&"gold", 0)
	_next_round()
	assert_eq(_state.army_at(HOME).units.size(), 1)
	assert_eq(_city.training_unit_id, &"infantry")
	assert_eq(_city.training_turns_left, _type(&"infantry").training_turns)
	assert_eq(_state.stockpile_of(ME).amount(&"gold"), gold + income - _type(&"infantry").cost[&"gold"])
	_next_round()
	assert_eq(_state.army_at(HOME).units.size(), 2)


func test_repeating_stops_when_the_money_runs_out() -> void:
	_state.stockpiles[ME] = Stockpile.create(_type(&"infantry").cost)
	_train(&"infantry", true).apply(_state)
	_next_round()
	assert_not_null(_state.army_at(HOME))
	assert_false(_city.is_training(), "nothing left to pay the next one")
	assert_false(_city.repeat_training)


func test_repeat_can_be_switched_while_training() -> void:
	assert_false(SetTrainingRepeatCommand.create(ME, _city.id, true).validate(_state), "nothing in training")
	_train(&"cavalry").apply(_state)
	var on: SetTrainingRepeatCommand = SetTrainingRepeatCommand.create(ME, _city.id, true)
	assert_true(on.validate(_state))
	on.apply(_state)
	assert_true(_city.repeat_training)
	assert_false(on.validate(_state), "already on")
	SetTrainingRepeatCommand.create(ME, _city.id, false).apply(_state)
	assert_false(_city.repeat_training)
	assert_false(SetTrainingRepeatCommand.create(OTHER, _city.id, true).validate(_state))


# --- Cancelling and losing ---


func test_cancelling_gives_the_price_back() -> void:
	var before: Dictionary = _state.stockpile_of(ME).to_dict()
	assert_false(CancelTrainingCommand.create(ME, _city.id).validate(_state), "nothing to cancel")
	_train(&"artillery", true).apply(_state)
	var cancel: CancelTrainingCommand = CancelTrainingCommand.create(ME, _city.id)
	assert_true(cancel.validate(_state))
	cancel.apply(_state)
	assert_false(_city.is_training())
	assert_false(_city.repeat_training)
	assert_eq(_state.stockpile_of(ME).to_dict(), before)
	assert_false(CancelTrainingCommand.create(OTHER, _city.id).validate(_state))


func test_a_conquered_city_loses_its_training() -> void:
	_city.owner_id = OTHER
	_city.training_unit_id = &"cavalry"
	_city.training_turns_left = 2
	_city.repeat_training = true
	var mine: Army = BattleTestWorld.army(_state, ME, Vector2i(1, 0), [&"infantry", &"infantry"])
	AttackArmyCommand.create(ME, mine.id, HOME).apply(_state)
	var militia: Army = _state.find_army(_state.pending_battle.defender_army_id)
	var zeros: Array[int] = []
	zeros.resize(militia.units.size())
	zeros.fill(0)
	BattleResolvedCommand.create(ME, BattleOutcome.ATTACKER_WON, [8, 8] as Array[int], zeros).apply(_state)
	assert_eq(_city.owner_id, ME)
	assert_false(_city.is_training())


# --- Save and codec ---


func test_training_survives_saving() -> void:
	_train(&"artillery", true).apply(_state)
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var restored: City = GameState.from_dict(data).find_city(_city.id)
	assert_eq(restored.training_unit_id, &"artillery")
	assert_eq(restored.training_turns_left, _type(&"artillery").training_turns)
	assert_true(restored.repeat_training)


func test_saves_with_impossible_training_are_rejected() -> void:
	_train(&"infantry").apply(_state)
	for change: Callable in [
		func(d: Dictionary) -> void: d["cities"][0]["training_unit_id"] = "dragoons",
		func(d: Dictionary) -> void: d["cities"][0]["training_unit_id"] = "militia",
		func(d: Dictionary) -> void: d["cities"][0]["training_unit_id"] = "",
		func(d: Dictionary) -> void: d["cities"][0]["owner_id"] = -1,
		func(d: Dictionary) -> void: d["cities"][0]["training_turns_left"] = -1,
		func(d: Dictionary) -> void: d["cities"][0].erase("repeat_training"),
	]:
		var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
		change.call(data)
		assert_false(GameState.is_valid_dict(data))


func test_the_training_commands_survive_the_codec() -> void:
	var order: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(_train(&"cavalry", true).to_dict())))
	assert_true(order is TrainUnitCommand)
	assert_true((order as TrainUnitCommand).repeat)
	assert_true(order.validate(_state))
	order.apply(_state)
	var repeat: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(SetTrainingRepeatCommand.create(ME, _city.id, false).to_dict())))
	assert_true(repeat is SetTrainingRepeatCommand)
	assert_true(repeat.validate(_state))
	var cancel: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(CancelTrainingCommand.create(ME, _city.id).to_dict())))
	assert_true(cancel is CancelTrainingCommand)
	assert_true(cancel.validate(_state))
