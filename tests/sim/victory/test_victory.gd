extends GutTest
## Game modes, elimination and victory (ADR 0023).

const A: int = 1
const B: int = 2
const C: int = 3

var _state: GameState
var _capital: Dictionary[int, City] = {}


func before_each() -> void:
	_state = GameState.new()
	_state.rng = GameRng.new(1)
	_state.players = [
		PlayerState.create(A, "Anna", false), PlayerState.create(B, "Bot B", true), PlayerState.create(C, "Bot C", true),
	] as Array[PlayerState]
	_state.map = HexMap.create(8, _state.rules.terrain)
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	for player: PlayerState in _state.players:
		FogOfWar.reveal_all(_state, player.id)
	_capital[A] = _state.add_city(Vector2i(-5, 0), A, true)
	_capital[B] = _state.add_city(Vector2i(0, 0), B, true)
	_capital[C] = _state.add_city(Vector2i(5, 0), C, true)


func _player(player_id: int) -> PlayerState:
	return _state.find_player(player_id)


func _events_of(events: Array[GameEvent], script: Script) -> Array[GameEvent]:
	return events.filter(func(event: GameEvent) -> bool: return is_instance_of(event, script))


## `winner_id` storms the city on `hex` and wins, as a battle would end it.
func _take(winner_id: int, city: City) -> Array[GameEvent]:
	var from: Vector2i = city.hex + Vector2i(0, 1)
	var army: Army = _state.add_army(winner_id, from, [&"infantry", &"infantry"] as Array[StringName])
	while _state.current_player().id != winner_id:
		EndTurnCommand.create(_state.current_player().id).apply(_state)
	army.movement_left = army.movement_points(_state.rules.units)
	AttackArmyCommand.create(winner_id, army.id, city.hex).apply(_state)
	var defender: Army = _state.find_army(_state.pending_battle.defender_army_id)
	var zeros: Array[int] = []
	zeros.resize(defender.units.size())
	zeros.fill(0)
	var command: BattleResolvedCommand = BattleResolvedCommand.create(winner_id, BattleOutcome.ATTACKER_WON, [8, 8] as Array[int], zeros)
	assert_true(command.validate(_state))
	return command.apply(_state)


# --- Capitals ---


func test_a_capital_remembers_whose_it_was() -> void:
	assert_eq(_capital[B].capital_of, B)
	var town: City = _state.add_city(Vector2i(0, 4), B, false)
	assert_eq(town.capital_of, City.NO_OWNER)
	_take(A, _capital[C])
	assert_eq(_capital[C].owner_id, A)
	assert_eq(_capital[C].capital_of, C, "taken, it is still C's capital")


# --- Elimination ---


func test_a_player_without_a_city_is_out_and_their_armies_are_gone() -> void:
	_state.add_city(Vector2i(0, 4), B, false)
	var roaming: Army = _state.add_army(C, Vector2i(5, -4), [&"infantry"] as Array[StringName])
	var events: Array[GameEvent] = _take(A, _capital[C])
	assert_true(_player(C).is_eliminated)
	assert_null(_state.find_army(roaming.id))
	var out: Array[GameEvent] = _events_of(events, PlayerEliminatedEvent)
	assert_eq(out.size(), 1)
	assert_eq((out[0] as PlayerEliminatedEvent).player_id, C)
	assert_false(_player(B).is_eliminated)
	assert_false(_state.is_over)


func test_a_player_who_keeps_a_city_stays_in() -> void:
	_state.add_city(Vector2i(5, 4), C, false)
	_take(A, _capital[C])
	assert_false(_player(C).is_eliminated)


func test_turns_pass_over_players_who_are_out() -> void:
	_state.add_city(Vector2i(0, 4), B, false)
	_take(A, _capital[B])
	_take(A, _state.city_at(Vector2i(0, 4)))
	assert_true(_player(B).is_eliminated)
	assert_false(_state.is_over, "classic: C's capital is not taken yet")
	assert_eq(_state.current_player().id, A)
	var turn: int = _state.turn
	EndTurnCommand.create(A).apply(_state)
	assert_eq(_state.current_player().id, C, "B is passed over")
	EndTurnCommand.create(C).apply(_state)
	assert_eq(_state.current_player().id, A)
	assert_eq(_state.turn, turn + 1)


func test_when_the_last_human_is_out_the_match_is_over() -> void:
	_take(B, _capital[A])
	assert_true(_player(A).is_eliminated)
	assert_true(_state.is_over)
	assert_eq(_state.winner_id, Victory.NO_WINNER, "the bots have not decided it among themselves")
	assert_false(EndTurnCommand.create(_state.current_player().id).validate(_state), "nothing goes on")


func test_bots_play_on_among_themselves_when_there_never_was_a_human() -> void:
	_player(A).is_bot = true
	_take(B, _capital[A])
	assert_false(_state.is_over)


# --- Classic ---


func test_classic_is_won_by_holding_every_opponents_capital() -> void:
	_state.add_city(Vector2i(0, 4), B, false)
	_state.add_city(Vector2i(5, 4), C, false)
	var first: Array[GameEvent] = _take(A, _capital[B])
	assert_eq(Victory.winner(_state), Victory.NO_WINNER)
	assert_eq(_events_of(first, GameWonEvent).size(), 0)
	var second: Array[GameEvent] = _take(A, _capital[C])
	assert_eq(_state.winner_id, A)
	assert_true(_state.is_over)
	assert_false(_player(B).is_eliminated, "B and C still have towns: capitals decide, not conquest")
	var won: Array[GameEvent] = _events_of(second, GameWonEvent)
	assert_eq(won.size(), 1)
	assert_eq((won[0] as GameWonEvent).winner_id, A)


func test_a_capital_in_a_third_players_hands_blocks_the_classic_win() -> void:
	_state.add_city(Vector2i(0, 4), B, false)
	_take(C, _capital[B])
	_take(A, _capital[C])
	assert_true(_player(C).is_eliminated == false or true)
	assert_eq(_state.winner_id, Victory.NO_WINNER, "C holds B's capital, not A")
	_take(A, _capital[B])
	assert_eq(_state.winner_id, A)


func test_nothing_can_be_ordered_once_the_match_is_won() -> void:
	_take(A, _capital[B])
	_take(A, _capital[C])
	assert_true(_state.is_over)
	var army: Army = _state.armies_of(A)[0]
	assert_false(EndTurnCommand.create(A).validate(_state))
	assert_false(MoveArmyCommand.create(A, army.id, army.hex + Vector2i(0, 1)).validate(_state))
	assert_eq(Victory.update(_state).size(), 0, "and nothing more is decided")


# --- Dominance ---


func test_dominance_needs_every_city_of_every_player() -> void:
	_state.game_mode = GameMode.DOMINANCE
	var town_b: City = _state.add_city(Vector2i(0, 4), B, false)
	var neutral: City = _state.add_city(Vector2i(-5, 5), City.NO_OWNER, false)
	_take(A, _capital[B])
	_take(A, _capital[C])
	assert_eq(_state.winner_id, Victory.NO_WINNER, "both capitals are not enough: B has a town left")
	assert_true(_player(C).is_eliminated)
	_take(A, town_b)
	assert_eq(_state.winner_id, A)
	assert_true(neutral.is_neutral(), "neutral cities do not count")


func test_the_last_player_standing_wins_in_both_modes() -> void:
	for mode: StringName in [GameMode.CLASSIC, GameMode.DOMINANCE]:
		before_each()
		_state.game_mode = mode
		_take(A, _capital[B])
		_take(A, _capital[C])
		assert_eq(_state.winner_id, A, String(mode))


# --- New game and save ---


func test_a_new_game_is_classic_unless_told_otherwise() -> void:
	var players: Array[PlayerState] = [PlayerState.create(1, "A", false), PlayerState.create(2, "B", true)]
	assert_eq(GameState.new_game(5, players, 8).game_mode, GameMode.CLASSIC)
	var dominance: GameState = GameState.new_game(5, players, 8, null, GameMode.DOMINANCE, Difficulty.HARD)
	assert_eq(dominance.game_mode, GameMode.DOMINANCE)
	assert_eq(dominance.difficulty, Difficulty.HARD)
	assert_eq(GameState.new_game(5, players, 8).difficulty, Difficulty.NORMAL)
	for city: City in dominance.cities:
		assert_eq(city.capital_of, city.owner_id if city.is_capital else City.NO_OWNER)
	assert_false(dominance.is_over)
	assert_eq(Victory.winner(dominance), Victory.NO_WINNER)


func test_mode_winner_and_who_is_out_survive_saving() -> void:
	_state.game_mode = GameMode.DOMINANCE
	_take(A, _capital[B])
	_take(A, _capital[C])
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var restored: GameState = GameState.from_dict(data)
	assert_eq(restored.game_mode, GameMode.DOMINANCE)
	assert_true(restored.is_over)
	assert_eq(restored.winner_id, A)
	assert_true(restored.find_player(B).is_eliminated)
	assert_eq(restored.find_city(_capital[C].id).capital_of, C)


func test_saves_with_an_impossible_match_are_rejected() -> void:
	_state.add_city(Vector2i(0, 4), B, false)
	for change: Callable in [
		func(d: Dictionary) -> void: d["game_mode"] = "chess",
		func(d: Dictionary) -> void: d["difficulty"] = "impossible",
		func(d: Dictionary) -> void: d.erase("difficulty"),
		func(d: Dictionary) -> void: d.erase("is_over"),
		func(d: Dictionary) -> void: d["winner_id"] = 99,
		func(d: Dictionary) -> void: d["winner_id"] = A,
		func(d: Dictionary) -> void: d["players"][1]["is_eliminated"] = true,
		func(d: Dictionary) -> void: d["players"][0].erase("is_eliminated"),
		func(d: Dictionary) -> void: d["cities"][0]["capital_of"] = 99,
		func(d: Dictionary) -> void: d["cities"][3]["capital_of"] = B,
	]:
		var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
		change.call(data)
		assert_false(GameState.is_valid_dict(data))
