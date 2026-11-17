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


func test_debug_reveal_lifts_the_fog_on_screen_but_not_in_the_game() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var fog: FogView = main.get_node("%Fog")
	var armies: ArmiesView = main.get_node("%Armies")
	var button: Button = main.get_node("%DebugOverlay").get_node("%RevealMapButton")
	var bot_army: Army = session.state.armies_of(session.state.players[1].id)[0]
	var saved: Dictionary = session.state.to_dict()
	assert_true(fog.visible)
	assert_false(armies.figure(bot_army.id).visible, "starts are far apart")

	button.button_pressed = true
	assert_false(fog.visible, "clouds gone")
	assert_true(armies.figure(bot_army.id).visible, "bot armies shown")
	assert_eq(session.state.to_dict(), saved, "the game itself is untouched")
	assert_false(FogOfWar.is_explored(session.state, human_id, bot_army.hex), "nothing got explored")

	session.submit(EndTurnCommand.create(human_id))
	await wait_until(func() -> bool: return not session.state.current_player().is_bot, MAX_BOT_SECONDS)
	assert_true(armies.figure(bot_army.id).visible, "stays revealed through the bots' turns")

	button.button_pressed = false
	assert_true(fog.visible)
	assert_false(armies.figure(bot_army.id).visible)
