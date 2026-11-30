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
	var bots: Dictionary[int, StrategyBot] = {}
	for player: PlayerState in session.state.players:
		bots[player.id] = StrategyBot.new(player.id)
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
	var bot: StrategyBot = StrategyBot.new(BOT)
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
	assert_true(StrategyBot.new(BOT).next_command(state) is EndTurnCommand)


func test_bot_waits_outside_its_turn() -> void:
	var state: GameState = _open_map_state()
	assert_null(StrategyBot.new(OTHER).next_command(state))


func test_bot_does_not_plan_through_unexplored_land() -> void:
	var state: GameState = _open_map_state()
	var bot: StrategyBot = StrategyBot.new(BOT)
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
	var command: Command = StrategyBot.new(BOT).next_command(state)
	assert_is(command, AttackArmyCommand)
	assert_eq((command as AttackArmyCommand).target, Vector2i(1, 0))
	assert_true(command.validate(state), "the bot only gives legal orders")


func test_bot_leaves_a_bigger_army_alone() -> void:
	var state: GameState = _state_with_neighbour([&"infantry"], [&"infantry", &"infantry"])
	var command: Command = StrategyBot.new(BOT).next_command(state)
	assert_false(command is AttackArmyCommand)


func test_bot_picks_the_weakest_of_several_targets() -> void:
	var state: GameState = _state_with_neighbour([&"infantry", &"infantry"], [&"infantry", &"infantry"])
	BattleTestWorld.army(state, OTHER, Vector2i(-1, 0), [&"artillery"])
	var command: AttackArmyCommand = StrategyBot.new(BOT).next_command(state) as AttackArmyCommand
	assert_eq(command.target, Vector2i(-1, 0))


func test_bot_does_not_attack_what_it_cannot_see() -> void:
	var state: GameState = BattleTestWorld.state()
	state.players = [PlayerState.create(BOT, "Bot", true), PlayerState.create(OTHER, "Other", true)] as Array[PlayerState]
	BattleTestWorld.army(state, BOT, Vector2i.ZERO, [&"infantry"])
	BattleTestWorld.army(state, OTHER, Vector2i(4, 0), [&"artillery"])
	assert_false(StrategyBot.new(BOT).next_command(state) is AttackArmyCommand)


func test_each_army_attacks_at_most_once_per_turn() -> void:
	var state: GameState = _state_with_neighbour([&"infantry", &"infantry"], [&"artillery"])
	var bot: StrategyBot = StrategyBot.new(BOT)
	var first: Command = bot.next_command(state)
	assert_is(first, AttackArmyCommand)
	first.apply(state)
	BattleResolvedCommand.create(BOT, BattleOutcome.ATTACKER_RETREATED, [8, 8] as Array[int], [1] as Array[int]).apply(state)
	assert_is(bot.next_command(state), EndTurnCommand, "the army has had its order this turn")


func test_bot_takes_a_weak_city_within_reach() -> void:
	var state: GameState = _open_map_state()
	state.add_city(Vector2i(-5, 0), OTHER, false)
	var command: Command = StrategyBot.new(BOT).next_command(state)
	assert_true(command is AttackArmyCommand)
	assert_eq((command as AttackArmyCommand).target, Vector2i(-5, 0))
	assert_true(command.validate(state))


func test_bot_leaves_a_city_alone_whose_militia_outnumbers_it() -> void:
	var state: GameState = _open_map_state()
	var city: City = state.add_city(Vector2i(-5, 0), City.NO_OWNER, false)
	city.level = 3
	assert_false(StrategyBot.new(BOT).next_command(state) is AttackArmyCommand)


func test_bot_judges_a_city_by_the_garrison_it_sees() -> void:
	var state: GameState = _open_map_state()
	state.add_city(Vector2i(-5, 0), OTHER, false)
	state.add_army(OTHER, Vector2i(-5, 0), [&"infantry", &"infantry"] as Array[StringName])
	assert_false(StrategyBot.new(BOT).next_command(state) is AttackArmyCommand)


func test_bots_conquer_cities_on_a_real_map() -> void:
	var session: GameSession = GameSession.start(77, [
		PlayerState.create(1, "Bot A", true), PlayerState.create(2, "Bot B", true), PlayerState.create(3, "Bot C", true),
	] as Array[PlayerState], 14)
	var neutral_before: int = session.state.cities_of(City.NO_OWNER).size()
	assert_eq(_play(session, ROUNDS), 0)
	assert_lt(session.state.cities_of(City.NO_OWNER).size(), neutral_before, "somebody took a neutral city")
	assert_eq(session.state.armies.filter(func(army: Army) -> bool: return army.is_militia).size(), 0)


## Everything the bot orders in its turn, applied one after the other as the game does; the
## closing EndTurnCommand is not applied, so the state stays in the bot's turn.
func _orders_of_turn(state: GameState, bot: StrategyBot = null) -> Array[Command]:
	var orders: Array[Command] = []
	var thinker: StrategyBot = bot if bot != null else StrategyBot.new(BOT)
	for _guard: int in 200:
		var command: Command = thinker.next_command(state)
		if command == null or command is EndTurnCommand:
			return orders
		assert_true(command.validate(state), "the bot gave an illegal order: %s" % command.get_type())
		command.apply(state)
		orders.append(command)
		if state.pending_battle != null:
			AutoResolve.resolve(state).apply(state)
	fail_test("the bot never ended its turn")
	return orders


func _count(orders: Array[Command], script: Script) -> int:
	return orders.filter(func(command: Command) -> bool: return is_instance_of(command, script)).size()


func test_bot_keeps_an_idle_city_training() -> void:
	var state: GameState = _open_map_state()
	var city: City = state.add_city(Vector2i(-6, 0), BOT, true)
	state.stockpile_of(BOT).add({&"gold": 4, &"food": 4} as Dictionary[StringName, int])
	var orders: Array[Command] = _orders_of_turn(state)
	assert_eq(_count(orders, TrainUnitCommand), 1, "one order per city")
	assert_true(city.is_training())


func test_bot_without_resources_orders_nothing() -> void:
	var state: GameState = _open_map_state()
	state.add_city(Vector2i(-6, 0), BOT, true)
	assert_false(StrategyBot.new(BOT).next_command(state) is TrainUnitCommand)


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
	var command: Command = StrategyBot.new(BOT).next_command(state)
	assert_true(command is StartResearchCommand)
	assert_true(command.validate(state))
	command.apply(state)
	assert_false(StrategyBot.new(BOT).next_command(state) is StartResearchCommand, "one technology at a time")


func test_bot_without_gold_researches_nothing() -> void:
	var state: GameState = _open_map_state()
	state.add_city(Vector2i(-6, 0), BOT, true)
	assert_false(StrategyBot.new(BOT).next_command(state) is StartResearchCommand)


func test_bot_orders_nothing_once_the_match_is_over() -> void:
	var state: GameState = _open_map_state()
	state.is_over = true
	assert_null(StrategyBot.new(BOT).next_command(state))


# --- The bot of Phase 3 (ADR 0024) ---


func _home_state(resources: Dictionary[StringName, int] = {}) -> GameState:
	var state: GameState = _open_map_state()
	state.add_city(Vector2i(-6, 0), BOT, true)
	FogOfWar.reveal_around(state, BOT, Vector2i(-6, 0), 3)
	state.stockpile_of(BOT).add(resources)
	return state


func test_bot_rules_cover_every_difficulty_and_point_to_things_that_exist() -> void:
	var rules: GameRules = GameRules.load_default()
	for difficulty: StringName in Difficulty.all():
		assert_eq(rules.bots.level(difficulty).id, difficulty)
	assert_lt(rules.bots.level(Difficulty.EASY).income_percent, rules.bots.level(Difficulty.NORMAL).income_percent)
	assert_gt(rules.bots.level(Difficulty.HARD).income_percent, rules.bots.level(Difficulty.NORMAL).income_percent)
	assert_gt(rules.bots.level(Difficulty.EASY).attack_win_percent, rules.bots.level(Difficulty.NORMAL).attack_win_percent)
	assert_lt(rules.bots.level(Difficulty.HARD).attack_win_percent, rules.bots.level(Difficulty.NORMAL).attack_win_percent)
	assert_eq(rules.bots.level(Difficulty.NORMAL).income_percent, 100, "normal bots play by the players' rules")
	assert_between(rules.bots.profiles.size(), 2, 3)
	for profile: BotProfile in rules.bots.profiles:
		for spend_id: StringName in profile.spend_order:
			assert_has(StrategyBot.DEFAULT_SPEND_ORDER, spend_id, String(profile.id))
		for improvement_id: StringName in profile.improvement_order:
			assert_not_null(rules.city.find_improvement(improvement_id), "%s: %s" % [profile.id, improvement_id])
		assert_eq(StrategyBot.spend_order(profile).size(), StrategyBot.DEFAULT_SPEND_ORDER.size(), "nothing is left out")


func test_a_bots_bent_follows_from_the_seed_and_stays() -> void:
	var state: GameState = _open_map_state()
	state.rng = GameRng.new(12345)
	var first: BotProfile = state.rules.bots.profile_of(state, BOT)
	state.rng.next_u32()
	assert_same(state.rules.bots.profile_of(state, BOT), first, "the same after the match went on")
	var restored: GameState = GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_eq(restored.rules.bots.profile_of(restored, BOT).id, first.id, "and after loading")
	var seen: Dictionary[StringName, bool] = {}
	for seed_value: int in 40:
		state.rng = GameRng.new(seed_value)
		seen[state.rules.bots.profile_of(state, BOT).id] = true
	assert_eq(seen.size(), state.rules.bots.profiles.size(), "every bent turns up")


func test_bots_are_paid_by_the_difficulty_and_humans_are_not() -> void:
	var state: GameState = _home_state()
	state.players[1].is_bot = false
	state.add_city(Vector2i(6, 0), OTHER, true)
	for hex: Vector2i in [Vector2i(-5, 0), Vector2i(-6, 1), Vector2i(-5, -1)]:
		state.buildings[hex] = &"farm"
	var earned: Dictionary[StringName, int] = Economy.income(state, BOT)
	assert_eq(earned[&"food"], 6)
	assert_eq(Economy.paid_income(state, BOT), earned, "normal")
	state.difficulty = Difficulty.HARD
	assert_eq(Economy.paid_income(state, BOT)[&"food"], 7, "125 % of 6, rounded down")
	assert_eq(Economy.paid_income(state, OTHER), Economy.income(state, OTHER), "the human gets what the rules say")
	state.difficulty = Difficulty.EASY
	assert_eq(Economy.paid_income(state, BOT)[&"food"], 4, "75 % of 6, rounded down")
	var food: int = state.stockpile_of(BOT).amount(&"food")
	Economy.collect(state, BOT)
	assert_eq(state.stockpile_of(BOT).amount(&"food"), food + 4)


func test_an_easy_bot_is_never_paid_nothing_for_something() -> void:
	var state: GameState = _home_state()
	state.difficulty = Difficulty.EASY
	assert_eq(Economy.income(state, BOT)[&"gold"], 1)
	assert_eq(Economy.paid_income(state, BOT)[&"gold"], 1)


func test_weighing_a_battle_changes_nothing() -> void:
	var state: GameState = _open_map_state()
	var mine: Army = state.armies_of(BOT)[0]
	var theirs: Army = state.add_army(OTHER, Vector2i(-5, 0), [&"infantry"] as Array[StringName])
	var before: String = JSON.stringify(state.to_dict())
	var percent: int = AutoResolve.estimate_win_percent(state, mine, theirs, mine.hex, theirs.hex, 8)
	assert_between(percent, 0, 100)
	assert_eq(JSON.stringify(state.to_dict()), before, "no figure lost, no random number drawn")
	assert_eq(AutoResolve.estimate_win_percent(state, mine, theirs, mine.hex, theirs.hex, 8), percent, "and the same answer again")


func test_a_trial_battle_knows_who_is_stronger() -> void:
	var state: GameState = _open_map_state()
	var weak: Army = state.armies_of(BOT)[0]
	var strong: Army = state.add_army(OTHER, Vector2i(-5, 0), [&"infantry", &"infantry", &"infantry"] as Array[StringName])
	assert_eq(AutoResolve.estimate_win_percent(state, weak, strong, weak.hex, strong.hex, 8), 0)
	assert_eq(AutoResolve.estimate_win_percent(state, strong, weak, strong.hex, weak.hex, 8), 100)


func test_the_harder_the_bots_the_bolder_they_attack() -> void:
	var needed: Dictionary[StringName, int] = {}
	for difficulty: StringName in Difficulty.all():
		var state: GameState = _open_map_state()
		state.difficulty = difficulty
		needed[difficulty] = StrategyBot.win_percent_needed(state, null)
	assert_gt(needed[Difficulty.EASY], needed[Difficulty.NORMAL])
	assert_gt(needed[Difficulty.NORMAL], needed[Difficulty.HARD])
	var bold: BotProfile = BotProfile.new()
	bold.attack_win_percent_offset = -10
	var state: GameState = _open_map_state()
	assert_eq(StrategyBot.win_percent_needed(state, bold), needed[Difficulty.NORMAL] - 10)


func test_an_even_fight_is_taken_by_hard_bots_and_left_by_easy_ones() -> void:
	var attacked: Dictionary[StringName, bool] = {}
	for difficulty: StringName in Difficulty.all():
		var state: GameState = _open_map_state()
		state.difficulty = difficulty
		# Two troops against the militia of a level 2 city behind its wall bonus: the
		# attacker wins some of the trials, not all.
		state.armies_of(BOT)[0].units.append(Unit.create_full(state.rules.units.find(&"infantry")))
		var city: City = state.add_city(Vector2i(-5, 0), OTHER, false)
		city.level = 2
		var mine: Army = state.armies_of(BOT)[0]
		var percent: int = AutoResolve.estimate_win_percent(
			state, mine, CityMilitia.as_army(city, state.rules), mine.hex, city.hex, state.rules.bots.trial_battles)
		attacked[difficulty] = _count(_orders_of_turn(state), AttackArmyCommand) > 0
		var needed: int = StrategyBot.win_percent_needed(state, state.rules.bots.profile_of(state, BOT))
		assert_eq(attacked[difficulty], percent >= needed, "%s: wins %d %%, needs %d %%" % [difficulty, percent, needed])


func test_bot_builds_what_it_earns_least_of() -> void:
	var state: GameState = _home_state({&"wood": 2} as Dictionary[StringName, int])
	var orders: Array[Command] = _orders_of_turn(state)
	assert_eq(_count(orders, BuildOnTileCommand), 1, "two wood pay for one field")
	assert_eq((orders.filter(func(c: Command) -> bool: return c is BuildOnTileCommand)[0] as BuildOnTileCommand).building_id, &"farm")
	assert_eq(state.buildings.size(), 1)


func test_bot_builds_a_smithy_beside_its_mines() -> void:
	var state: GameState = _home_state()
	var mine: Vector2i = Vector2i(-5, 0)
	state.map.set_relief(mine, &"hills")
	state.buildings[mine] = &"mine"
	state.research_of(BOT).researched.append(&"smithing")
	var smithy: BuildingType = state.rules.buildings.find(&"smithy")
	state.stockpile_of(BOT).add(smithy.cost)
	var orders: Array[Command] = _orders_of_turn(state)
	var built: Array[Command] = orders.filter(func(c: Command) -> bool: return c is BuildOnTileCommand and (c as BuildOnTileCommand).building_id == &"smithy")
	assert_eq(built.size(), 1)
	assert_eq(HexMath.distance((built[0] as BuildOnTileCommand).hex, mine), 1, "beside the mine, where it helps")


func test_bot_builds_no_helper_where_it_helps_nothing() -> void:
	var state: GameState = _home_state()
	state.research_of(BOT).researched.append(&"milling")
	state.stockpile_of(BOT).add(state.rules.buildings.find(&"windmill").cost)
	var orders: Array[Command] = _orders_of_turn(state)
	assert_false(orders.any(func(c: Command) -> bool: return c is BuildOnTileCommand and (c as BuildOnTileCommand).building_id == &"windmill"))


func test_bot_upgrades_buildings_it_has_researched_more_for() -> void:
	# Enough for everything, whatever the bot's bent spends on first.
	var state: GameState = _home_state({&"wood": 100, &"gold": 100} as Dictionary[StringName, int])
	state.buildings[Vector2i(-5, 0)] = &"farm"
	state.research_of(BOT).researched.append(&"crop_rotation")
	var orders: Array[Command] = _orders_of_turn(state)
	assert_gte(_count(orders, UpgradeBuildingCommand), 1)
	assert_eq(state.building_level(Vector2i(-5, 0)), 2)


func test_bot_raises_a_grown_city_and_takes_the_improvement_of_its_bent() -> void:
	# Enough for everything, whatever the bot's bent spends on first.
	var state: GameState = _home_state({&"wood": 100, &"gold": 100} as Dictionary[StringName, int])
	var city: City = state.cities_of(BOT)[0]
	for hex: Vector2i in [Vector2i(-5, 0), Vector2i(-6, 1)]:
		state.buildings[hex] = &"farm"
	var orders: Array[Command] = _orders_of_turn(state)
	assert_gte(_count(orders, UpgradeCityCommand), 1)
	assert_eq(_count(orders, ChooseImprovementCommand), _count(orders, UpgradeCityCommand), "every upgrade gets its choice")
	assert_gte(city.level, 2)
	assert_eq(city.open_choices, 0)
	var profile: BotProfile = state.rules.bots.profile_of(state, BOT)
	assert_eq(city.improvements[0], profile.improvement_order[0])


func test_bot_stops_training_when_it_has_its_troops() -> void:
	var state: GameState = _home_state({&"gold": 500, &"food": 500} as Dictionary[StringName, int])
	var cap: int = state.rules.bots.troops_per_city
	var army: Army = state.armies_of(BOT)[0]
	while army.units.size() < cap:
		army.units.append(Unit.create_full(state.rules.units.find(&"infantry")))
	assert_eq(_count(_orders_of_turn(state), TrainUnitCommand), 0)
	army.units.pop_back()
	assert_eq(_count(_orders_of_turn(state, StrategyBot.new(BOT)), TrainUnitCommand), 1)


func test_small_armies_gather_into_bigger_ones() -> void:
	var state: GameState = _open_map_state()
	var small: Army = state.armies_of(BOT)[0]
	var big: Army = state.add_army(BOT, Vector2i(-5, 0), [&"infantry", &"infantry"] as Array[StringName])
	var orders: Array[Command] = _orders_of_turn(state)
	assert_eq(_count(orders, MoveUnitsCommand), 1)
	assert_null(state.find_army(small.id))
	assert_eq(big.units.size(), 3)


func test_two_equal_armies_do_not_swap_back_and_forth() -> void:
	var state: GameState = _open_map_state()
	state.add_army(BOT, Vector2i(-5, 0), [&"infantry"] as Array[StringName])
	assert_eq(_count(_orders_of_turn(state), MoveUnitsCommand), 1, "the younger joins the older, once")
	assert_eq(state.armies_of(BOT).size(), 1)


func test_an_army_stays_in_its_city_while_an_enemy_is_near() -> void:
	var state: GameState = _home_state()
	var garrison: Army = state.armies_of(BOT)[0]
	state.add_army(OTHER, Vector2i(-4, 0), [&"infantry", &"infantry", &"infantry", &"infantry"] as Array[StringName])
	_orders_of_turn(state)
	assert_eq(garrison.hex, Vector2i(-6, 0), "too strong to attack, too close to leave")


func test_bot_marches_on_a_city_it_expects_to_take() -> void:
	var state: GameState = _open_map_state()
	state.armies_of(BOT)[0].units.append(Unit.create_full(state.rules.units.find(&"infantry")))
	var army: Army = state.armies_of(BOT)[0]
	var town: City = state.add_city(Vector2i(2, 0), OTHER, false)
	for q: int in range(-6, 3):
		FogOfWar.reveal_around(state, BOT, Vector2i(q, 0), 1)
	var before: int = HexMath.distance(army.hex, town.hex)
	var orders: Array[Command] = _orders_of_turn(state)
	assert_eq(_count(orders, MoveArmyCommand), 1)
	assert_lt(HexMath.distance(army.hex, town.hex), before, "closer to the city")
	assert_ne(army.hex, town.hex, "but a city is entered by attacking, not by walking")


func test_bot_refills_a_battered_army_in_its_city() -> void:
	var state: GameState = _home_state({&"gold": 20, &"food": 20} as Dictionary[StringName, int])
	var army: Army = state.armies_of(BOT)[0]
	army.units[0].figures = 2
	var orders: Array[Command] = _orders_of_turn(state)
	assert_eq(_count(orders, RefillArmyCommand), 1)
	assert_eq(army.units[0].figures, state.rules.units.find(army.units[0].type_id).full_figures())


func test_bots_play_whole_matches_without_a_refused_order() -> void:
	# The acceptance test of the roadmap in small: bots play matches to the end or to the
	# round limit, on every difficulty, and the game never refuses what they order. On dry
	# land, since the bot does not sail yet: on continents it may never meet the others.
	var decided: int = 0
	for seed_value: int in 3:
		var session: GameSession = GameSession.start(500 + seed_value, [
			PlayerState.create(1, "Bot A", true), PlayerState.create(2, "Bot B", true), PlayerState.create(3, "Bot C", true),
		] as Array[PlayerState], 14, null, GameMode.CLASSIC, Difficulty.all()[seed_value], &"dry_land")
		assert_eq(_play(session, 60), 0, "seed %d" % (500 + seed_value))
		var state: GameState = session.state
		assert_eq(state.armies.filter(func(army: Army) -> bool: return army.is_militia).size(), 0)
		assert_gt(state.buildings.size(), 0, "the bots built")
		assert_true(state.players.any(func(player: PlayerState) -> bool: return not state.research_of(player.id).researched.is_empty()), "and researched")
		if state.is_over:
			decided += 1
			assert_ne(state.winner_id, Victory.NO_WINNER)
	assert_gt(decided, 0, "at least one match was won within 60 rounds")
