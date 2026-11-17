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


## Starts the main scene with the debug view of the whole map on.
func _revealed_main() -> Node:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	(main.get_node("%DebugOverlay").get_node("%RevealMapButton") as Button).button_pressed = true
	return main


func _bot_armies(session: GameSession) -> Array[Army]:
	var result: Array[Army] = []
	for player: PlayerState in session.state.players:
		if player.is_bot:
			result.append_array(session.state.armies_of(player.id))
	return result


## Ends the human's turn and returns the most bot armies seen walking in the same frame.
func _most_bot_armies_walking_at_once(main: Node, bot_armies: Array[Army]) -> int:
	var session: GameSession = main.get("session")
	var armies: ArmiesView = main.get_node("%Armies")
	session.submit(EndTurnCommand.create(main.get("human_player_id")))
	var most_at_once: int = 0
	var frames: int = 0
	while session.state.current_player().is_bot and frames < 2000:
		await get_tree().process_frame
		frames += 1
		var walking: int = 0
		for army: Army in bot_armies:
			if armies.is_walking(army.id):
				walking += 1
		most_at_once = maxi(most_at_once, walking)
	assert_false(session.state.current_player().is_bot, "bots finished")
	return most_at_once


func test_bot_armies_in_the_players_sight_walk_one_after_another() -> void:
	var main: Node = await _revealed_main()
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var mine: Army = session.state.armies_of(human_id)[0]
	var bot_armies: Array[Army] = _bot_armies(session)
	assert_eq(bot_armies.size(), 2)
	# Put both bot armies next to the human's army, inside its sight.
	var placed: int = 0
	for hex: Vector2i in HexMath.within(mine.hex, 2):
		if placed < bot_armies.size() and session.submit(DebugMoveArmyCommand.create(human_id, bot_armies[placed].id, hex)):
			placed += 1
	assert_eq(placed, 2, "start positions have room around them")
	assert_eq(await _most_bot_armies_walking_at_once(main, bot_armies), 1)


## The debug view shows far-away bots, but they are not in the player's sight, so nothing
## waits for them: the bot turn plays out exactly as without the debug view.
func test_bot_armies_out_of_sight_do_not_wait_for_each_other() -> void:
	var main: Node = await _revealed_main()
	var session: GameSession = main.get("session")
	var bot_armies: Array[Army] = _bot_armies(session)
	assert_eq(await _most_bot_armies_walking_at_once(main, bot_armies), 2)


## The human attacks a bot army: the battle is computed, the loser leaves the map and the
## report appears.
func test_an_attack_is_resolved_and_reported() -> void:
	var main: Node = await _revealed_main()
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var hud: TurnHud = main.get_node("%TurnHud")
	var armies: ArmiesView = main.get_node("%Armies")
	var mine: Army = session.state.armies_of(human_id)[0]
	var theirs: Army = _bot_armies(session)[0]
	# Put the bot army on a free tile next to the human's.
	for hex: Vector2i in HexMath.neighbors(mine.hex):
		if session.submit(DebugMoveArmyCommand.create(human_id, theirs.id, hex)):
			break
	assert_eq(HexMath.distance(mine.hex, theirs.hex), 1, "start positions have a free neighbour")
	var armies_before: int = session.state.armies.size()

	assert_true(session.submit(AttackArmyCommand.create(human_id, mine.id, theirs.hex)))
	await wait_until(func() -> bool: return session.state.pending_battle == null, MAX_BOT_SECONDS)
	assert_null(session.state.pending_battle, "the battle was computed")
	assert_eq(session.state.armies.size(), armies_before - 1, "one army is gone")
	await wait_process_frames(2)
	assert_ne(hud.report_text(), "", "the player is told how it went")
	var mine_survived: bool = session.state.find_army(mine.id) != null
	assert_eq(armies.figure(mine.id) != null, mine_survived, "figures follow the armies")
	assert_eq(armies.figure(theirs.id) != null, not mine_survived)
	assert_true(session.submit(EndTurnCommand.create(human_id)), "the match goes on")
