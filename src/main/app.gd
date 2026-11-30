class_name App
extends Node
## Entry point of the game: the main menu, and the match the player starts or continues from
## it (ADR 0023, questions D and E).
##
## Every match has its own save. It is written whenever the human's turn begins, when the
## match ends, when the player goes back to the menu and when the app is sent to the
## background, so "Fortsetzen" always finds the match where it was left.

const SAVE_PREFIX: String = "partie_"
## Older saves beyond this many are deleted when a new match starts.
const MAX_SAVES: int = 20

@export var game_scene: PackedScene
## Where saves go; tests point this somewhere else.
var store: SaveStore = SaveStore.new()

var _game: Node
var _save_name: String = ""

@onready var _menu: MainMenu = %MainMenu


func _ready() -> void:
	_menu.continue_pressed.connect(func() -> void: load_match(_menu.continuable_save()))
	_menu.load_pressed.connect(load_match)
	_menu.delete_pressed.connect(delete_match)
	_menu.new_game_pressed.connect(start_new_match)
	_show_menu()


func _notification(what: int) -> void:
	# The phone may kill the app in the background without telling it again.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		save_match()


## The match being played, or null while the menu is shown.
func game() -> Node:
	return _game


func current_save_name() -> String:
	return _save_name


## Starts a new match with what the player chose and gives it its own save.
func start_new_match(settings: NewGameSettings) -> void:
	var seed_value: int = settings.seed_or(_random_seed())
	var map_radius: int = MapGenSettings.load_default().map_radius(settings.land_radius)
	var session: GameSession = GameSession.start(
		seed_value, settings.players(), map_radius, null, settings.game_mode, settings.difficulty, settings.map_type
	)
	_save_name = _new_save_name()
	_open(session)
	save_match()
	store.prune(MAX_SAVES)


## Continues a saved match. Stays in the menu if the save cannot be read.
func load_match(save_name: String) -> void:
	var result: SaveLoadResult = store.load_save(save_name)
	if not result.is_ok():
		push_warning("App: save '%s' cannot be loaded: %s" % [save_name, result.message])
		_show_menu()
		return
	_save_name = save_name
	_open(result.session)


func delete_match(save_name: String) -> void:
	store.delete(save_name)
	_menu.show_saves(store.summaries())


## Writes the running match to its save. Does nothing in the menu.
func save_match() -> void:
	if _game == null or _save_name == "":
		return
	var session: GameSession = _game.get("session")
	var error: Error = store.save(_save_name, session)
	if error != OK:
		push_warning("App: saving '%s' failed (error %d)" % [_save_name, error])


## Leaves the match for the menu; the match is saved first.
func back_to_menu() -> void:
	save_match()
	if _game != null:
		_game.queue_free()
		_game = null
	_save_name = ""
	_show_menu()


func _open(session: GameSession) -> void:
	if _game != null:
		_game.queue_free()
	_game = game_scene.instantiate()
	_game.set("session_to_play", session)
	add_child(_game)
	_game.connect(&"menu_requested", back_to_menu)
	session.command_applied.connect(_on_command_applied)
	_menu.visible = false


## Saves at the moments worth keeping: the human's turn begins, or the match is decided.
func _on_command_applied(_command: Command, events: Array[GameEvent]) -> void:
	if _game == null:
		return
	var session: GameSession = _game.get("session")
	for event: GameEvent in events:
		var is_humans_turn: bool = event is TurnStartedEvent and not session.state.current_player().is_bot
		if is_humans_turn or session.state.is_over:
			save_match()
			return


func _show_menu() -> void:
	_menu.show_saves(store.summaries())
	_menu.visible = true


## A name no other save has: the time it was started, counted up if taken.
func _new_save_name() -> String:
	var base: String = "%s%d" % [SAVE_PREFIX, int(Time.get_unix_time_from_system())]
	var candidate: String = base
	var counter: int = 2
	while store.exists(candidate):
		candidate = "%s_%d" % [base, counter]
		counter += 1
	return candidate


## Clock time is fine here: src/main is outside the simulation, and the seed is shown in the
## debug overlay so any map can be reproduced.
static func _random_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()
