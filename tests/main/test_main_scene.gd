extends GutTest
## The whole game loop in the real main scene: the human ends the turn, the bots play over
## the following frames and hand the game back.

const MAX_BOT_SECONDS: float = 10.0


func test_bots_play_over_frames_and_hand_back_to_the_human() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var hud: TurnHud = main.get_node("%TurnHud")
	assert_false(main.is_processing(), "nothing runs per frame on the human's turn")
	assert_true(hud.is_end_turn_enabled())

	assert_true(session.submit(EndTurnCommand.create(human_id)))
	assert_true(session.state.current_player().is_bot, "bots have not moved within the same call")
	assert_true(main.is_processing())
	assert_false(hud.is_end_turn_enabled())

	await wait_until(func() -> bool: return not session.state.current_player().is_bot, MAX_BOT_SECONDS)
	assert_eq(session.state.current_player().id, human_id)
	assert_eq(session.state.turn, 2)
	assert_true(hud.is_end_turn_enabled(), "the view caught up with the last bot order")
	assert_false(main.is_processing(), "idle again")
