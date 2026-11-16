extends GutTest

## Tiny map keeps these tests fast; the map itself is tested in tests/sim/map/.
const MAP_RADIUS: int = 3

var _state: GameState


func before_each() -> void:
	_state = GameState.new_game(1, [
		PlayerState.create(1, "Player", false),
		PlayerState.create(2, "Bot", true),
	] as Array[PlayerState], MAP_RADIUS)


func test_only_current_player_may_end_turn() -> void:
	assert_true(EndTurnCommand.create(1).validate(_state))
	assert_false(EndTurnCommand.create(2).validate(_state))
	assert_false(EndTurnCommand.create(99).validate(_state))


func test_invalid_without_players() -> void:
	var empty: GameState = GameState.new_game(1, [] as Array[PlayerState], MAP_RADIUS)
	assert_false(EndTurnCommand.create(1).validate(empty))


func test_validate_does_not_change_state() -> void:
	var before: Dictionary = _state.to_dict()
	EndTurnCommand.create(1).validate(_state)
	EndTurnCommand.create(2).validate(_state)
	assert_eq(_state.to_dict(), before)


func test_passes_to_next_player_within_turn() -> void:
	EndTurnCommand.create(1).apply(_state)
	assert_eq(_state.current_player().id, 2)
	assert_eq(_state.turn, GameState.FIRST_TURN)


func test_last_player_starts_new_turn() -> void:
	EndTurnCommand.create(1).apply(_state)
	EndTurnCommand.create(2).apply(_state)
	assert_eq(_state.current_player().id, 1)
	assert_eq(_state.turn, GameState.FIRST_TURN + 1)


func test_serialises_type_and_player() -> void:
	assert_eq(EndTurnCommand.create(2).to_dict(), {"type": "end_turn", "player_id": 2})
