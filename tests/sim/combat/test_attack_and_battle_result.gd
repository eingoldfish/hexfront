extends GutTest
## Attacking on the world map and taking a battle's result back (ADR 0012).

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER

var _state: GameState


func before_each() -> void:
	_state = BattleTestWorld.state()


func _army(owner: int, hex: Vector2i, types: Array = [&"infantry"]) -> Army:
	return BattleTestWorld.army(_state, owner, hex, types)


func _resolve(outcome: StringName, attacker_left: Array, defender_left: Array) -> BattleResolvedCommand:
	var mine: Array[int] = []
	mine.assign(attacker_left)
	var theirs: Array[int] = []
	theirs.assign(defender_left)
	return BattleResolvedCommand.create(ME, outcome, mine, theirs)


# --- Attack ---


func test_attack_on_neighbour_opens_a_battle() -> void:
	var mine: Army = _army(ME, Vector2i.ZERO)
	var theirs: Army = _army(OTHER, Vector2i(1, 0))
	var command: AttackArmyCommand = AttackArmyCommand.create(ME, mine.id, Vector2i(1, 0))
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_not_null(_state.pending_battle)
	assert_eq(_state.pending_battle.attacker_army_id, mine.id)
	assert_eq(_state.pending_battle.defender_army_id, theirs.id)
	assert_eq(_state.pending_battle.hex, Vector2i(1, 0))
	assert_eq(_state.pending_battle.origin_hex, Vector2i.ZERO)
	assert_eq(mine.hex, Vector2i.ZERO, "the attacker does not enter the tile before winning")
	assert_eq(mine.movement_left, 0, "an attack uses up the turn")
	assert_eq(events.size(), 1)
	var started: BattleStartedEvent = events[0] as BattleStartedEvent
	assert_eq(started.attacker_owner_id, ME)
	assert_eq(started.defender_owner_id, OTHER)
	assert_eq(started.hex, Vector2i(1, 0))


func test_attack_from_two_tiles_walks_up_first() -> void:
	var mine: Army = _army(ME, Vector2i.ZERO)
	_army(OTHER, Vector2i(2, 0))
	var events: Array[GameEvent] = AttackArmyCommand.create(ME, mine.id, Vector2i(2, 0)).apply(_state)
	assert_eq(mine.hex, Vector2i(1, 0))
	assert_eq(_state.pending_battle.origin_hex, Vector2i(1, 0))
	assert_is(events[0], ArmyMovedEvent)
	assert_is(events[1], BattleStartedEvent)


func test_battles_are_numbered() -> void:
	var mine: Army = _army(ME, Vector2i.ZERO)
	_army(OTHER, Vector2i(1, 0))
	AttackArmyCommand.create(ME, mine.id, Vector2i(1, 0)).apply(_state)
	assert_eq(_state.pending_battle.number, 1)
	assert_eq(_state.next_battle_number, 2)


func test_only_visible_foreign_armies_in_reach_can_be_attacked() -> void:
	var mine: Army = _army(ME, Vector2i.ZERO)
	var own: Army = _army(ME, Vector2i(0, 1))
	_army(OTHER, Vector2i(1, 0))
	assert_false(AttackArmyCommand.create(ME, mine.id, own.hex).validate(_state), "own army")
	assert_false(AttackArmyCommand.create(ME, mine.id, Vector2i(-1, 0)).validate(_state), "empty tile")
	assert_false(AttackArmyCommand.create(OTHER, mine.id, Vector2i(1, 0)).validate(_state), "not their turn")
	assert_false(AttackArmyCommand.create(ME, 99, Vector2i(1, 0)).validate(_state), "no such army")
	assert_true(AttackArmyCommand.create(ME, mine.id, Vector2i(1, 0)).validate(_state))


func test_defender_on_a_tile_too_expensive_to_enter_is_out_of_reach() -> void:
	var mine: Army = _army(ME, Vector2i.ZERO)
	_state.map.set_relief(Vector2i(2, 0), &"hills")
	_state.map.set_forest(Vector2i(2, 0), true)
	_army(OTHER, Vector2i(2, 0))
	assert_true(FogOfWar.visible_hexes(_state, ME).has(Vector2i(2, 0)), "test setup: seen but too far")
	assert_null(ArmyMovement.plan_attack(_state, mine, Vector2i(2, 0)))


func test_unseen_army_cannot_be_attacked() -> void:
	for q: int in range(0, 4):
		_state.map.set_road(Vector2i(q, 0), true)
	var mine: Army = _army(ME, Vector2i.ZERO)
	_army(OTHER, Vector2i(3, 0))
	assert_false(FogOfWar.visible_hexes(_state, ME).has(Vector2i(3, 0)), "test setup: out of sight")
	assert_false(AttackArmyCommand.create(ME, mine.id, Vector2i(3, 0)).validate(_state), "no battle by accident")


func test_attackable_lists_exactly_the_legal_targets() -> void:
	var mine: Army = _army(ME, Vector2i.ZERO)
	_army(ME, Vector2i(0, 1))
	_army(OTHER, Vector2i(1, 0))
	_army(OTHER, Vector2i(-2, 0))
	_army(OTHER, Vector2i(4, -4))
	var targets: Array[Vector2i] = ArmyMovement.attackable(_state, mine)
	targets.sort()
	assert_eq(targets, [Vector2i(-2, 0), Vector2i(1, 0)] as Array[Vector2i])


func test_no_other_order_is_legal_while_a_battle_is_open() -> void:
	var mine: Army = _army(ME, Vector2i.ZERO)
	var second: Army = _army(ME, Vector2i(0, 2))
	_army(OTHER, Vector2i(1, 0))
	_army(OTHER, Vector2i(1, 2))
	AttackArmyCommand.create(ME, mine.id, Vector2i(1, 0)).apply(_state)
	assert_false(MoveArmyCommand.create(ME, second.id, Vector2i(0, 3)).validate(_state))
	assert_false(AttackArmyCommand.create(ME, second.id, Vector2i(1, 2)).validate(_state))
	assert_false(BuildRoadCommand.create(ME, second.id).validate(_state))
	assert_false(DebugMoveArmyCommand.create(ME, second.id, Vector2i(-3, 0)).validate(_state))
	assert_false(EndTurnCommand.create(ME).validate(_state))


# --- Result ---


func _open_battle(attacker_types: Array, defender_types: Array) -> void:
	var mine: Army = _army(ME, Vector2i.ZERO, attacker_types)
	_army(OTHER, Vector2i(1, 0), defender_types)
	AttackArmyCommand.create(ME, mine.id, Vector2i(1, 0)).apply(_state)


func test_attacker_wins_and_takes_the_tile() -> void:
	_open_battle([&"infantry", &"cavalry"], [&"infantry"])
	var attacker_id: int = _state.pending_battle.attacker_army_id
	var defender_id: int = _state.pending_battle.defender_army_id
	var command: BattleResolvedCommand = _resolve(BattleOutcome.ATTACKER_WON, [5, 0], [0])
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_null(_state.pending_battle)
	assert_null(_state.find_army(defender_id), "the beaten army leaves the map")
	var attacker: Army = _state.find_army(attacker_id)
	assert_eq(attacker.hex, Vector2i(1, 0), "the winner advances")
	assert_eq(attacker.units.size(), 1, "a troop without figures leaves the army")
	assert_eq(attacker.units[0].figures, 5)
	assert_eq(attacker.movement_left, 0)
	var resolved: BattleResolvedEvent = events[0] as BattleResolvedEvent
	assert_eq(resolved.outcome, BattleOutcome.ATTACKER_WON)
	assert_eq(resolved.attacker_figures_lost, 3 + 5)
	assert_eq(resolved.defender_figures_lost, 8)
	assert_is(events[1], ArmyDestroyedEvent)
	assert_eq((events[1] as ArmyDestroyedEvent).army_id, defender_id)
	assert_eq((events[2] as ArmyMovedEvent).route, [Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i])


func test_defender_wins_and_the_attacker_is_gone() -> void:
	_open_battle([&"infantry"], [&"infantry", &"artillery"])
	var attacker_id: int = _state.pending_battle.attacker_army_id
	var defender_id: int = _state.pending_battle.defender_army_id
	var command: BattleResolvedCommand = _resolve(BattleOutcome.DEFENDER_WON, [0], [2, 2])
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_null(_state.find_army(attacker_id))
	var defender: Army = _state.find_army(defender_id)
	assert_eq(defender.hex, Vector2i(1, 0))
	assert_eq(defender.units[0].figures, 2)
	assert_eq(events.size(), 2, "result and the destroyed attacker, nobody moves")


func test_retreat_leaves_both_armies_where_they_are() -> void:
	_open_battle([&"infantry"], [&"infantry"])
	var attacker_id: int = _state.pending_battle.attacker_army_id
	var command: BattleResolvedCommand = _resolve(BattleOutcome.ATTACKER_RETREATED, [3], [6])
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_eq(_state.armies.size(), 2)
	assert_eq(_state.find_army(attacker_id).hex, Vector2i.ZERO)
	assert_eq(_state.find_army(attacker_id).units[0].figures, 3)
	assert_eq(events.size(), 1)
	assert_true(EndTurnCommand.create(ME).validate(_state), "the turn goes on after the battle")


func test_result_without_a_battle_is_refused() -> void:
	assert_false(_resolve(BattleOutcome.ATTACKER_WON, [8], [0]).validate(_state))


func test_result_must_fit_the_armies_and_the_outcome() -> void:
	_open_battle([&"infantry", &"cavalry"], [&"infantry"])
	assert_false(_resolve(BattleOutcome.ATTACKER_WON, [8], [0]).validate(_state), "a troop is missing")
	assert_false(_resolve(BattleOutcome.ATTACKER_WON, [9, 5], [0]).validate(_state), "more figures than before")
	assert_false(_resolve(BattleOutcome.ATTACKER_WON, [8, 5], [1]).validate(_state), "a beaten defender has nobody left")
	assert_false(_resolve(BattleOutcome.DEFENDER_WON, [1, 0], [8]).validate(_state), "a beaten attacker has nobody left")
	assert_false(_resolve(BattleOutcome.ATTACKER_RETREATED, [0, 0], [8]).validate(_state), "nobody left to retreat")
	assert_false(_resolve(&"draw", [8, 5], [8]).validate(_state), "unknown outcome")
	var from_defender: BattleResolvedCommand = _resolve(BattleOutcome.ATTACKER_WON, [8, 5], [0])
	from_defender.player_id = OTHER
	assert_false(from_defender.validate(_state), "the result belongs to the attacker's turn")
	assert_true(_resolve(BattleOutcome.ATTACKER_WON, [8, 5], [0]).validate(_state))


# --- Saving and replaying ---


func test_both_commands_survive_the_codec() -> void:
	var attack: AttackArmyCommand = AttackArmyCommand.create(ME, 3, Vector2i(2, -1))
	var attack_copy: AttackArmyCommand = CommandCodec.from_dict(attack.to_dict()) as AttackArmyCommand
	assert_eq(attack_copy.to_dict(), attack.to_dict())
	var result: BattleResolvedCommand = _resolve(BattleOutcome.ATTACKER_RETREATED, [3, 0, 2], [6])
	var result_copy: BattleResolvedCommand = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(result.to_dict()))) as BattleResolvedCommand
	assert_eq(result_copy.outcome, BattleOutcome.ATTACKER_RETREATED)
	assert_eq(result_copy.attacker_figures, [3, 0, 2] as Array[int])
	assert_eq(result_copy.defender_figures, [6] as Array[int])


func test_malformed_battle_commands_are_refused() -> void:
	assert_null(CommandCodec.from_dict({"type": "attack_army", "player_id": 1, "army_id": 3}))
	assert_null(CommandCodec.from_dict({"type": "battle_resolved", "player_id": 1, "outcome": "attacker_won"}))
	assert_null(CommandCodec.from_dict(
		{"type": "battle_resolved", "player_id": 1, "outcome": "attacker_won", "attacker_figures": [-1], "defender_figures": []}
	))
	assert_push_error_count(3, "one refusal per malformed command")


func test_open_battle_is_saved_and_loaded() -> void:
	_open_battle([&"infantry"], [&"cavalry"])
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var loaded: GameState = GameState.from_dict(data)
	assert_not_null(loaded.pending_battle)
	assert_eq(loaded.pending_battle.to_dict(), _state.pending_battle.to_dict())
	assert_eq(loaded.next_battle_number, 2)
	assert_true(_resolve(BattleOutcome.ATTACKER_WON, [8], [0]).validate(loaded), "the battle can be finished after loading")


func test_saved_battle_must_fit_the_saved_armies() -> void:
	_open_battle([&"infantry"], [&"cavalry"])
	var missing: Dictionary = _state.to_dict()
	(missing["pending_battle"] as Dictionary)["defender_army_id"] = 99
	assert_false(GameState.is_valid_dict(missing), "defender does not exist")
	var apart: Dictionary = _state.to_dict()
	(apart["pending_battle"] as Dictionary)["hex"] = [3, 0]
	assert_false(GameState.is_valid_dict(apart), "defender stands elsewhere")
	var future: Dictionary = _state.to_dict()
	future["next_battle_number"] = 1
	assert_false(GameState.is_valid_dict(future), "the battle's number was never handed out")
	var no_key: Dictionary = _state.to_dict()
	no_key.erase("pending_battle")
	assert_false(GameState.is_valid_dict(no_key))


func test_a_match_with_a_battle_replays_to_the_same_state() -> void:
	var session: GameSession = GameSession.from_state(_state)
	var mine: Army = _army(ME, Vector2i.ZERO, [&"infantry", &"cavalry"])
	_army(OTHER, Vector2i(2, 0), [&"artillery"])
	session = GameSession.from_state(_state)
	assert_true(session.submit(AttackArmyCommand.create(ME, mine.id, Vector2i(2, 0))))
	assert_true(session.submit(AutoResolve.resolve(session.state)))
	assert_true(session.submit(EndTurnCommand.create(ME)))
	var replayed: GameSession = GameSession.replay(session.get_initial_state(), session.get_history())
	assert_not_null(replayed)
	assert_eq(replayed.state.to_dict(), session.state.to_dict())
