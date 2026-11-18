extends GutTest
## The list of an army's troops and the HUD buttons that go with it (ADR 0020).

const ME: int = BattleTestWorld.ME

var _state: GameState
var _army: Army
var _dialog: ArmyDialog


func before_each() -> void:
	_state = BattleTestWorld.state()
	_army = BattleTestWorld.army(_state, ME, Vector2i.ZERO, [&"infantry", &"cavalry", &"artillery"])
	_army.units[0].figures = 6
	_dialog = ArmyDialog.new()
	add_child_autofree(_dialog)


func test_the_dialog_lists_every_troop_with_its_figures() -> void:
	assert_false(_dialog.is_open())
	_dialog.show_for(_state, _army)
	assert_true(_dialog.is_open())
	assert_eq(_dialog.unit_texts(), ["Infanterie 6/8", "Kavallerie 5/5", "Artillerie 2/2"] as Array[String])
	assert_eq(_dialog.chosen().size(), 0)
	assert_false(_dialog.is_move_enabled(), "nothing chosen yet")


func test_chosen_troops_are_sent_off() -> void:
	_dialog.show_for(_state, _army)
	_dialog.toggle_unit(2)
	_dialog.toggle_unit(0)
	assert_eq(_dialog.chosen(), [0, 2] as Array[int])
	assert_true(_dialog.is_move_enabled())
	watch_signals(_dialog)
	_dialog.press_move()
	assert_signal_emitted_with_parameters(_dialog, "move_chosen", [[0, 2] as Array[int]])
	assert_false(_dialog.is_open(), "the map shows where they can go")


func test_a_troop_can_be_let_go_again() -> void:
	_dialog.show_for(_state, _army)
	_dialog.toggle_unit(1)
	_dialog.toggle_unit(1)
	assert_eq(_dialog.chosen().size(), 0)


func test_disbanding_asks_once_more() -> void:
	_dialog.show_for(_state, _army)
	_dialog.toggle_unit(1)
	watch_signals(_dialog)
	_dialog.press_disband()
	assert_signal_not_emitted(_dialog, "disband_chosen")
	assert_eq(_dialog.disband_text(), ArmyDialog.DISBAND_CONFIRM_TEXT)
	_dialog.press_disband()
	assert_signal_emitted_with_parameters(_dialog, "disband_chosen", [_army.id, [1] as Array[int]])
	assert_false(_dialog.is_open())


func test_changing_the_choice_takes_the_confirmation_back() -> void:
	_dialog.show_for(_state, _army)
	_dialog.toggle_unit(1)
	_dialog.press_disband()
	_dialog.toggle_unit(0)
	assert_eq(_dialog.disband_text(), ArmyDialog.DISBAND_TEXT)
	watch_signals(_dialog)
	_dialog.press_disband()
	assert_signal_not_emitted(_dialog, "disband_chosen")


func test_opening_again_starts_without_a_choice() -> void:
	_dialog.show_for(_state, _army)
	_dialog.toggle_unit(0)
	_dialog.close()
	_dialog.show_for(_state, _army)
	assert_eq(_dialog.chosen().size(), 0)


func test_hud_shows_army_and_refill_only_when_told() -> void:
	var hud: TurnHud = (load("res://src/view/ui/turn_hud.tscn") as PackedScene).instantiate()
	add_child_autofree(hud)
	assert_false(hud.is_army_available())
	assert_false(hud.is_refill_available())
	hud.set_army_available(true)
	hud.set_refill(true, "2 Gold, 2 Nahrung", true)
	assert_true(hud.is_army_available())
	assert_true(hud.is_refill_available())
	assert_eq(hud.refill_text(), "Auffüllen · 2 Gold, 2 Nahrung")
	watch_signals(hud)
	(hud.get_node("%ArmyButton") as Button).pressed.emit()
	(hud.get_node("%RefillButton") as Button).pressed.emit()
	assert_signal_emitted(hud, "army_pressed")
	assert_signal_emitted(hud, "refill_pressed")
	hud.set_refill(false)
	assert_false(hud.is_refill_available())
