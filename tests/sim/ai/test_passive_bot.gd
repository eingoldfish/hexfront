extends GutTest

const MAP_RADIUS: int = 3


func test_bot_ends_its_own_turn_with_the_human_command() -> void:
	var state: GameState = GameState.new_game(1, [
		PlayerState.create(1, "Bot", true), PlayerState.create(2, "Player", false),
	] as Array[PlayerState], MAP_RADIUS)
	var commands: Array[Command] = PassiveBot.decide(state, 1)
	assert_eq(commands.size(), 1)
	assert_true(commands[0] is EndTurnCommand)
	assert_true(commands[0].validate(state))


func test_bot_does_nothing_outside_its_turn() -> void:
	var state: GameState = GameState.new_game(1, [
		PlayerState.create(1, "Player", false), PlayerState.create(2, "Bot", true),
	] as Array[PlayerState], MAP_RADIUS)
	assert_eq(PassiveBot.decide(state, 2).size(), 0)
