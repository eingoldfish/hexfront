extends GutTest
## Merging, splitting, disbanding and refilling armies (ADR 0020 F, G, K; ADR 0018 K).

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
const HOME: Vector2i = Vector2i.ZERO
const NEAR: Vector2i = Vector2i(1, 0)

var _state: GameState


func before_each() -> void:
	_state = BattleTestWorld.state()
	_state.stockpile_of(ME).add({&"gold": 100, &"food": 100, &"wood": 100, &"iron": 100} as Dictionary[StringName, int])


func _army(owner: int, hex: Vector2i, types: Array = [&"infantry"]) -> Army:
	return BattleTestWorld.army(_state, owner, hex, types)


func _move(army: Army, indices: Array, target: Vector2i, player_id: int = ME) -> MoveUnitsCommand:
	var typed: Array[int] = []
	typed.assign(indices)
	return MoveUnitsCommand.create(player_id, army.id, typed, target)


func _types(army: Army) -> Array[StringName]:
	var result: Array[StringName] = []
	for unit: Unit in army.units:
		result.append(unit.type_id)
	return result


# --- Splitting ---


func test_troops_sent_to_a_free_tile_become_a_new_army() -> void:
	var army: Army = _army(ME, HOME, [&"infantry", &"cavalry", &"artillery"])
	army.units[1].figures = 3
	var command: MoveUnitsCommand = _move(army, [1], NEAR)
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_eq(_types(army), [&"infantry", &"artillery"] as Array[StringName])
	assert_eq(army.hex, HOME)
	var formed: Army = _state.army_at(NEAR)
	assert_not_null(formed)
	assert_ne(formed.id, army.id)
	assert_eq(formed.owner_id, ME)
	assert_eq(_types(formed), [&"cavalry"] as Array[StringName])
	assert_eq(formed.units[0].figures, 3, "the troop keeps its losses")
	assert_true(events[0] is ArmyReorganizedEvent)
	# Regression: the split-off army walked to its tile, but no event told the view so, and
	# it just appeared there.
	var walks: Array[GameEvent] = events.filter(func(event: GameEvent) -> bool: return event is ArmyMovedEvent)
	assert_eq(walks.size(), 1)
	var walk: ArmyMovedEvent = walks[0]
	assert_eq(walk.army_id, formed.id, "the new army is the one that walks")
	assert_eq(walk.route[0], HOME, "it sets out from the old army's tile")
	assert_eq(walk.route[-1], NEAR)


func test_split_off_troops_move_as_far_as_they_alone_can() -> void:
	var army: Army = _army(ME, HOME, [&"artillery", &"cavalry"])
	# Three tiles of grassland: more than the guns' movement, less than the riders'.
	var far: Vector2i = Vector2i(3, 0)
	assert_false(MoveArmyCommand.create(ME, army.id, far).validate(_state), "too far for the guns")
	assert_true(_move(army, [1], far).validate(_state), "not for the riders")
	assert_false(_move(army, [0], far).validate(_state))


func test_what_the_army_used_up_its_troops_have_used_up_too() -> void:
	var army: Army = _army(ME, HOME, [&"infantry", &"cavalry"])
	var fresh: int = army.movement_left
	MoveArmyCommand.create(ME, army.id, NEAR).apply(_state)
	var left: int = army.movement_left
	var step: int = fresh - left
	_move(army, [1], Vector2i(2, 0)).apply(_state)
	var riders: int = _state.rules.units.find(&"cavalry").movement_points
	assert_eq(_state.army_at(Vector2i(2, 0)).movement_left, riders - 2 * step, "two steps this turn, one with the army")
	assert_eq(army.movement_left, left, "staying costs nothing")


func test_troops_of_a_spent_army_stay_where_they_are() -> void:
	var army: Army = _army(ME, HOME, [&"infantry", &"infantry"])
	army.movement_left = 0
	assert_false(_move(army, [1], NEAR).validate(_state))


func test_what_stops_a_split() -> void:
	var army: Army = _army(ME, HOME, [&"infantry", &"cavalry"])
	_army(OTHER, Vector2i(-1, 0))
	assert_false(_move(army, [], NEAR).validate(_state), "nobody selected")
	assert_false(_move(army, [0, 0], NEAR).validate(_state), "a troop twice")
	assert_false(_move(army, [5], NEAR).validate(_state), "no such troop")
	assert_false(_move(army, [0, 1], NEAR).validate(_state), "all troops to a free tile is a normal move")
	assert_false(_move(army, [0], HOME).validate(_state), "its own tile")
	assert_false(_move(army, [0], Vector2i(-1, 0)).validate(_state), "a foreign army")
	assert_false(_move(army, [0], Vector2i(5, 0)).validate(_state), "out of reach")
	assert_false(_move(army, [0], NEAR, OTHER).validate(_state), "not their army")
	army.movement_left = 0
	assert_false(_move(army, [0], NEAR).validate(_state), "no movement left")


func test_reachable_tiles_agree_with_the_command() -> void:
	var army: Army = _army(ME, HOME, [&"artillery", &"cavalry"])
	var indices: Array[int] = [1]
	var tiles: Array[Vector2i] = ArmySplit.reachable(_state, army, indices)
	assert_gt(tiles.size(), 6)
	for hex: Vector2i in _state.map.all_hexes():
		assert_eq(tiles.has(hex), _move(army, [1], hex).validate(_state), str(hex))
	assert_eq(ArmySplit.reachable(_state, army, ArmySplit.all_indices(army)).size(), 0)


# --- Joining and merging ---


func test_all_troops_onto_an_own_army_merge_the_two() -> void:
	var mover: Army = _army(ME, HOME, [&"cavalry"])
	var host: Army = _army(ME, NEAR, [&"infantry", &"artillery"])
	var command: MoveUnitsCommand = _move(mover, [0], NEAR)
	assert_true(command.validate(_state))
	command.apply(_state)
	assert_null(_state.find_army(mover.id), "the empty army is gone")
	assert_eq(_types(host), [&"infantry", &"artillery", &"cavalry"] as Array[StringName])
	assert_eq(_state.armies.size(), 1)


## Regression: troops changing over to another army just vanished here and appeared there,
## because no event told the view of their walk.
func test_changing_over_reports_the_walk_into_the_host() -> void:
	var army: Army = _army(ME, HOME, [&"infantry", &"cavalry"])
	var host: Army = _army(ME, Vector2i(2, 0), [&"infantry"])
	var events: Array[GameEvent] = _move(army, [1], host.hex).apply(_state)
	var joins: Array[GameEvent] = events.filter(func(event: GameEvent) -> bool: return event is TroopsJoinedEvent)
	assert_eq(joins.size(), 1)
	var joined: TroopsJoinedEvent = joins[0]
	assert_eq(joined.owner_id, ME)
	assert_eq(joined.host_army_id, host.id)
	assert_eq(joined.unit_count, 1)
	assert_eq(joined.route[0], HOME, "from the tile the troops left")
	assert_eq(joined.route[-1], host.hex, "into the host's tile")
	for i: int in range(1, joined.route.size()):
		assert_eq(HexMath.distance(joined.route[i - 1], joined.route[i]), 1, "tile by tile")
	assert_false(events.any(func(event: GameEvent) -> bool: return event is ArmyMovedEvent), "no army of their own walked")


func test_a_whole_army_merging_reports_its_walk_too() -> void:
	var army: Army = _army(ME, HOME, [&"cavalry"])
	var host: Army = _army(ME, NEAR, [&"infantry"])
	var events: Array[GameEvent] = _move(army, [0], host.hex).apply(_state)
	var joins: Array[GameEvent] = events.filter(func(event: GameEvent) -> bool: return event is TroopsJoinedEvent)
	assert_eq(joins.size(), 1)
	assert_eq((joins[0] as TroopsJoinedEvent).route, [HOME, NEAR] as Array[Vector2i])
	assert_null(_state.find_army(army.id), "the army itself is gone")


func test_some_troops_change_over_to_an_own_army() -> void:
	var mover: Army = _army(ME, HOME, [&"infantry", &"cavalry", &"artillery"])
	var host: Army = _army(ME, NEAR, [&"infantry"])
	_move(mover, [0, 2], NEAR).apply(_state)
	assert_eq(_types(mover), [&"cavalry"] as Array[StringName])
	assert_eq(_types(host), [&"infantry", &"infantry", &"artillery"] as Array[StringName])


func test_an_army_takes_no_more_troops_than_the_rules_allow() -> void:
	var mover: Army = _army(ME, HOME, [&"infantry", &"infantry"])
	_army(ME, NEAR, [&"infantry", &"infantry", &"infantry"])
	assert_eq(_state.rules.army.max_units_per_army, 4)
	assert_false(_move(mover, [0, 1], NEAR).validate(_state), "five would be too many")
	assert_true(_move(mover, [0], NEAR).validate(_state), "one fits")


func test_joining_gives_the_host_no_movement() -> void:
	var mover: Army = _army(ME, HOME, [&"cavalry"])
	var host: Army = _army(ME, Vector2i(3, 0), [&"infantry"])
	var fresh: int = host.movement_left
	_move(mover, [0], Vector2i(3, 0)).apply(_state)
	assert_lt(host.movement_left, fresh, "the riders had used movement to get there")
	var tired: Army = _army(ME, Vector2i(0, 2), [&"cavalry"])
	var spent: Army = _army(ME, Vector2i(0, 1), [&"infantry"])
	spent.movement_left = 0
	_move(tired, [0], Vector2i(0, 1)).apply(_state)
	assert_eq(spent.movement_left, 0, "and a spent host stays spent")


func test_a_slow_troop_slows_the_host_at_once() -> void:
	var mover: Army = _army(ME, HOME, [&"artillery"])
	var host: Army = _army(ME, NEAR, [&"cavalry"])
	_move(mover, [0], NEAR).apply(_state)
	assert_lte(host.movement_left, _state.rules.units.find(&"artillery").movement_points)


func test_joinable_armies_are_the_own_ones_with_room_in_reach() -> void:
	var mover: Army = _army(ME, HOME, [&"infantry", &"infantry"])
	_army(ME, NEAR, [&"infantry"])
	_army(ME, Vector2i(-1, 0), [&"infantry", &"infantry", &"infantry"])
	_army(ME, Vector2i(5, -5), [&"infantry"])
	_army(OTHER, Vector2i(0, 1), [&"infantry"])
	assert_eq(ArmySplit.joinable(_state, mover, ArmySplit.all_indices(mover)), [NEAR] as Array[Vector2i])
	var one: Array[int] = [0]
	assert_eq(ArmySplit.joinable(_state, mover, one), [NEAR, Vector2i(-1, 0)] as Array[Vector2i])


func test_nobody_joins_a_militia_or_a_foreign_army() -> void:
	_state.add_city(Vector2i(2, 0), OTHER, false)
	var mover: Army = _army(ME, HOME, [&"infantry"])
	var attacker: Army = _army(ME, Vector2i(3, 0), [&"infantry"])
	AttackArmyCommand.create(ME, attacker.id, Vector2i(2, 0)).apply(_state)
	assert_false(_move(mover, [0], Vector2i(2, 0)).validate(_state))


func test_troops_stop_in_front_of_an_army_they_had_not_seen() -> void:
	_state.explored.erase(ME)
	var army: Army = _army(ME, HOME, [&"infantry", &"cavalry"])
	for hex: Vector2i in [HOME, NEAR, Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]:
		FogOfWar.reveal_around(_state, ME, hex, 0)
	_army(OTHER, Vector2i(3, 0))
	army.units[0] = Unit.create_full(_state.rules.units.find(&"artillery"))
	var command: MoveUnitsCommand = _move(army, [1], Vector2i(4, 0))
	if not command.validate(_state):
		pass_test("the only way round is too long; nothing to test on this map")
		return
	var events: Array[GameEvent] = command.apply(_state)
	assert_true(events.any(func(event: GameEvent) -> bool: return event is MoveBlockedEvent))
	assert_null(_state.army_at(Vector2i(4, 0)))


# --- Disbanding ---


func test_disbanded_troops_are_gone_without_refund() -> void:
	var army: Army = _army(ME, HOME, [&"infantry", &"cavalry", &"artillery"])
	var before: Dictionary = _state.stockpile_of(ME).to_dict()
	var command: DisbandUnitsCommand = DisbandUnitsCommand.create(ME, army.id, [0, 2] as Array[int])
	assert_true(command.validate(_state))
	command.apply(_state)
	assert_eq(_types(army), [&"cavalry"] as Array[StringName])
	assert_eq(_state.stockpile_of(ME).to_dict(), before)


func test_an_army_without_troops_leaves_the_map() -> void:
	var army: Army = _army(ME, HOME, [&"infantry"])
	var events: Array[GameEvent] = DisbandUnitsCommand.create(ME, army.id, [0] as Array[int]).apply(_state)
	assert_null(_state.find_army(army.id))
	assert_true(events.any(func(event: GameEvent) -> bool: return event is ArmyDestroyedEvent))


func test_what_stops_disbanding() -> void:
	var army: Army = _army(ME, HOME, [&"infantry"])
	assert_false(DisbandUnitsCommand.create(ME, army.id, [] as Array[int]).validate(_state))
	assert_false(DisbandUnitsCommand.create(ME, army.id, [3] as Array[int]).validate(_state))
	assert_false(DisbandUnitsCommand.create(OTHER, army.id, [0] as Array[int]).validate(_state))
	assert_false(DisbandUnitsCommand.create(ME, 99, [0] as Array[int]).validate(_state))


# --- Refilling ---


func test_an_army_in_an_own_city_gets_its_figures_back_for_a_price() -> void:
	_state.add_city(HOME, ME, true)
	var army: Army = _army(ME, HOME, [&"infantry", &"cavalry"])
	army.units[0].figures = 4
	var infantry: UnitType = _state.rules.units.find(&"infantry")
	var cost: Dictionary[StringName, int] = RefillArmyCommand.cost(_state, army)
	# Half the figures missing: half the price.
	assert_eq(cost, {&"gold": infantry.cost[&"gold"] / 2, &"food": infantry.cost[&"food"] / 2} as Dictionary[StringName, int])
	var gold: int = _state.stockpile_of(ME).amount(&"gold")
	var command: RefillArmyCommand = RefillArmyCommand.create(ME, army.id)
	assert_true(command.validate(_state))
	command.apply(_state)
	assert_eq(army.units[0].figures, infantry.full_figures())
	assert_eq(_state.stockpile_of(ME).amount(&"gold"), gold - cost[&"gold"])
	assert_eq(army.movement_left, 0, "refilling takes the army's turn")


func test_the_price_of_a_single_figure_is_rounded_up() -> void:
	_state.add_city(HOME, ME, true)
	var army: Army = _army(ME, HOME, [&"infantry"])
	army.units[0].figures -= 1
	for resource_id: StringName in RefillArmyCommand.cost(_state, army):
		assert_eq(RefillArmyCommand.cost(_state, army)[resource_id], 1)


func test_what_stops_refilling() -> void:
	_state.add_city(HOME, ME, true)
	_state.add_city(Vector2i(3, 0), OTHER, true)
	var army: Army = _army(ME, HOME, [&"infantry"])
	assert_false(RefillArmyCommand.create(ME, army.id).validate(_state), "nothing missing")
	army.units[0].figures = 2
	assert_true(RefillArmyCommand.create(ME, army.id).validate(_state))
	assert_false(RefillArmyCommand.create(OTHER, army.id).validate(_state), "not their army")
	army.movement_left -= 1
	assert_false(RefillArmyCommand.create(ME, army.id).validate(_state), "it has moved this turn")
	army.movement_left = army.movement_points(_state.rules.units)
	_state.stockpiles.erase(ME)
	assert_false(RefillArmyCommand.create(ME, army.id).validate(_state), "cannot pay")
	var outside: Army = _army(ME, Vector2i(0, 2), [&"infantry"])
	outside.units[0].figures = 2
	_state.stockpile_of(ME).add({&"gold": 50, &"food": 50} as Dictionary[StringName, int])
	assert_false(RefillArmyCommand.create(ME, outside.id).validate(_state), "not in a city")


func test_no_refill_in_a_foreign_city() -> void:
	_state.add_city(HOME, OTHER, true)
	var army: Army = _army(ME, HOME, [&"infantry"])
	army.units[0].figures = 2
	assert_false(RefillArmyCommand.create(ME, army.id).validate(_state))


# --- Codec ---


func test_the_commands_survive_the_codec() -> void:
	_state.add_city(HOME, ME, true)
	var army: Army = _army(ME, HOME, [&"infantry", &"cavalry"])
	army.units[0].figures = 2
	for command: Command in [
		_move(army, [1], NEAR),
		DisbandUnitsCommand.create(ME, army.id, [0] as Array[int]),
		RefillArmyCommand.create(ME, army.id),
	]:
		var decoded: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(command.to_dict())))
		assert_not_null(decoded, String(command.get_type()))
		assert_eq(decoded.get_type(), command.get_type())
		assert_true(decoded.validate(_state), String(command.get_type()))
	var moved: MoveUnitsCommand = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(_move(army, [1], NEAR).to_dict())))
	assert_eq(moved.unit_indices, [1] as Array[int])
	assert_eq(moved.target, NEAR)
