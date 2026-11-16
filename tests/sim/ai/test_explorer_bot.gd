extends GutTest

const BOT: int = 1
const OTHER: int = 2
const ROUNDS: int = 30


## A grassland map where the bot only knows the area around its army.
func _open_map_state() -> GameState:
	var state: GameState = GameState.new()
	state.players = [PlayerState.create(BOT, "Bot", true), PlayerState.create(OTHER, "Other", true)] as Array[PlayerState]
	state.map = HexMap.create(8, TerrainCatalog.load_default())
	for hex: Vector2i in state.map.all_hexes():
		state.map.set_climate(hex, &"grassland")
	state.add_army(BOT, Vector2i(-6, 0), [&"infantry"] as Array[StringName])
	FogOfWar.reveal_visible(state, BOT)
	return state


## Runs a bots-only match for `rounds` rounds; returns how many commands were refused.
func _play(session: GameSession, rounds: int) -> int:
	var bots: Dictionary[int, ExplorerBot] = {}
	for player: PlayerState in session.state.players:
		bots[player.id] = ExplorerBot.new(player.id)
	var rejected: int = 0
	var guard: int = 0
	while session.state.turn <= rounds and guard < 10000:
		guard += 1
		var command: Command = bots[session.state.current_player().id].next_command(session.state)
		if not session.submit(command):
			rejected += 1
	assert_lt(guard, 10000, "bots never ended their turns")
	return rejected


func _bot_session(seed_value: int) -> GameSession:
	return GameSession.start(seed_value, [
		PlayerState.create(1, "Bot A", true),
		PlayerState.create(2, "Bot B", true),
		PlayerState.create(3, "Bot C", true),
	] as Array[PlayerState], 14)


func test_bot_moves_its_army_towards_unexplored_land() -> void:
	var state: GameState = _open_map_state()
	var bot: ExplorerBot = ExplorerBot.new(BOT)
	var command: Command = bot.next_command(state)
	assert_true(command is MoveArmyCommand)
	assert_true(command.validate(state), "the bot only gives legal orders")
	var explored_before: int = state.explored[BOT].explored_count()
	command.apply(state)
	assert_gt(state.explored[BOT].explored_count(), explored_before)
	assert_true(bot.next_command(state) is EndTurnCommand, "one army, one move, then done")


func test_bot_ends_turn_when_nothing_is_left_to_explore() -> void:
	var state: GameState = _open_map_state()
	FogOfWar.reveal_all(state, BOT)
	assert_true(ExplorerBot.new(BOT).next_command(state) is EndTurnCommand)


func test_bot_waits_outside_its_turn() -> void:
	var state: GameState = _open_map_state()
	assert_null(ExplorerBot.new(OTHER).next_command(state))


func test_bot_does_not_plan_through_unexplored_land() -> void:
	var state: GameState = _open_map_state()
	var bot: ExplorerBot = ExplorerBot.new(BOT)
	var move: MoveArmyCommand = bot.next_command(state)
	assert_true(FogOfWar.is_explored(state, BOT, move.target))


func test_bots_explore_a_real_map_without_refused_orders() -> void:
	var session: GameSession = _bot_session(20261116)
	var explored_at_start: Dictionary[int, int] = {}
	for player_id: int in session.state.explored:
		explored_at_start[player_id] = session.state.explored[player_id].explored_count()
	assert_eq(_play(session, ROUNDS), 0, "no order may be refused")
	for player_id: int in session.state.explored:
		assert_gt(
			session.state.explored[player_id].explored_count(), explored_at_start[player_id] * 3,
			"bot %d explored too little" % player_id
		)


func test_bot_match_is_deterministic() -> void:
	var first: GameSession = _bot_session(77)
	var second: GameSession = _bot_session(77)
	_play(first, ROUNDS)
	_play(second, ROUNDS)
	assert_eq(first.state.to_dict(), second.state.to_dict())


func test_bot_match_replays_from_its_command_log() -> void:
	var session: GameSession = _bot_session(5)
	_play(session, 10)
	var replayed: GameSession = GameSession.replay(session.get_initial_state(), session.get_history())
	assert_not_null(replayed)
	assert_eq(replayed.state.to_dict(), session.state.to_dict())
