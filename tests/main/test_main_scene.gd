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


## With the whole map shown, every bot walk is watched: the next bot must wait for it.
func test_watched_bot_armies_walk_one_after_another() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var armies: ArmiesView = main.get_node("%Armies")
	(main.get_node("%DebugOverlay").get_node("%RevealMapButton") as Button).button_pressed = true
	var bot_armies: Array[Army] = []
	for player: PlayerState in session.state.players:
		if player.is_bot:
			bot_armies.append_array(session.state.armies_of(player.id))
	assert_eq(bot_armies.size(), 2)

	session.submit(EndTurnCommand.create(human_id))
	var most_at_once: int = 0
	var walks_seen: Dictionary[int, bool] = {}
	var frames: int = 0
	while session.state.current_player().is_bot and frames < 2000:
		await get_tree().process_frame
		frames += 1
		var walking: int = 0
		for army: Army in bot_armies:
			if armies.is_walking(army.id):
				walking += 1
				walks_seen[army.id] = true
		most_at_once = maxi(most_at_once, walking)
	assert_false(session.state.current_player().is_bot, "bots finished")
	assert_eq(walks_seen.size(), 2, "both bot armies moved")
	assert_eq(most_at_once, 1, "never two bot armies walking at the same time")
