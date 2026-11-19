extends GutTest
## The main menu, new matches and saved matches (ADR 0023, questions D and E), in the real
## app scene. Saves go to their own directory, never to the player's.

const TEST_DIR: String = "user://gut_test_app_saves"
const MAX_BOT_SECONDS: float = 10.0

var _app: App
var _menu: MainMenu


func _clear_test_dir() -> void:
	var dir: DirAccess = DirAccess.open(TEST_DIR)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		dir.remove(file_name)
	DirAccess.remove_absolute(TEST_DIR)


func before_each() -> void:
	_clear_test_dir()
	_app = (load("res://src/main/app.tscn") as PackedScene).instantiate()
	_app.store = SaveStore.new(TEST_DIR)
	add_child_autofree(_app)
	_menu = _app.get_node("%MainMenu")


func after_each() -> void:
	_clear_test_dir()


func _small_match() -> NewGameSettings:
	var settings: NewGameSettings = NewGameSettings.new()
	settings.map_size = _app.map_sizes[0]
	settings.bot_count = 1
	settings.seed_text = "4711"
	return settings


func _session() -> GameSession:
	return _app.game().get("session")


# --- New game settings ---


func test_bots_fit_the_map_size() -> void:
	for size: MapSizePreset in _app.map_sizes:
		assert_gte(NewGameSettings.min_bots(size), 1, String(size.id))
		assert_eq(NewGameSettings.max_bots(size), size.max_players - 1, String(size.id))
		assert_gte(NewGameSettings.max_bots(size), NewGameSettings.min_bots(size))


func test_an_own_seed_is_used_and_anything_else_is_random() -> void:
	var settings: NewGameSettings = NewGameSettings.new()
	assert_false(settings.has_own_seed())
	assert_eq(settings.seed_or(99), 99)
	settings.seed_text = "  123456  "
	assert_true(settings.has_own_seed())
	assert_eq(settings.seed_or(99), 123456)
	settings.seed_text = "-7"
	assert_eq(settings.seed_or(99), -7)
	settings.seed_text = "meine Karte"
	assert_eq(settings.seed_or(99), 99, "text is no seed")


func test_players_are_the_human_and_the_bots() -> void:
	var settings: NewGameSettings = NewGameSettings.new()
	settings.bot_count = 3
	var players: Array[PlayerState] = settings.players()
	assert_eq(players.size(), 4)
	assert_false(players[0].is_bot)
	assert_eq(players[3].display_name, "Bot C")
	var ids: Dictionary[int, bool] = {}
	for player: PlayerState in players:
		ids[player.id] = true
	assert_eq(ids.size(), 4, "every player has their own id")


# --- Menu ---


func test_the_app_starts_in_the_menu_without_a_match() -> void:
	assert_true(_menu.visible)
	assert_null(_app.game())
	assert_eq(_menu.shown_page(), &"start")
	assert_false(_menu.is_continue_enabled(), "nothing to continue yet")


func test_the_menu_offers_every_choice_for_a_new_match() -> void:
	_menu.press("NewGameButton")
	assert_eq(_menu.shown_page(), &"new_game")
	assert_eq(_menu.choice_texts(), [
		"Karte: Mittel", "Gegner: 2 Bots", "Modus: Klassisch: Hauptstädte", "Schwierigkeit: Normal",
	] as Array[String])
	_menu.press("SizeButton")
	_menu.press("ModeButton")
	_menu.press("DifficultyButton")
	_menu.set_seed_text("77")
	var settings: NewGameSettings = _menu.settings()
	assert_eq(settings.map_size.id, &"large")
	assert_eq(settings.game_mode, GameMode.DOMINANCE)
	assert_eq(settings.difficulty, Difficulty.HARD)
	assert_eq(settings.seed_or(1), 77)
	_menu.press("NewGameBackButton")
	assert_eq(_menu.shown_page(), &"start")


func test_the_number_of_bots_stays_inside_what_the_map_takes() -> void:
	_menu.press("NewGameButton")
	for size_step: int in _app.map_sizes.size():
		var size: MapSizePreset = _menu.settings().map_size
		for _press: int in 12:
			assert_between(_menu.settings().bot_count, NewGameSettings.min_bots(size), NewGameSettings.max_bots(size))
			_menu.press("BotsButton")
		_menu.press("SizeButton")


# --- Starting and saving ---


func test_a_new_match_uses_what_was_chosen_and_is_saved_at_once() -> void:
	var settings: NewGameSettings = _small_match()
	settings.game_mode = GameMode.DOMINANCE
	settings.difficulty = Difficulty.EASY
	_app.start_new_match(settings)
	await wait_process_frames(2)
	assert_not_null(_app.game())
	assert_false(_menu.visible)
	var state: GameState = _session().state
	assert_eq(state.rng.get_seed(), 4711)
	assert_eq(state.map.radius, _app.map_sizes[0].map_radius(), "the land radius and the open sea around it")
	assert_eq(state.players.size(), 2)
	assert_eq(state.game_mode, GameMode.DOMINANCE)
	assert_eq(state.difficulty, Difficulty.EASY)
	assert_true(_app.store.exists(_app.current_save_name()))
	assert_eq(_app.store.list_saves().size(), 1)


func test_the_match_is_saved_when_the_humans_turn_begins() -> void:
	_app.start_new_match(_small_match())
	await wait_process_frames(2)
	var session: GameSession = _session()
	var human_id: int = _app.game().get("human_player_id")
	assert_true(session.submit(EndTurnCommand.create(human_id)))
	await wait_until(func() -> bool: return not session.state.current_player().is_bot, MAX_BOT_SECONDS)
	assert_eq(session.state.turn, 2)
	var saved: SaveLoadResult = _app.store.load_save(_app.current_save_name())
	assert_true(saved.is_ok())
	assert_eq(saved.session.state.turn, 2, "the save holds the turn that just began")


func test_going_back_to_the_menu_saves_and_lists_the_match() -> void:
	_app.start_new_match(_small_match())
	await wait_process_frames(2)
	var save_name: String = _app.current_save_name()
	_session().state.stockpile_of(1).add({&"gold": 77} as Dictionary[StringName, int])
	# The three lines open the game menu; its "Hauptmenü" leaves the match.
	(_app.game().get_node("%ResourceBar") as ResourceBar).menu_button().pressed.emit()
	var game_menu: GameMenu = _app.game().get_node("%GameMenu")
	assert_true(game_menu.is_open())
	game_menu.main_menu_pressed.emit()
	await wait_process_frames(2)
	assert_null(_app.game())
	assert_true(_menu.visible)
	assert_true(_menu.is_continue_enabled())
	assert_eq(_menu.continuable_save(), save_name)
	assert_eq(_menu.save_texts().size(), 1)
	assert_string_contains(_menu.save_texts()[0], "Runde 1 · Klein · 1 Bot · Klassisch · Normal")
	var saved: SaveLoadResult = _app.store.load_save(save_name)
	assert_eq(saved.session.state.stockpile_of(1).amount(&"gold"), 87, "saved as it was left")


func test_continue_picks_the_match_up_where_it_was_left() -> void:
	_app.start_new_match(_small_match())
	await wait_process_frames(2)
	var save_name: String = _app.current_save_name()
	var map_text: String = JSON.stringify(_session().state.map.to_dict())
	_app.back_to_menu()
	await wait_process_frames(2)
	_menu.press("ContinueButton")
	await wait_process_frames(2)
	assert_not_null(_app.game())
	assert_eq(_app.current_save_name(), save_name, "it keeps saving into the same save")
	assert_eq(JSON.stringify(_session().state.map.to_dict()), map_text)
	assert_eq(_app.store.list_saves().size(), 1)


func test_several_matches_are_kept_and_any_can_be_loaded() -> void:
	_app.start_new_match(_small_match())
	await wait_process_frames(2)
	var first: String = _app.current_save_name()
	_app.back_to_menu()
	await wait_process_frames(2)
	var other: NewGameSettings = _small_match()
	other.seed_text = "9999"
	_app.start_new_match(other)
	await wait_process_frames(2)
	var second: String = _app.current_save_name()
	assert_ne(first, second)
	_app.back_to_menu()
	await wait_process_frames(2)
	assert_eq(_menu.save_texts().size(), 2)
	_menu.load_pressed.emit(first)
	await wait_process_frames(2)
	assert_eq(_session().state.rng.get_seed(), 4711)
	assert_eq(_app.current_save_name(), first)


func test_a_match_can_be_deleted_from_the_list() -> void:
	_app.start_new_match(_small_match())
	await wait_process_frames(2)
	var save_name: String = _app.current_save_name()
	_app.back_to_menu()
	await wait_process_frames(2)
	_menu.press("SavesButton")
	assert_eq(_menu.shown_page(), &"saves")
	_menu.delete_pressed.emit(save_name)
	assert_false(_app.store.exists(save_name))
	assert_eq(_menu.save_texts().size(), 0)
	assert_false(_menu.is_continue_enabled())
	assert_eq(_menu.shown_page(), &"start", "an empty list sends the player back")


func test_a_finished_match_is_listed_but_not_continued() -> void:
	_app.start_new_match(_small_match())
	await wait_process_frames(2)
	var state: GameState = _session().state
	state.is_over = true
	state.winner_id = 1
	_app.back_to_menu()
	await wait_process_frames(2)
	assert_false(_menu.is_continue_enabled())
	assert_string_contains(_menu.save_texts()[0], "gewonnen")


func test_a_damaged_save_is_listed_and_can_only_be_deleted() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var file: FileAccess = FileAccess.open(_app.store.path_for("partie_kaputt"), FileAccess.WRITE)
	file.store_string("not a save")
	file.close()
	_menu.show_saves(_app.store.summaries())
	assert_eq(_menu.save_texts(), ["partie_kaputt · nicht lesbar"] as Array[String])
	assert_false(_menu.is_continue_enabled())
	_app.load_match("partie_kaputt")
	assert_null(_app.game(), "the app stays in the menu")
	assert_push_warning("cannot be loaded")
	_app.delete_match("partie_kaputt")
	assert_eq(_menu.save_texts().size(), 0)


func test_the_end_of_a_match_leads_back_to_the_menu() -> void:
	_app.start_new_match(_small_match())
	await wait_process_frames(2)
	(_app.game().get_node("%MatchEndDialog") as MatchEndDialog).new_match_pressed.emit()
	await wait_process_frames(2)
	assert_null(_app.game())
	assert_true(_menu.visible)


# --- Store ---


func test_summaries_are_listed_newest_first_and_old_ones_are_pruned() -> void:
	var store: SaveStore = _app.store
	var session: GameSession = GameSession.start(1, _small_match().players(), 3)
	for i: int in 4:
		assert_eq(store.save("partie_%d" % i, session), OK)
	var all: Array[SaveSummary] = store.summaries()
	assert_eq(all.size(), 4)
	for i: int in range(1, all.size()):
		assert_gte(all[i - 1].saved_at_unix, all[i].saved_at_unix)
	assert_eq(all[0].turn, 1)
	assert_eq(all[0].bot_count, 1)
	assert_eq(all[0].map_radius, 3)
	assert_eq(store.prune(3), 1)
	assert_eq(store.list_saves().size(), 3)
	assert_eq(store.prune(10), 0)
