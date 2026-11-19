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
	# A match can be decided before the rounds are up; then nobody orders anything any more.
	while session.state.turn <= rounds and not session.state.is_over and guard < 10000:
		guard += 1
		# Battles among bots are computed at once, as the bot runner does it in the game.
		var command: Command
		if session.state.pending_battle != null:
			command = AutoResolve.resolve(session.state)
		else:
			command = bots[session.state.current_player().id].next_command(session.state)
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


# --- Attacking (ADR 0012) ---


## The bot's army at the centre of a fully known grassland map, a foreign army next to it.
func _state_with_neighbour(own_types: Array, their_types: Array) -> GameState:
	var state: GameState = BattleTestWorld.state()
	state.players = [PlayerState.create(BOT, "Bot", true), PlayerState.create(OTHER, "Other", true)] as Array[PlayerState]
	BattleTestWorld.army(state, BOT, Vector2i.ZERO, own_types)
	BattleTestWorld.army(state, OTHER, Vector2i(1, 0), their_types)
	return state


func test_bot_attacks_an_army_it_is_not_outnumbered_by() -> void:
	var state: GameState = _state_with_neighbour([&"infantry"], [&"infantry"])
	var command: Command = ExplorerBot.new(BOT).next_command(state)
	assert_is(command, AttackArmyCommand)
	assert_eq((command as AttackArmyCommand).target, Vector2i(1, 0))
	assert_true(command.validate(state), "the bot only gives legal orders")


func test_bot_leaves_a_bigger_army_alone() -> void:
	var state: GameState = _state_with_neighbour([&"infantry"], [&"infantry", &"infantry"])
	var command: Command = ExplorerBot.new(BOT).next_command(state)
	assert_false(command is AttackArmyCommand)


func test_bot_picks_the_weakest_of_several_targets() -> void:
	var state: GameState = _state_with_neighbour([&"infantry", &"infantry"], [&"infantry", &"infantry"])
	BattleTestWorld.army(state, OTHER, Vector2i(-1, 0), [&"artillery"])
	var command: AttackArmyCommand = ExplorerBot.new(BOT).next_command(state) as AttackArmyCommand
	assert_eq(command.target, Vector2i(-1, 0))


func test_bot_does_not_attack_what_it_cannot_see() -> void:
	var state: GameState = BattleTestWorld.state()
	state.players = [PlayerState.create(BOT, "Bot", true), PlayerState.create(OTHER, "Other", true)] as Array[PlayerState]
	BattleTestWorld.army(state, BOT, Vector2i.ZERO, [&"infantry"])
	BattleTestWorld.army(state, OTHER, Vector2i(4, 0), [&"artillery"])
	assert_false(ExplorerBot.new(BOT).next_command(state) is AttackArmyCommand)


func test_each_army_attacks_at_most_once_per_turn() -> void:
	var state: GameState = _state_with_neighbour([&"infantry", &"infantry"], [&"artillery"])
	var bot: ExplorerBot = ExplorerBot.new(BOT)
	var first: Command = bot.next_command(state)
	assert_is(first, AttackArmyCommand)
	first.apply(state)
	BattleResolvedCommand.create(BOT, BattleOutcome.ATTACKER_RETREATED, [8, 8] as Array[int], [1] as Array[int]).apply(state)
	assert_is(bot.next_command(state), EndTurnCommand, "the army has had its order this turn")


func test_bot_takes_a_weak_city_within_reach() -> void:
	var state: GameState = _open_map_state()
	state.add_city(Vector2i(-5, 0), OTHER, false)
	var command: Command = ExplorerBot.new(BOT).next_command(state)
	assert_true(command is AttackArmyCommand)
	assert_eq((command as AttackArmyCommand).target, Vector2i(-5, 0))
	assert_true(command.validate(state))


func test_bot_leaves_a_city_alone_whose_militia_outnumbers_it() -> void:
	var state: GameState = _open_map_state()
	var city: City = state.add_city(Vector2i(-5, 0), City.NO_OWNER, false)
	city.level = 3
	assert_false(ExplorerBot.new(BOT).next_command(state) is AttackArmyCommand)


func test_bot_judges_a_city_by_the_garrison_it_sees() -> void:
	var state: GameState = _open_map_state()
	state.add_city(Vector2i(-5, 0), OTHER, false)
	state.add_army(OTHER, Vector2i(-5, 0), [&"infantry", &"infantry"] as Array[StringName])
	assert_false(ExplorerBot.new(BOT).next_command(state) is AttackArmyCommand)


func test_bots_conquer_cities_on_a_real_map() -> void:
	var session: GameSession = GameSession.start(77, [
		PlayerState.create(1, "Bot A", true), PlayerState.create(2, "Bot B", true), PlayerState.create(3, "Bot C", true),
	] as Array[PlayerState], 14)
	var neutral_before: int = session.state.cities_of(City.NO_OWNER).size()
	assert_eq(_play(session, ROUNDS), 0)
	assert_lt(session.state.cities_of(City.NO_OWNER).size(), neutral_before, "somebody took a neutral city")
	assert_eq(session.state.armies.filter(func(army: Army) -> bool: return army.is_militia).size(), 0)


func test_bot_keeps_an_idle_city_training() -> void:
	var state: GameState = _open_map_state()
	var city: City = state.add_city(Vector2i(-6, 0), BOT, true)
	state.stockpile_of(BOT).add(state.rules.economy.starting_stockpile)
	var command: Command = ExplorerBot.new(BOT).next_command(state)
	assert_true(command is TrainUnitCommand)
	assert_true(command.validate(state))
	assert_true((command as TrainUnitCommand).repeat)
	command.apply(state)
	assert_true(city.is_training())
	assert_false(ExplorerBot.new(BOT).next_command(state) is TrainUnitCommand, "one order per city")


func test_bot_without_resources_orders_nothing() -> void:
	var state: GameState = _open_map_state()
	state.add_city(Vector2i(-6, 0), BOT, true)
	assert_false(ExplorerBot.new(BOT).next_command(state) is TrainUnitCommand)


func test_bots_raise_troops_on_a_real_map() -> void:
	var session: GameSession = GameSession.start(78, [
		PlayerState.create(1, "Bot A", true), PlayerState.create(2, "Bot B", true),
	] as Array[PlayerState], 14)
	var units_before: int = 0
	for army: Army in session.state.armies:
		units_before += army.units.size()
	assert_eq(_play(session, 8), 0)
	var trained: bool = session.get_history().any(func(command: Command) -> bool: return command is TrainUnitCommand)
	assert_true(trained)


func test_bot_researches_with_what_training_leaves() -> void:
	var state: GameState = _open_map_state()
	var city: City = state.add_city(Vector2i(-6, 0), BOT, true)
	city.training_unit_id = &"infantry"
	city.training_turns_left = 1
	state.stockpile_of(BOT).add({&"gold": 50} as Dictionary[StringName, int])
	var command: Command = ExplorerBot.new(BOT).next_command(state)
	assert_true(command is StartResearchCommand)
	assert_true(command.validate(state))
	command.apply(state)
	assert_false(ExplorerBot.new(BOT).next_command(state) is StartResearchCommand, "one technology at a time")


func test_bot_without_gold_researches_nothing() -> void:
	var state: GameState = _open_map_state()
	state.add_city(Vector2i(-6, 0), BOT, true)
	assert_false(ExplorerBot.new(BOT).next_command(state) is StartResearchCommand)


func test_bot_orders_nothing_once_the_match_is_over() -> void:
	var state: GameState = _open_map_state()
	state.is_over = true
	assert_null(ExplorerBot.new(BOT).next_command(state))
