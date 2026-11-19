extends GutTest
## The screen that ends a match (ADR 0023).

const ME: int = 1
const BOT: int = 2

var _state: GameState
var _dialog: MatchEndDialog


func before_each() -> void:
	_state = GameState.new()
	_state.players = [PlayerState.create(ME, "Spieler", false), PlayerState.create(BOT, "Bot A", true)] as Array[PlayerState]
	_state.turn = 14
	_dialog = MatchEndDialog.new()
	add_child_autofree(_dialog)


func test_the_dialog_stays_shut_while_the_match_goes_on() -> void:
	_dialog.show_for(_state, ME)
	assert_false(_dialog.is_open())


func test_victory_names_what_was_achieved_in_the_mode() -> void:
	_state.is_over = true
	_state.winner_id = ME
	_dialog.show_for(_state, ME)
	assert_true(_dialog.is_open())
	assert_eq(_dialog.title(), "Sieg")
	assert_eq(_dialog.text(), "Du hältst die Hauptstädte aller Gegner. · Runde 14")
	_state.game_mode = GameMode.DOMINANCE
	assert_eq(MatchEndDialog.reason_text(_state, ME), "Du hast alle Städte deiner Gegner eingenommen. · Runde 14")


func test_defeat_names_the_winner_or_the_lost_city() -> void:
	_state.is_over = true
	_state.winner_id = BOT
	_dialog.show_for(_state, ME)
	assert_eq(_dialog.title(), "Niederlage")
	assert_eq(_dialog.text(), "Bot A hat die Partie gewonnen. · Runde 14")
	_state.winner_id = Victory.NO_WINNER
	assert_eq(MatchEndDialog.title_text(_state, ME), "Niederlage")
	assert_eq(MatchEndDialog.reason_text(_state, ME), "Du hast deine letzte Stadt verloren. · Runde 14")


func test_the_button_asks_for_a_new_match() -> void:
	_state.is_over = true
	_dialog.show_for(_state, ME)
	watch_signals(_dialog)
	(_dialog.find_children("", "Button", true, false)[0] as Button).pressed.emit()
	assert_signal_emitted(_dialog, "new_match_pressed")
