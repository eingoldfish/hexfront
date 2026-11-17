extends GutTest
## The dialog around a battle the human takes part in (ADR 0012).

const DIALOG_SCENE: PackedScene = preload("res://src/view/ui/battle_dialog.tscn")
const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
## Roughly 48 dp on a typical phone after the canvas stretch (CLAUDE.md touch targets).
const MIN_TOUCH_HEIGHT: float = 80.0

var _dialog: BattleDialog


func before_each() -> void:
	_dialog = DIALOG_SCENE.instantiate()
	add_child_autofree(_dialog)


func _label(node_name: String) -> Label:
	return _dialog.get_node("%" + node_name)


func _button(node_name: String) -> Button:
	return _dialog.get_node("%" + node_name)


func _resolved(outcome: StringName, attacker_owner: int, attacker_lost: int, defender_lost: int) -> BattleResolvedEvent:
	var event: BattleResolvedEvent = BattleResolvedEvent.new()
	event.outcome = outcome
	event.attacker_owner_id = attacker_owner
	event.defender_owner_id = OTHER if attacker_owner == ME else ME
	event.attacker_figures_lost = attacker_lost
	event.defender_figures_lost = defender_lost
	return event


func test_closed_until_a_battle_begins() -> void:
	assert_false(_dialog.is_open())


func test_choice_names_both_armies_with_their_troops() -> void:
	var state: GameState = BattleTestWorld.with_battle(1, [&"infantry", &"cavalry"], [&"artillery"])
	_dialog.show_choice(state, ME)
	assert_true(_dialog.is_open())
	assert_eq(_label("BattleTitle").text, "Du greifst an")
	var units: UnitCatalog = state.rules.units
	var attacker_text: String = _label("AttackerLabel").text
	assert_string_contains(attacker_text, "Player")
	assert_string_contains(attacker_text, "%s 8" % units.find(&"infantry").display_name)
	assert_string_contains(attacker_text, "%s 5" % units.find(&"cavalry").display_name)
	assert_string_contains(_label("DefenderLabel").text, "%s 2" % units.find(&"artillery").display_name)
	assert_true(_button("ComputeButton").visible)
	assert_false(_button("ContinueButton").visible)


func test_choice_tells_the_defender_they_are_attacked() -> void:
	var state: GameState = BattleTestWorld.with_battle(1, [&"infantry"], [&"artillery"])
	_dialog.show_choice(state, OTHER)
	assert_eq(_label("BattleTitle").text, "Du wirst angegriffen")


func test_play_button_only_reports_the_choice() -> void:
	var state: GameState = BattleTestWorld.with_battle(1, [&"infantry"], [&"artillery"])
	var before: Dictionary = state.to_dict()
	_dialog.show_choice(state, ME)
	assert_true(_button("PlayButton").visible)
	assert_false(_button("PlayButton").disabled)
	watch_signals(_dialog)
	_button("PlayButton").pressed.emit()
	assert_signal_emitted(_dialog, "play_chosen")
	assert_eq(state.to_dict(), before, "the dialog never changes the game")


func test_dialog_makes_room_for_the_battle_without_saying_it_was_read() -> void:
	var state: GameState = BattleTestWorld.with_battle(1, [&"infantry"], [&"artillery"])
	_dialog.show_choice(state, ME)
	watch_signals(_dialog)
	_dialog.hide_for_battle()
	assert_false(_dialog.is_open())
	assert_signal_not_emitted(_dialog, "closed")


func test_compute_button_only_reports_the_choice() -> void:
	var state: GameState = BattleTestWorld.with_battle(1, [&"infantry"], [&"artillery"])
	var before: Dictionary = state.to_dict()
	_dialog.show_choice(state, ME)
	watch_signals(_dialog)
	_button("ComputeButton").pressed.emit()
	assert_signal_emitted(_dialog, "compute_chosen")
	assert_eq(state.to_dict(), before, "the dialog never changes the game")
	assert_true(_dialog.is_open(), "stays open until the result is shown and read")


func test_result_is_told_from_the_humans_side() -> void:
	_dialog.show_result(_resolved(BattleOutcome.ATTACKER_WON, ME, 3, 8), ME)
	assert_eq(_label("BattleTitle").text, "Sieg")
	assert_string_contains(_label("ResultLabel").text, "Eigene Verluste: 3")
	assert_string_contains(_label("ResultLabel").text, "Verluste des Gegners: 8")
	_dialog.show_result(_resolved(BattleOutcome.ATTACKER_WON, OTHER, 3, 8), ME)
	assert_eq(_label("BattleTitle").text, "Niederlage")
	assert_string_contains(_label("ResultLabel").text, "Eigene Verluste: 8")


func test_every_outcome_has_a_title_for_both_sides() -> void:
	assert_eq(BattleDialog.result_title(BattleOutcome.DEFENDER_WON, true), "Niederlage")
	assert_eq(BattleDialog.result_title(BattleOutcome.DEFENDER_WON, false), "Sieg")
	assert_eq(BattleDialog.result_title(BattleOutcome.ATTACKER_RETREATED, true), "Rückzug")
	assert_eq(BattleDialog.result_title(BattleOutcome.ATTACKER_RETREATED, false), "Angriff abgewehrt")


func test_continue_closes_the_dialog() -> void:
	_dialog.show_result(_resolved(BattleOutcome.ATTACKER_WON, ME, 0, 2), ME)
	assert_false(_button("ComputeButton").visible)
	watch_signals(_dialog)
	_button("ContinueButton").pressed.emit()
	assert_false(_dialog.is_open())
	assert_signal_emitted(_dialog, "closed")


func test_buttons_are_big_enough_to_touch() -> void:
	for node_name: String in ["PlayButton", "ComputeButton", "ContinueButton"]:
		assert_gte(_button(node_name).custom_minimum_size.y, MIN_TOUCH_HEIGHT, node_name)
