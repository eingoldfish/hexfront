extends GutTest

## Tiny map keeps these tests fast; the map itself is tested in tests/sim/map/.
const MAP_RADIUS: int = 3

const SEED: int = 20261116

var _session: GameSession


func _players() -> Array[PlayerState]:
	return [
		PlayerState.create(1, "Player", false),
		PlayerState.create(2, "Bot A", true),
		PlayerState.create(3, "Bot B", true),
	] as Array[PlayerState]


## Ends `rounds` full turns for all players.
func _play_rounds(session: GameSession, rounds: int) -> void:
	for _round: int in rounds:
		for player: PlayerState in _players():
			assert_true(session.submit(EndTurnCommand.create(player.id)))


func before_each() -> void:
	_session = GameSession.start(SEED, _players(), MAP_RADIUS)


func test_valid_command_is_applied_recorded_and_announced() -> void:
	watch_signals(_session)
	assert_true(_session.submit(EndTurnCommand.create(1)))
	assert_eq(_session.state.current_player().id, 2)
	assert_eq(_session.get_history().size(), 1)
	assert_signal_emitted(_session, "command_applied")
	assert_signal_not_emitted(_session, "command_rejected")


func test_applied_command_is_announced_with_its_events() -> void:
	watch_signals(_session)
	var command: EndTurnCommand = EndTurnCommand.create(1)
	_session.submit(command)
	var parameters: Array = get_signal_parameters(_session, "command_applied")
	assert_same(parameters[0], command)
	var events: Array = parameters[1]
	assert_eq(events.size(), 1)
	assert_is(events[0], TurnStartedEvent)


func test_invalid_command_changes_nothing() -> void:
	watch_signals(_session)
	var before: Dictionary = _session.state.to_dict()
	assert_false(_session.submit(EndTurnCommand.create(2)))
	assert_eq(_session.state.to_dict(), before)
	assert_eq(_session.get_history().size(), 0)
	assert_signal_emitted(_session, "command_rejected")
	assert_signal_not_emitted(_session, "command_applied")


func test_null_command_is_rejected() -> void:
	assert_false(_session.submit(null))


func test_history_is_a_copy() -> void:
	_session.submit(EndTurnCommand.create(1))
	_session.get_history().clear()
	assert_eq(_session.get_history().size(), 1)


func test_initial_state_is_kept_after_play() -> void:
	var initial: Dictionary = _session.state.to_dict()
	_play_rounds(_session, 2)
	assert_eq(_session.get_initial_state(), initial)
	assert_ne(_session.state.to_dict(), initial)


func test_same_seed_and_commands_give_identical_state() -> void:
	var other: GameSession = GameSession.start(SEED, _players(), MAP_RADIUS)
	_play_rounds(_session, 5)
	_play_rounds(other, 5)
	assert_eq(_session.state.to_dict(), other.state.to_dict())


func test_replay_from_saved_log_reproduces_match() -> void:
	_play_rounds(_session, 4)
	_session.submit(EndTurnCommand.create(1))
	# Simulate a save file: start state and command log through JSON.
	var saved: String = JSON.stringify({
		"initial": _session.get_initial_state(),
		"commands": CommandCodec.to_dicts(_session.get_history()),
	})
	var loaded: Dictionary = JSON.parse_string(saved)
	var replayed: GameSession = GameSession.replay(
		loaded["initial"], CommandCodec.from_dicts(loaded["commands"])
	)
	assert_not_null(replayed)
	assert_eq(replayed.state.to_dict(), _session.state.to_dict())
	assert_eq(replayed.state.turn, GameState.FIRST_TURN + 4)


func test_replay_with_invalid_command_fails_loudly() -> void:
	var commands: Array[Command] = [EndTurnCommand.create(1), EndTurnCommand.create(1)]
	assert_null(GameSession.replay(_session.get_initial_state(), commands))
	assert_push_error("rejected")
