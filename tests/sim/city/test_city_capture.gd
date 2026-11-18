extends GutTest
## Taking cities (ADR 0018): a foreign city can only be entered by attacking it, an empty
## one is defended by its militia, and the winner on the city's tile owns the city.

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
const TOWN: Vector2i = Vector2i(1, 0)

var _state: GameState


func before_each() -> void:
	_state = BattleTestWorld.state()


func _army(owner: int, hex: Vector2i, types: Array = [&"infantry"]) -> Army:
	return BattleTestWorld.army(_state, owner, hex, types)


func _attack(army: Army, target: Vector2i = TOWN) -> AttackArmyCommand:
	return AttackArmyCommand.create(army.owner_id, army.id, target)


func _win(attacker: Army) -> Array[GameEvent]:
	var defender: Army = _state.find_army(_state.pending_battle.defender_army_id)
	var mine: Array[int] = []
	for unit: Unit in attacker.units:
		mine.append(unit.figures)
	var theirs: Array[int] = []
	theirs.resize(defender.units.size())
	theirs.fill(0)
	var command: BattleResolvedCommand = BattleResolvedCommand.create(attacker.owner_id, BattleOutcome.ATTACKER_WON, mine, theirs)
	assert_true(command.validate(_state))
	return command.apply(_state)


# --- Entering ---


func test_a_foreign_city_cannot_simply_be_walked_into() -> void:
	_state.add_city(TOWN, OTHER, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	assert_false(MoveArmyCommand.create(ME, mine.id, TOWN).validate(_state))
	assert_false(ArmyMovement.reachable(_state, mine).has(TOWN))
	assert_has(ArmyMovement.attackable(_state, mine), TOWN)


func test_a_neutral_city_is_foreign_too() -> void:
	_state.add_city(TOWN, City.NO_OWNER, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	assert_false(MoveArmyCommand.create(ME, mine.id, TOWN).validate(_state))
	assert_true(_attack(mine).validate(_state))


func test_armies_do_not_route_through_a_foreign_city() -> void:
	_state.add_city(TOWN, OTHER, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	var path: Array[Vector2i] = HexPathfinder.find_path(Vector2i.ZERO, Vector2i(2, 0), ArmyMovement.step_cost(_state, mine))
	assert_gt(path.size(), 3, "the straight way leads through the city")
	assert_does_not_have(path, TOWN)


func test_an_own_city_is_entered_like_any_tile() -> void:
	_state.add_city(TOWN, ME, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	assert_true(MoveArmyCommand.create(ME, mine.id, TOWN).validate(_state))
	assert_does_not_have(ArmyMovement.attackable(_state, mine), TOWN)


func test_a_city_on_unexplored_land_cannot_be_attacked() -> void:
	_state.explored.erase(ME)
	_state.add_city(TOWN, OTHER, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	FogOfWar.reveal_around(_state, ME, Vector2i.ZERO, 0)
	assert_false(_attack(mine).validate(_state))


func test_a_city_with_a_garrison_is_listed_once() -> void:
	_state.add_city(TOWN, OTHER, false)
	_army(OTHER, TOWN)
	var mine: Army = _army(ME, Vector2i.ZERO)
	assert_eq(ArmyMovement.attackable(_state, mine), [TOWN] as Array[Vector2i])


# --- Militia ---


func test_an_empty_city_is_defended_by_its_militia() -> void:
	var city: City = _state.add_city(TOWN, OTHER, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_attack(mine).apply(_state)
	var defender: Army = _state.find_army(_state.pending_battle.defender_army_id)
	assert_true(defender.is_militia)
	assert_eq(defender.owner_id, OTHER)
	assert_eq(defender.hex, TOWN)
	assert_eq(defender.units.size(), city.level * _state.rules.city.militia_units_per_level)
	assert_eq(defender.units[0].type_id, _state.rules.city.militia_unit_id)


func test_a_bigger_city_calls_up_more_militia() -> void:
	var city: City = _state.add_city(TOWN, City.NO_OWNER, false)
	city.level = 3
	assert_eq(CityMilitia.unit_type_ids(city, _state.rules.city).size(), 3 * _state.rules.city.militia_units_per_level)
	assert_eq(CityMilitia.figure_count(city, _state.rules), 3 * CityMilitia.figure_count(_state.add_city(Vector2i(-3, 0), ME, false), _state.rules))


func test_militia_is_weaker_than_infantry() -> void:
	var militia: UnitBattleProfile = _state.rules.units.find(_state.rules.city.militia_unit_id).battle
	var infantry: UnitBattleProfile = _state.rules.units.find(&"infantry").battle
	assert_lt(militia.figures * militia.hit_points_per_figure, infantry.figures * infantry.hit_points_per_figure)


func test_a_garrison_fights_instead_of_the_militia() -> void:
	_state.add_city(TOWN, OTHER, false)
	var garrison: Army = _army(OTHER, TOWN)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_attack(mine).apply(_state)
	assert_eq(_state.pending_battle.defender_army_id, garrison.id)
	assert_eq(_state.armies.size(), 2, "no militia was called up")


func test_the_militia_of_a_neutral_city_belongs_to_nobody() -> void:
	_state.add_city(TOWN, City.NO_OWNER, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_attack(mine).apply(_state)
	var defender: Army = _state.find_army(_state.pending_battle.defender_army_id)
	assert_eq(defender.owner_id, City.NO_OWNER)
	assert_true(_state.pending_battle.matches(_state))
	assert_true(_state.pending_battle.involves_human(_state), "the human attacks")


func test_a_computed_battle_against_militia_ends() -> void:
	_state.add_city(TOWN, City.NO_OWNER, false)
	var mine: Army = _army(ME, Vector2i.ZERO, [&"infantry", &"infantry"])
	_attack(mine).apply(_state)
	var result: BattleResolvedCommand = AutoResolve.resolve(_state)
	assert_true(result.validate(_state))
	result.apply(_state)
	assert_null(_state.pending_battle)
	assert_eq(_state.armies.filter(func(army: Army) -> bool: return army.is_militia).size(), 0)


# --- Result ---


func test_winning_takes_the_city() -> void:
	var city: City = _state.add_city(TOWN, OTHER, true)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_attack(mine).apply(_state)
	var events: Array[GameEvent] = _win(mine)
	assert_eq(city.owner_id, ME)
	assert_true(city.is_capital, "a capital stays a capital")
	assert_eq(mine.hex, TOWN)
	var captured: Array[GameEvent] = events.filter(func(event: GameEvent) -> bool: return event is CityCapturedEvent)
	assert_eq(captured.size(), 1)
	assert_eq((captured[0] as CityCapturedEvent).old_owner_id, OTHER)
	assert_eq((captured[0] as CityCapturedEvent).new_owner_id, ME)
	assert_eq((events[0] as BattleResolvedEvent).captured_city_id, city.id)
	assert_eq(_state.armies.size(), 1, "the militia is gone")


func test_beating_a_garrison_takes_the_city_too() -> void:
	var city: City = _state.add_city(TOWN, OTHER, false)
	_army(OTHER, TOWN)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_attack(mine).apply(_state)
	_win(mine)
	assert_eq(city.owner_id, ME)


func test_a_lost_attack_leaves_the_city_and_sends_the_militia_home() -> void:
	var city: City = _state.add_city(TOWN, OTHER, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_attack(mine).apply(_state)
	var militia: Army = _state.find_army(_state.pending_battle.defender_army_id)
	var command: BattleResolvedCommand = BattleResolvedCommand.create(
		ME, BattleOutcome.DEFENDER_WON, [0] as Array[int], [militia.units[0].figures - 2] as Array[int]
	)
	assert_true(command.validate(_state))
	command.apply(_state)
	assert_eq(city.owner_id, OTHER)
	assert_eq(_state.armies.size(), 0, "attacker destroyed, militia home")
	assert_null(_state.army_at(TOWN))


func test_after_a_retreat_the_militia_is_back_in_full() -> void:
	_state.add_city(TOWN, OTHER, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_attack(mine).apply(_state)
	var militia: Army = _state.find_army(_state.pending_battle.defender_army_id)
	var full: int = militia.units[0].figures
	BattleResolvedCommand.create(ME, BattleOutcome.ATTACKER_RETREATED, [5] as Array[int], [1] as Array[int]).apply(_state)
	assert_null(_state.army_at(TOWN))
	assert_eq(mine.hex, Vector2i.ZERO)
	mine.movement_left = mine.movement_points(_state.rules.units)
	_attack(mine).apply(_state)
	assert_eq(_state.find_army(_state.pending_battle.defender_army_id).units[0].figures, full)


func test_a_battle_in_the_open_takes_no_city() -> void:
	var city: City = _state.add_city(Vector2i(-3, 0), OTHER, false)
	_army(OTHER, TOWN)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_attack(mine).apply(_state)
	var events: Array[GameEvent] = _win(mine)
	assert_eq(city.owner_id, OTHER)
	assert_eq((events[0] as BattleResolvedEvent).captured_city_id, BattleResolvedEvent.NO_CITY)


func test_the_new_owner_sees_what_the_city_sees() -> void:
	_state.explored.erase(ME)
	_state.add_city(TOWN, OTHER, false)
	var mine: Army = _army(ME, Vector2i.ZERO, [&"artillery"])
	FogOfWar.reveal_visible(_state, ME)
	var far: Vector2i = Vector2i(3, 0)
	_attack(mine).apply(_state)
	_win(mine)
	assert_true(FogOfWar.visible_hexes(_state, ME).has(far))
	assert_true(FogOfWar.is_explored(_state, ME, far))


# --- Save ---


func test_an_open_battle_against_militia_survives_saving() -> void:
	_state.add_city(TOWN, City.NO_OWNER, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_attack(mine).apply(_state)
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var restored: GameState = GameState.from_dict(data)
	assert_true(restored.find_army(restored.pending_battle.defender_army_id).is_militia)
	assert_true(restored.pending_battle.matches(restored))


func test_a_militia_without_its_battle_is_rejected() -> void:
	_state.add_city(TOWN, City.NO_OWNER, false)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_attack(mine).apply(_state)
	for change: Callable in [
		func(d: Dictionary) -> void: d["pending_battle"] = null,
		func(d: Dictionary) -> void: d["cities"] = [],
		func(d: Dictionary) -> void: d["armies"][1]["owner_id"] = OTHER,
		func(d: Dictionary) -> void: d["armies"][0]["owner_id"] = City.NO_OWNER,
	]:
		var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
		change.call(data)
		assert_false(GameState.is_valid_dict(data))
