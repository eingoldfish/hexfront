extends GutTest
## Bots take their turns in slices; however the slices fall, the match is the same.

const SEED: int = 20261116
const RADIUS: int = 14
const HUMAN: int = 1


func _session() -> GameSession:
	return GameSession.start(SEED, [
		PlayerState.create(HUMAN, "Human", false),
		PlayerState.create(2, "Bot A", true),
		PlayerState.create(3, "Bot B", true),
	] as Array[PlayerState], RADIUS)


func _never() -> bool:
	return false


func _always() -> bool:
	return true


func test_nothing_to_do_on_the_humans_turn() -> void:
	var session: GameSession = _session()
	var runner: BotRunner = BotRunner.new(session)
	assert_false(runner.has_work())
	assert_eq(runner.run_slice(_never), 0)
	assert_eq(session.get_history().size(), 0)


func test_runs_all_bots_until_the_human_is_next() -> void:
	var session: GameSession = _session()
	var runner: BotRunner = BotRunner.new(session)
	session.submit(EndTurnCommand.create(HUMAN))
	assert_true(runner.has_work())
	var submitted: int = runner.run_slice(_never)
	assert_gte(submitted, 2, "every bot at least ends its turn")
	assert_false(runner.has_work())
	assert_eq(session.state.current_player().id, HUMAN)
	assert_eq(session.state.turn, 2)


func test_short_slices_give_the_same_match_as_one_long_slice() -> void:
	var at_once: GameSession = _session()
	at_once.submit(EndTurnCommand.create(HUMAN))
	var total: int = BotRunner.new(at_once).run_slice(_never)

	var sliced: GameSession = _session()
	var runner: BotRunner = BotRunner.new(sliced)
	sliced.submit(EndTurnCommand.create(HUMAN))
	var slices: int = 0
	while runner.has_work() and slices < 1000:
		assert_eq(runner.run_slice(_always), 1, "out of time: one order, then stop")
		slices += 1
	assert_eq(slices, total)
	assert_eq(sliced.state.to_dict(), at_once.state.to_dict())


func test_bots_that_never_finish_are_stopped() -> void:
	var session: GameSession = GameSession.start(SEED, [
		PlayerState.create(1, "Bot A", true), PlayerState.create(2, "Bot B", true),
	] as Array[PlayerState], RADIUS)
	var runner: BotRunner = BotRunner.new(session, 5)
	assert_eq(runner.run_slice(_never), 5)
	assert_push_error("does not finish its turn")
	assert_false(runner.has_work(), "stopped for good instead of looping forever")
	assert_eq(runner.run_slice(_never), 0)


# --- Battles (ADR 0012) ---


## Two bot armies next to each other and a human whose army is far away or next to them.
func _battle_session(human_is_neighbour: bool) -> GameSession:
	var state: GameState = BattleTestWorld.state()
	state.players = [
		PlayerState.create(HUMAN, "Human", false),
		PlayerState.create(2, "Bot A", true),
		PlayerState.create(3, "Bot B", true),
	] as Array[PlayerState]
	FogOfWar.reveal_all(state, 3)
	BattleTestWorld.army(state, 2, Vector2i.ZERO, [&"infantry", &"infantry"])
	if human_is_neighbour:
		BattleTestWorld.army(state, HUMAN, Vector2i(1, 0), [&"artillery"])
	else:
		BattleTestWorld.army(state, HUMAN, Vector2i(-4, 4), [&"artillery"])
		BattleTestWorld.army(state, 3, Vector2i(1, 0), [&"artillery"])
	var session: GameSession = GameSession.from_state(state)
	session.submit(EndTurnCommand.create(HUMAN))
	return session


func test_battle_between_bots_is_computed_by_the_runner() -> void:
	var session: GameSession = _battle_session(false)
	var runner: BotRunner = BotRunner.new(session)
	runner.run_slice(_never)
	assert_eq(session.state.current_player().id, HUMAN, "the bots finished their turns")
	assert_null(session.state.pending_battle)
	var types: Array[StringName] = []
	for command: Command in session.get_history():
		types.append(command.get_type())
	assert_true(types.has(AttackArmyCommand.TYPE), "a bot attacked")
	assert_true(types.has(BattleResolvedCommand.TYPE), "and the battle was computed")
	assert_eq(session.state.armies.size(), 2, "one of the two bot armies is gone")


func test_runner_waits_while_a_human_has_to_decide_about_a_battle() -> void:
	var session: GameSession = _battle_session(true)
	var runner: BotRunner = BotRunner.new(session)
	runner.run_slice(_never)
	assert_not_null(session.state.pending_battle, "the bot attacked the human")
	assert_false(runner.has_work(), "the battle is the human's to decide")
	assert_eq(runner.run_slice(_never), 0)
	assert_eq(session.state.current_player().id, 2, "still the attacking bot's turn")
	assert_true(session.submit(AutoResolve.resolve(session.state)), "the human lets it be computed")
	assert_true(runner.has_work())
	runner.run_slice(_never)
	assert_eq(session.state.current_player().id, HUMAN)
