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
	var button: Button = (main.get_node("%GameMenu") as GameMenu).debug_toggle(GameMenu.REVEAL_TEXT)
	var bot_army: Army = session.state.armies_of(session.state.players[1].id)[0]
	var saved: Dictionary = session.state.to_dict()
	assert_true(fog.visible)
	assert_false(armies.figure(bot_army.id).visible, "starts are far apart")
	assert_gt(_dimmed_instances(main), 0, "tiles out of sight are darkened")

	button.button_pressed = true
	assert_false(fog.visible, "clouds gone")
	assert_eq(_dimmed_instances(main), 0, "every tile in full light, as if in sight")
	assert_true(armies.figure(bot_army.id).visible, "bot armies shown")
	assert_eq(session.state.to_dict(), saved, "the game itself is untouched")
	assert_false(FogOfWar.is_explored(session.state, human_id, bot_army.hex), "nothing got explored")

	session.submit(EndTurnCommand.create(human_id))
	await wait_until(func() -> bool: return not session.state.current_player().is_bot, MAX_BOT_SECONDS)
	assert_true(armies.figure(bot_army.id).visible, "stays revealed through the bots' turns")

	button.button_pressed = false
	assert_true(fog.visible)
	assert_false(armies.figure(bot_army.id).visible)
	assert_gt(_dimmed_instances(main), 0, "darkened again")


## How many instances of the world map (tiles and what stands on them) are drawn darkened.
func _dimmed_instances(main: Node) -> int:
	var world: WorldMapView = main.get_node("%WorldMap")
	var dimmed: int = 0
	for child: Node in world.get_children():
		var data: WorldMapView.LayerData = world.layer_data(child.name)
		if data == null:
			continue
		for i: int in data.colors.size():
			if data.colors[i] != data.base_colors[i]:
				dimmed += 1
	return dimmed


## A map on which the bots of these tests are known to walk. The main scene on its own takes
## a new seed from the clock at every start, and on some maps a bot army next to a strong
## human one stays where it is: then there is no walk to watch and the test says nothing.
const WALK_TEST_SEED: int = 20261119
const WALK_TEST_RADIUS: int = 21


## Starts the main scene on the fixed map with the debug view of the whole map on.
func _revealed_main() -> Node:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	main.set("session_to_play", GameSession.start(WALK_TEST_SEED, [
		PlayerState.create(1, "Spieler", false),
		PlayerState.create(2, "Bot A", true),
		PlayerState.create(3, "Bot B", true),
	] as Array[PlayerState], WALK_TEST_RADIUS))
	add_child_autofree(main)
	await wait_process_frames(2)
	(main.get_node("%GameMenu") as GameMenu).debug_toggle(GameMenu.REVEAL_TEXT).button_pressed = true
	return main


func _bot_armies(session: GameSession) -> Array[Army]:
	var result: Array[Army] = []
	for player: PlayerState in session.state.players:
		if player.is_bot:
			result.append_array(session.state.armies_of(player.id))
	return result


## A second army of the human next to the first. It keeps the area in sight whatever happens
## to the first one: a bot that beats it there takes the capital and with it the city's sight.
func _add_watching_army(session: GameSession, human_id: int, near: Vector2i) -> Army:
	for hex: Vector2i in HexMath.ring(near, 1):
		var state: GameState = session.state
		if state.map.contains(hex) and state.army_at(hex) == null and state.map.can_land_army_stand_on(hex, false):
			_keep_human_in_the_match(session, human_id)
			return state.add_army(human_id, hex, state.rules.army.starting_units)
	return null


## Lets an open battle be computed and confirms its result, as a player would.
func _answer_battle_dialog(main: Node) -> void:
	var dialog: BattleDialog = main.get_node("%BattleDialog")
	if not dialog.is_open():
		return
	if (dialog.get_node("%ComputeButton") as Button).visible:
		(dialog.get_node("%ComputeButton") as Button).pressed.emit()
	(dialog.get_node("%ContinueButton") as Button).pressed.emit()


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
		# A bot next to the human's army may attack; the bots then wait for the player.
		_answer_battle_dialog(main)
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
	var watcher: Army = _add_watching_army(session, human_id, mine.hex)
	assert_not_null(watcher)
	# Both human armies are too strong for the bots to attack, so the bots walk on instead:
	# this test is about their walks, not about battles.
	for army: Army in [mine, watcher]:
		while army.units.size() < session.state.rules.army.max_units_per_army:
			army.units.append(Unit.create_full(session.state.rules.units.find(army.units[0].type_id)))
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


# --- Battles on the world map (ADR 0012) ---


## Puts the first bot's army on a free tile next to the human's army. Returns that army.
## Gives the human a second city far from every army. These tests let bots attack the
## human's capital; if it falls, the human would be out and the match over (ADR 0023), and
## the tests are about what happens while the match goes on.
func _keep_human_in_the_match(session: GameSession, human_id: int) -> void:
	var state: GameState = session.state
	var best: Vector2i = Vector2i.ZERO
	var best_distance: int = -1
	for hex: Vector2i in state.map.all_hexes():
		if not state.map.can_land_army_stand_on(hex, false) or state.city_at(hex) != null:
			continue
		var nearest: int = 1000
		for army: Army in state.armies:
			nearest = mini(nearest, HexMath.distance(hex, army.hex))
		if nearest > best_distance:
			best = hex
			best_distance = nearest
	state.add_city(best, human_id, false)


func _bot_army_next_to_human(main: Node) -> Army:
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	_keep_human_in_the_match(session, human_id)
	var mine: Army = session.state.armies_of(human_id)[0]
	var theirs: Army = _bot_armies(session)[0]
	for hex: Vector2i in HexMath.neighbors(mine.hex):
		if session.submit(DebugMoveArmyCommand.create(human_id, theirs.id, hex)):
			return theirs
	fail_test("no free tile next to the human's start")
	return theirs


func test_human_attack_asks_computes_and_shows_the_result() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var dialog: BattleDialog = main.get_node("%BattleDialog")
	var interaction: WorldInteraction = main.get_node("%WorldInteraction")
	var mine: Army = session.state.armies_of(human_id)[0]
	var theirs: Army = _bot_army_next_to_human(main)
	assert_false(dialog.is_open())

	interaction.on_hex_tapped(mine.hex)
	interaction.on_hex_tapped(theirs.hex)
	assert_not_null(session.state.pending_battle, "tapping the marked army attacks")
	assert_true(dialog.is_open(), "the player is asked how to fight")
	assert_true((dialog.get_node("%ComputeButton") as Button).visible)

	(dialog.get_node("%ComputeButton") as Button).pressed.emit()
	assert_null(session.state.pending_battle, "the battle was computed")
	assert_true(dialog.is_open(), "now showing the result")
	assert_true((dialog.get_node("%ContinueButton") as Button).visible)
	assert_true(session.get_history().back() is BattleResolvedCommand)

	(dialog.get_node("%ContinueButton") as Button).pressed.emit()
	assert_false(dialog.is_open())
	assert_eq(session.state.current_player().id, human_id, "still the human's turn")


func test_bot_attack_stops_the_bots_until_the_human_has_decided() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var dialog: BattleDialog = main.get_node("%BattleDialog")
	_bot_army_next_to_human(main)
	# The bot weighs its attacks; against a single figure it is sure to win and attacks.
	var mine: Army = session.state.armies_of(human_id)[0]
	mine.units = [mine.units[0]] as Array[Unit]
	mine.units[0].figures = 1

	session.submit(EndTurnCommand.create(human_id))
	await wait_until(func() -> bool: return dialog.is_open(), MAX_BOT_SECONDS)
	assert_true(dialog.is_open(), "the bot attacked and the player is asked")
	assert_eq((dialog.get_node("%BattleTitle") as Label).text, "Du wirst angegriffen")
	var orders: int = session.get_history().size()
	await wait_process_frames(10)
	assert_eq(session.get_history().size(), orders, "the bots wait for the decision")

	(dialog.get_node("%ComputeButton") as Button).pressed.emit()
	assert_null(session.state.pending_battle)
	await wait_process_frames(10)
	assert_eq(session.get_history().size(), orders + 1, "and they wait while the result is read")

	(dialog.get_node("%ContinueButton") as Button).pressed.emit()
	await wait_until(func() -> bool: return dialog.is_open() or not session.state.current_player().is_bot, MAX_BOT_SECONDS)
	# The second bot may attack as well if the human's army survived next to it.
	while dialog.is_open():
		_answer_battle_dialog(main)
		await wait_until(func() -> bool: return dialog.is_open() or not session.state.current_player().is_bot, MAX_BOT_SECONDS)
	assert_false(session.state.current_player().is_bot, "the bots finished their turns")


func test_human_plays_a_battle_and_comes_back_to_the_world_map() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var dialog: BattleDialog = main.get_node("%BattleDialog")
	var interaction: WorldInteraction = main.get_node("%WorldInteraction")
	var world: WorldMapView = main.get_node("%WorldMap")
	var mine: Army = session.state.armies_of(human_id)[0]
	var theirs: Army = _bot_army_next_to_human(main)
	interaction.on_hex_tapped(mine.hex)
	interaction.on_hex_tapped(theirs.hex)
	assert_true(dialog.is_open())

	(dialog.get_node("%PlayButton") as Button).pressed.emit()
	var screen: BattleScreen = main.get("_battle_screen")
	assert_not_null(screen, "the battle screen is up")
	assert_false(dialog.is_open())
	assert_false(world.visible, "the world map makes way")
	assert_not_null(session.state.pending_battle, "the game itself waits for the result")
	var orders: int = session.get_history().size()

	# Play it the lazy way: everyone free, then let time pass.
	screen.toggle_pause()
	screen.selection.select_all()
	screen.release_selection()
	var frames: int = 0
	while main.get("_battle_screen") != null and frames < 8000:
		screen.advance(0.5)
		frames += 1
	assert_null(main.get("_battle_screen"), "the battle ended and its screen is gone")
	assert_eq(session.get_history().size(), orders + 1)
	assert_true(session.get_history().back() is BattleResolvedCommand, "the result came back as a command")
	assert_null(session.state.pending_battle)
	assert_true(world.visible, "the world map is back")
	assert_true(dialog.is_open(), "showing the result")
	(dialog.get_node("%ContinueButton") as Button).pressed.emit()
	assert_eq(session.state.current_player().id, human_id)


## Bug: a bot that attacked from the neighbouring tile and won advanced without the other
## bots waiting for it, because only walks ordered inside a bot slice were watched; the
## advance follows the battle's result, which the human's dialog submits. The human keeps
## the tile in sight through a second army.
func test_bots_wait_for_a_winner_advancing_after_a_battle() -> void:
	var main: Node = await _revealed_main()
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var mine: Army = session.state.armies_of(human_id)[0]
	# One figure against a full army: the attacker wins whatever the dice say.
	mine.units = [mine.units[0]] as Array[Unit]
	mine.units[0].figures = 1
	assert_not_null(_add_watching_army(session, human_id, mine.hex))
	var bot_armies: Array[Army] = _bot_armies(session)
	var next_to_me: bool = false
	for hex: Vector2i in HexMath.neighbors(mine.hex):
		if not next_to_me and session.submit(DebugMoveArmyCommand.create(human_id, bot_armies[0].id, hex)):
			next_to_me = true
	assert_true(next_to_me, "start positions have room around them")
	var second_placed: bool = false
	for hex: Vector2i in HexMath.ring(mine.hex, 2):
		if not second_placed and session.submit(DebugMoveArmyCommand.create(human_id, bot_armies[1].id, hex)):
			second_placed = true
	assert_true(second_placed)
	assert_eq(await _most_bot_armies_walking_at_once(main, bot_armies), 1)
	assert_null(session.state.find_army(mine.id), "the scenario happened: the bot won")


func test_upgrading_a_city_opens_the_choice_and_choosing_improves_it() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var city: City = session.state.cities_of(human_id)[0]
	var step: CityLevelRule = session.state.rules.city.next_level(city)
	session.state.stockpile_of(human_id).add(step.cost)
	var grown: int = 0
	for hex: Vector2i in Territory.tiles_of(session.state, city.id):
		if hex != city.hex and grown < step.required_population:
			session.state.buildings[hex] = session.state.rules.buildings.building_types[0].id
			grown += 1
	var dialog: ImprovementDialog = main.get_node("%ImprovementDialog")
	var panel: TilePanel = main.get_node("%TilePanel")
	assert_false(dialog.is_open())
	panel.upgrade_chosen.emit(city.id)
	assert_eq(city.level, 2)
	assert_true(dialog.is_open(), "the choice follows the upgrade at once")
	dialog.press_choice(0)
	assert_eq(city.improvements.size(), 1)
	assert_eq(city.open_choices, 0)
	assert_false(dialog.is_open())


func test_the_bar_shows_the_selected_army_and_refilling_in_the_capital() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var mine: Army = session.state.armies_of(human_id)[0]
	var hud: TurnHud = main.get_node("%TurnHud")
	var interaction: WorldInteraction = main.get_node("%WorldInteraction")
	assert_false(hud.is_army_shown(), "no army selected")
	assert_true(hud.is_end_turn_shown())
	interaction.on_hex_tapped(mine.hex)
	assert_true(hud.is_army_shown())
	assert_false(hud.is_end_turn_shown(), "end turn is gone while an army is selected")
	assert_eq(hud.unit_texts().size(), mine.units.size())
	assert_false(hud.is_refill_available(), "nothing missing")
	mine.units[0].figures = 1
	hud.deselect_pressed.emit()
	assert_false(hud.is_army_shown(), "closing the bar lets the army go")
	assert_true(hud.is_end_turn_shown())
	interaction.on_hex_tapped(mine.hex)
	assert_true(hud.is_refill_available(), "the army stands in the capital and misses figures")
	hud.refill_pressed.emit()
	assert_eq(mine.units[0].figures, session.state.rules.units.find(mine.units[0].type_id).full_figures())
	assert_false(hud.is_refill_available())


func test_tapping_troops_in_the_bar_and_then_a_tile_splits_the_army() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var mine: Army = session.state.armies_of(human_id)[0]
	var troops: int = mine.units.size()
	assert_gt(troops, 1, "test setup: an army that can be split")
	var hud: TurnHud = main.get_node("%TurnHud")
	var interaction: WorldInteraction = main.get_node("%WorldInteraction")
	interaction.on_hex_tapped(mine.hex)
	assert_eq(hud.unit_texts().size(), troops)
	hud.toggle_unit(1)
	assert_eq(interaction.subset(), [1] as Array[int], "the tapped troop is on the move")
	var target: Vector2i = Vector2i.ZERO
	var found: bool = false
	for hex: Vector2i in HexMath.neighbors(mine.hex):
		if MoveUnitsCommand.create(human_id, mine.id, [1] as Array[int], hex).validate(session.state):
			target = hex
			found = true
			break
	assert_true(found, "test setup: a free tile next to the army")
	var armies_before: int = session.state.armies_of(human_id).size()
	var armies_view: ArmiesView = main.get_node("%Armies")
	var start: Vector3 = armies_view.figure(mine.id).position
	interaction.on_hex_tapped(target)
	assert_eq(session.state.armies_of(human_id).size(), armies_before + 1, "the troop split off")
	# Regression: the split-off troops appeared on their tile instead of walking there.
	var formed: Army = session.state.army_at(target)
	assert_true(armies_view.is_walking(formed.id), "the new army walks to its tile")
	assert_eq(armies_view.figure(formed.id).position, start, "and sets out from the old army's tile")
	assert_false(armies_view.is_walking(mine.id), "the rest stays")
	await wait_until(func() -> bool: return not armies_view.is_walking(formed.id), 3.0)
	assert_eq(armies_view.figure(formed.id).position, (main.get_node("%WorldMap") as WorldMapView).layout.to_world(target))
	assert_eq(mine.units.size(), troops - 1)
	assert_eq(session.state.army_at(target).units.size(), 1)
	assert_eq(hud.unit_texts().size(), troops - 1, "the bar shows what is left of the army")
	assert_eq(hud.chosen().size(), 0)


func test_the_bar_of_a_city_takes_the_place_of_end_turn() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var city: City = session.state.cities_of(human_id)[0]
	var hud: TurnHud = main.get_node("%TurnHud")
	var panel: TilePanel = main.get_node("%TilePanel")
	var interaction: WorldInteraction = main.get_node("%WorldInteraction")
	# The army in the capital is tapped first; the second tap asks about the city.
	interaction.on_hex_tapped(city.hex)
	interaction.on_hex_tapped(city.hex)
	assert_true(panel.is_shown())
	assert_false(hud.is_bar_shown(), "no end turn while a city is selected")
	assert_has(panel.bar_texts(), "Ausbauen")
	assert_has(panel.bar_texts(), "Ausbilden")
	panel.closed.emit()
	assert_false(panel.is_shown())
	assert_true(hud.is_bar_shown())
	assert_true(hud.is_end_turn_shown())


func test_the_menu_button_opens_the_game_menu_with_the_round() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var menu: GameMenu = main.get_node("%GameMenu")
	var overlay: DebugOverlay = main.get_node("%DebugOverlay")
	assert_false(menu.is_open())
	(main.get_node("%ResourceBar") as ResourceBar).menu_button().pressed.emit()
	assert_true(menu.is_open())
	assert_string_contains(menu.round_label_text(), "Runde 1")
	assert_false(overlay.visible, "the status display starts switched off")
	menu.debug_toggle(GameMenu.STATUS_TEXT).button_pressed = true
	assert_true(overlay.visible)
	menu.debug_toggle(GameMenu.STATUS_TEXT).button_pressed = false
	assert_false(overlay.visible)


func test_winning_the_deciding_battle_ends_the_match_on_screen() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var state: GameState = session.state
	var human_id: int = main.get("human_player_id")
	var end_dialog: MatchEndDialog = main.get_node("%MatchEndDialog")
	var battle_dialog: BattleDialog = main.get_node("%BattleDialog")
	var hud: TurnHud = main.get_node("%TurnHud")
	# The human already holds every foreign capital but one, and stands next to that one.
	var last: City = null
	for city: City in state.cities:
		if city.capital_of != City.NO_OWNER and city.capital_of != human_id:
			if last == null:
				last = city
			else:
				city.owner_id = human_id
	var defender: Army = state.army_at(last.hex)
	if defender != null:
		state.remove_army(defender.id)
	var mine: Army = state.armies_of(human_id)[0]
	FogOfWar.reveal_all(state, human_id)
	for hex: Vector2i in HexMath.neighbors(last.hex):
		if mine.hex != hex and session.submit(DebugMoveArmyCommand.create(human_id, mine.id, hex)):
			break
	assert_eq(HexMath.distance(mine.hex, last.hex), 1)
	while mine.units.size() < 4:
		mine.units.append(Unit.create_full(state.rules.units.find(mine.units[0].type_id)))
	mine.movement_left = mine.movement_points(state.rules.units)
	assert_true(session.submit(AttackArmyCommand.create(human_id, mine.id, last.hex)))
	var militia: Army = state.find_army(state.pending_battle.defender_army_id)
	var zeros: Array[int] = []
	zeros.resize(militia.units.size())
	zeros.fill(0)
	var all_alive: Array[int] = []
	for unit: Unit in mine.units:
		all_alive.append(unit.figures)
	assert_true(session.submit(BattleResolvedCommand.create(human_id, BattleOutcome.ATTACKER_WON, all_alive, zeros)))
	assert_true(state.is_over)
	assert_eq(state.winner_id, human_id)
	assert_false(end_dialog.is_open(), "the result of the battle is read first")
	(battle_dialog.get_node("%ContinueButton") as Button).pressed.emit()
	assert_true(end_dialog.is_open())
	assert_eq(end_dialog.title(), "Sieg")
	assert_false(hud.is_end_turn_enabled())
	assert_false(main.is_processing(), "the bots have stopped")


func test_unlimited_resources_keep_the_stockpile_full_while_switched_on() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var full: int = session.state.rules.economy.debug_fill_amount
	var stockpile: Stockpile = session.state.stockpile_of(human_id)
	var toggle: Button = (main.get_node("%GameMenu") as GameMenu).debug_toggle(GameMenu.RESOURCES_TEXT)
	assert_lt(stockpile.amount(&"wood"), full)
	toggle.button_pressed = true
	for type: ResourceType in session.state.rules.resources.resource_types:
		assert_eq(stockpile.amount(type.id), full, String(type.id))
	assert_string_contains((main.get_node("%ResourceBar") as ResourceBar).text(), "Holz %d" % full)
	# Spending something: the stockpile is full again at once.
	var city: City = session.state.cities_of(human_id)[0]
	var spent: bool = false
	for hex: Vector2i in Territory.tiles_of(session.state, city.id):
		if session.submit(BuildTileRoadCommand.create(human_id, hex)):
			spent = true
			break
	assert_true(spent, "test setup: something to spend wood on")
	assert_eq(stockpile.amount(&"wood"), full)
	# Switched off, what is spent stays spent.
	toggle.button_pressed = false
	stockpile.pay({&"wood": 5} as Dictionary[StringName, int])
	session.submit(EndTurnCommand.create(human_id))
	assert_lt(stockpile.amount(&"wood"), full)


## Philipp could not build a fishery: tapping water showed nothing. Water is tapped like land.
func test_tapping_water_in_the_own_territory_offers_and_builds_a_fishery() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var city: City = session.state.cities_of(human_id)[0]
	var panel: TilePanel = main.get_node("%TilePanel")
	var hud: TurnHud = main.get_node("%TurnHud")
	var input: WorldInput = main.get_node("%WorldInput")
	var water: Vector2i = HexMath.neighbor(city.hex, 0)
	session.state.map.set_relief(water, session.state.rules.terrain.flat_relief_id)
	session.state.map.set_forest(water, false)
	session.state.map.set_climate(water, &"shallow_water")
	# The tap arrives the way a finger's does: through the input node's signal.
	input.hex_tapped.emit(water)
	assert_true(panel.is_shown(), "the water tile is selected")
	assert_eq(panel.shown_hex(), water)
	assert_false(hud.is_bar_shown(), "its bar takes the place of end turn")
	var texts: Array[String] = []
	for offer: Dictionary in panel.offers():
		texts.append(offer["text"])
	assert_eq(texts, ["Fischerei · 3 Holz → +2 Nahrung"] as Array[String])
	panel.press_offer(0)
	assert_eq(session.state.buildings.get(water, &""), &"fishery")
	assert_eq((main.get_node("%Buildings") as BuildingsView).shown(&"fishery"), [water] as Array[Vector2i], "and drawn on the water")


func test_the_debug_switch_draws_the_tiles_with_or_without_gaps() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var world: WorldMapView = main.get_node("%WorldMap")
	var toggle: Button = (main.get_node("%GameMenu") as GameMenu).debug_toggle(GameMenu.GAPS_TEXT)
	var saved: Dictionary = session.state.to_dict()
	var hex_width: float = world.layout.hex_width()
	assert_almost_eq(_widest_tile(world), hex_width, 0.001, "no gaps to begin with: tiles fill their hex")
	var dimmed: int = _dimmed_instances(main)
	assert_gt(dimmed, 0)

	toggle.button_pressed = true
	assert_lt(_widest_tile(world), hex_width - 0.02, "a thin gap around every tile")
	assert_eq(_dimmed_instances(main), dimmed, "the rebuilt map is darkened out of sight as before")
	assert_eq(session.state.to_dict(), saved, "the game itself is untouched")

	toggle.button_pressed = false
	assert_almost_eq(_widest_tile(world), hex_width, 0.001)


## Width of the widest tile mesh the world map draws.
func _widest_tile(world: WorldMapView) -> float:
	var widest: float = 0.0
	for child: Node in world.get_children():
		var layer: MultiMeshInstance3D = child as MultiMeshInstance3D
		if layer != null and String(layer.name).begins_with(String(WorldMapView.LAYER_TILES)):
			widest = maxf(widest, layer.multimesh.mesh.get_aabb().size.x)
	return widest


func test_the_graphics_switches_change_light_and_shadows_only() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var menu: GameMenu = main.get_node("%GameMenu")
	var sun: DirectionalLight3D = main.get_node("Sun")
	var environment: Environment = (main.get_node("WorldEnvironment") as WorldEnvironment).environment
	var saved: Dictionary = session.state.to_dict()
	assert_true(sun.shadow_enabled, "shadows are on to begin with")
	assert_true(environment.fog_enabled, "and so is the haze")
	assert_gt(sun.directional_shadow_max_distance, (main.get_node("%WorldCamera") as WorldCamera).distance, "fitted to the map camera")
	menu.graphics_toggle(&"shadows").button_pressed = false
	assert_false(sun.shadow_enabled)
	menu.graphics_toggle(&"atmosphere").button_pressed = false
	assert_false(environment.fog_enabled)
	assert_eq(sun.light_color, Color.WHITE, "the plain light of before")
	menu.graphics_toggle(&"shadows").button_pressed = true
	menu.graphics_toggle(&"atmosphere").button_pressed = true
	assert_true(sun.shadow_enabled)
	assert_true(environment.fog_enabled)
	assert_eq(session.state.to_dict(), saved, "the game itself is untouched")
	# Markings and the clouds of the unknown cast no shadows.
	for marker: String in ["%Highlight", "%Fog"]:
		assert_eq((main.get_node(marker) as GeometryInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, marker)
	var borders: GeometryInstance3D = main.get_node("%Cities").get_node("Borders")
	assert_eq(borders.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func test_the_debug_sliders_change_the_forests_on_screen_only() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var world: WorldMapView = main.get_node("%WorldMap")
	var panel: ForestDebugPanel = main.get_node("%ForestDebugPanel")
	var toggle: Button = (main.get_node("%GameMenu") as GameMenu).debug_toggle(GameMenu.FOREST_TEXT)
	var saved: Dictionary = session.state.to_dict()
	var forest: MultiMeshInstance3D = world.layer(WorldMapView.LAYER_FOREST)
	var own_height: float = forest.multimesh.mesh.get_aabb().end.y
	var forests: int = world.layer_data(WorldMapView.LAYER_FOREST).hexes.size()
	var hidden: int = world.hidden_count(WorldMapView.LAYER_FOREST)
	assert_gt(forests, 0)
	assert_false(panel.visible)
	toggle.button_pressed = true
	assert_true(panel.visible)
	assert_gt(panel.count_slider().value, 1.0, "the slider starts at the number of trees drawn")

	panel.size_slider().value = 200.0
	forest = world.layer(WorldMapView.LAYER_FOREST)
	assert_almost_eq(forest.multimesh.mesh.get_aabb().end.y, own_height * 2.0, 0.01, "trees twice as high")
	assert_eq(world.layer_data(WorldMapView.LAYER_FOREST).hexes.size(), forests, "the same forests")
	assert_eq(world.hidden_count(WorldMapView.LAYER_FOREST), hidden, "still hidden under the clouds")
	assert_eq(session.state.to_dict(), saved, "the game itself is untouched")

	panel.reset_forest()
	assert_almost_eq(world.layer(WorldMapView.LAYER_FOREST).multimesh.mesh.get_aabb().end.y, own_height, 0.001)
	toggle.button_pressed = false
	assert_false(panel.visible)


func test_the_debug_sliders_tilt_and_turn_the_map_view_only() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var camera: WorldCamera = main.get_node("%WorldCamera")
	var panel: CameraDebugPanel = main.get_node("%CameraDebugPanel")
	var toggle: Button = (main.get_node("%GameMenu") as GameMenu).debug_toggle(GameMenu.CAMERA_TEXT)
	var saved: Dictionary = session.state.to_dict()
	var start_pitch: float = camera.pitch_degrees
	assert_false(panel.visible)
	toggle.button_pressed = true
	assert_true(panel.visible)
	assert_eq(panel.pitch_slider().value, start_pitch, "the sliders start at the camera's angles")
	panel.pitch_slider().value = 30.0
	panel.yaw_slider().value = 45.0
	assert_eq(camera.pitch_degrees, 30.0)
	assert_eq(camera.yaw_degrees, 45.0)
	assert_almost_eq(camera.rotation_degrees.y, 45.0, 0.01)
	assert_eq(session.state.to_dict(), saved, "the game itself is untouched")
	panel.reset_angles()
	assert_eq(camera.pitch_degrees, start_pitch)
	assert_eq(camera.yaw_degrees, 0.0)
	toggle.button_pressed = false
	assert_false(panel.visible)


## Regression: troops changing over to another own army did not walk there on screen.
func test_troops_changing_over_to_another_army_walk_there() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var mine: Army = session.state.armies_of(human_id)[0]
	assert_gt(mine.units.size(), 1, "test setup: an army with troops to spare")
	var host: Army = _add_watching_army(session, human_id, mine.hex)
	assert_not_null(host)
	host.units.resize(1)
	main.call("_refresh_view")
	var armies_view: ArmiesView = main.get_node("%Armies")
	var layout: HexLayout = (main.get_node("%WorldMap") as WorldMapView).layout
	var hud: TurnHud = main.get_node("%TurnHud")
	var interaction: WorldInteraction = main.get_node("%WorldInteraction")
	interaction.on_hex_tapped(mine.hex)
	hud.toggle_unit(0)
	var host_troops: int = host.units.size()
	interaction.on_hex_tapped(host.hex)
	assert_eq(host.units.size(), host_troops + 1, "the troop changed over")
	var walkers: Array[MeshInstance3D] = armies_view.joining_figures()
	assert_eq(walkers.size(), 1, "a figure walks over")
	assert_eq(walkers[0].position, layout.to_world(mine.hex), "it sets out from the army it left")
	assert_false(armies_view.is_walking(mine.id), "the rest of the army stays")
	assert_false(armies_view.is_walking(host.id), "and so does the host")
	await wait_until(func() -> bool: return armies_view.joining_figures().is_empty(), 3.0)
	assert_eq(armies_view.joining_figures().size(), 0, "and goes away once it has arrived")


## Philipp's case: at the very start, split the two infantry troops and then move one onto
## the other again. The whole army walks into the other one.
func test_a_whole_army_moved_onto_another_walks_there() -> void:
	var main: Node = (load("res://src/main/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var session: GameSession = main.get("session")
	var human_id: int = main.get("human_player_id")
	var first: Army = session.state.armies_of(human_id)[0]
	assert_eq(first.units.size(), 2, "test setup: a match starts with two troops of infantry")
	var armies_view: ArmiesView = main.get_node("%Armies")
	var layout: HexLayout = (main.get_node("%WorldMap") as WorldMapView).layout
	var hud: TurnHud = main.get_node("%TurnHud")
	var interaction: WorldInteraction = main.get_node("%WorldInteraction")
	# Split: one troop onto a tile next to the capital.
	interaction.on_hex_tapped(first.hex)
	hud.toggle_unit(1)
	var beside: Vector2i = Vector2i.ZERO
	var found: bool = false
	for hex: Vector2i in HexMath.neighbors(first.hex):
		if MoveUnitsCommand.create(human_id, first.id, [1] as Array[int], hex).validate(session.state):
			beside = hex
			found = true
			break
	assert_true(found, "test setup: a free tile next to the capital")
	interaction.on_hex_tapped(beside)
	var second: Army = session.state.army_at(beside)
	assert_not_null(second)
	await wait_until(func() -> bool: return not armies_view.is_walking(second.id), 3.0)
	# In the same turn: the army in the capital is still selected. Tap the other one, and
	# the whole army goes over.
	assert_eq(interaction.selected_army_id(), first.id)
	var from: Vector2i = first.hex
	interaction.on_hex_tapped(beside)
	assert_null(session.state.find_army(first.id), "the army in the capital went into the other one")
	assert_eq(second.units.size(), 2)
	var walkers: Array[MeshInstance3D] = armies_view.joining_figures()
	assert_eq(walkers.size(), 1, "a figure walks over")
	assert_eq(walkers[0].position, layout.to_world(from), "from the capital")
	assert_true(walkers[0].visible)
	await wait_until(func() -> bool: return armies_view.joining_figures().is_empty(), 3.0)
	assert_eq(armies_view.joining_figures().size(), 0)

