extends GutTest

const HUD_SCENE: PackedScene = preload("res://src/view/ui/turn_hud.tscn")
const MAP_RADIUS: int = 3
## Roughly 48 dp on a typical phone after the canvas stretch (CLAUDE.md touch targets).
const MIN_TOUCH_HEIGHT: float = 80.0

var _hud: TurnHud
var _state: GameState


func before_each() -> void:
	_hud = HUD_SCENE.instantiate()
	add_child_autofree(_hud)
	_state = GameState.new_game(1, [
		PlayerState.create(1, "Spieler", false), PlayerState.create(2, "Bot A", true),
	] as Array[PlayerState], MAP_RADIUS)


func test_end_turn_works_on_the_human_turn_and_has_no_round_label() -> void:
	_hud.show_state(_state, 1)
	assert_true(_hud.is_end_turn_enabled())
	assert_true(_hud.is_end_turn_shown())
	assert_eq(_hud.find_children("", "Label", true, false).filter(func(l: Node) -> bool: return (l as Label).visible).size(), 0, "the round is shown in the game menu")


func test_the_bar_sits_at_the_bottom_centre_and_grows_to_both_sides() -> void:
	var margin: Control = _hud.get_node("Margin")
	assert_eq(margin.anchor_left, 0.5)
	assert_eq(margin.anchor_right, 0.5)
	assert_eq(margin.anchor_top, 1.0)
	assert_eq(margin.grow_horizontal, Control.GROW_DIRECTION_BOTH)


func test_the_bar_tells_what_is_researched() -> void:
	var state: GameState = BattleTestWorld.state()
	state.add_city(Vector2i.ZERO, BattleTestWorld.ME, true)
	state.stockpile_of(BattleTestWorld.ME).add({&"gold": 50} as Dictionary[StringName, int])
	_hud.show_state(state, BattleTestWorld.ME)
	assert_eq(_hud.research_button_text(), "Forschung wählen")
	StartResearchCommand.create(BattleTestWorld.ME, &"horsemanship").apply(state)
	_hud.show_state(state, BattleTestWorld.ME)
	assert_eq(_hud.research_button_text(), "Forschung: Reiterei · noch 1 Runde")
	watch_signals(_hud)
	(_hud.get_node("%ResearchButton") as Button).pressed.emit()
	assert_signal_emitted(_hud, "research_pressed")


func test_button_disabled_during_bot_turn() -> void:
	EndTurnCommand.create(1).apply(_state)
	_hud.show_state(_state, 1)
	assert_false(_hud.is_end_turn_enabled())


func test_button_is_a_big_enough_touch_target() -> void:
	var button: Button = _hud.get_node("%EndTurnButton")
	assert_true(button.custom_minimum_size.y >= MIN_TOUCH_HEIGHT)


func test_pressing_emits_signal_only() -> void:
	watch_signals(_hud)
	(_hud.get_node("%EndTurnButton") as Button).pressed.emit()
	assert_signal_emitted(_hud, "end_turn_pressed")
	assert_eq(_state.turn, 1, "the HUD never changes the game itself")


func test_hud_does_not_block_map_input_outside_its_panel() -> void:
	assert_eq(_hud.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq((_hud.get_node("Margin") as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_build_road_button_only_when_available() -> void:
	assert_false(_hud.is_build_road_available())
	_hud.set_build_road_available(true)
	assert_true(_hud.is_build_road_available())
	assert_true((_hud.get_node("%BuildRoadButton") as Button).custom_minimum_size.y >= MIN_TOUCH_HEIGHT)
	watch_signals(_hud)
	(_hud.get_node("%BuildRoadButton") as Button).pressed.emit()
	assert_signal_emitted(_hud, "build_road_pressed")


# --- The selected army (ADR 0020) ---


func _army_state() -> Army:
	_state = BattleTestWorld.state()
	var army: Army = BattleTestWorld.army(_state, BattleTestWorld.ME, Vector2i.ZERO, [&"infantry", &"cavalry", &"artillery"])
	army.units[0].figures = 6
	return army


func test_the_bar_lists_every_troop_of_the_army_instead_of_end_turn() -> void:
	var army: Army = _army_state()
	assert_false(_hud.is_army_shown())
	_hud.show_army(_state, army, [] as Array[int])
	assert_true(_hud.is_army_shown())
	assert_eq(_hud.unit_texts(), ["Infanterie 6/8", "Kavallerie 5/5", "Artillerie 2/2"] as Array[String])
	assert_eq(_hud.chosen().size(), 0)
	assert_false(_hud.is_end_turn_shown(), "no end turn while an army is selected")
	assert_false((_hud.get_node("%ResearchButton") as Button).visible)
	_hud.hide_army()
	assert_false(_hud.is_army_shown())
	assert_true(_hud.is_end_turn_shown())


func test_tapping_troops_reports_the_choice_at_once() -> void:
	var army: Army = _army_state()
	_hud.show_army(_state, army, [] as Array[int])
	watch_signals(_hud)
	_hud.toggle_unit(2)
	assert_signal_emitted_with_parameters(_hud, "subset_changed", [[2] as Array[int]])
	_hud.toggle_unit(0)
	assert_signal_emitted_with_parameters(_hud, "subset_changed", [[0, 2] as Array[int]])
	_hud.toggle_unit(2)
	_hud.toggle_unit(0)
	assert_signal_emitted_with_parameters(_hud, "subset_changed", [[] as Array[int]])


func test_showing_the_army_again_keeps_the_choice_it_is_given() -> void:
	var army: Army = _army_state()
	_hud.show_army(_state, army, [1] as Array[int])
	assert_eq(_hud.chosen(), [1] as Array[int])
	watch_signals(_hud)
	_hud.show_army(_state, army, [] as Array[int])
	assert_eq(_hud.chosen().size(), 0)
	assert_signal_not_emitted(_hud, "subset_changed", "only the player's taps are reported")


func test_disbanding_asks_once_more() -> void:
	var army: Army = _army_state()
	_hud.show_army(_state, army, [] as Array[int])
	assert_false(_hud.is_disband_enabled(), "nothing chosen yet")
	_hud.toggle_unit(1)
	assert_true(_hud.is_disband_enabled())
	watch_signals(_hud)
	_hud.press_disband()
	assert_signal_not_emitted(_hud, "disband_chosen")
	assert_eq(_hud.disband_text(), TurnHud.DISBAND_CONFIRM_TEXT)
	_hud.press_disband()
	assert_signal_emitted_with_parameters(_hud, "disband_chosen", [army.id, [1] as Array[int]])


func test_changing_the_choice_takes_the_confirmation_back() -> void:
	var army: Army = _army_state()
	_hud.show_army(_state, army, [] as Array[int])
	_hud.toggle_unit(1)
	_hud.press_disband()
	_hud.toggle_unit(0)
	assert_eq(_hud.disband_text(), TurnHud.DISBAND_TEXT)
	watch_signals(_hud)
	_hud.press_disband()
	assert_signal_not_emitted(_hud, "disband_chosen")


func test_refill_and_close_only_with_an_army() -> void:
	var army: Army = _army_state()
	assert_false(_hud.is_refill_available())
	_hud.show_army(_state, army, [] as Array[int])
	_hud.set_refill(true, "2 Gold, 2 Nahrung", true)
	assert_true(_hud.is_refill_available())
	assert_eq(_hud.refill_text(), "Auffüllen · 2 Gold, 2 Nahrung")
	watch_signals(_hud)
	(_hud.get_node("%RefillButton") as Button).pressed.emit()
	(_hud.get_node("%CloseButton") as Button).pressed.emit()
	assert_signal_emitted(_hud, "refill_pressed")
	assert_signal_emitted(_hud, "deselect_pressed")
	_hud.hide_army()
	assert_false(_hud.is_refill_available())
	assert_false(_hud.is_build_road_available())


func test_every_button_of_the_bar_is_a_big_enough_touch_target() -> void:
	var army: Army = _army_state()
	_hud.show_army(_state, army, [] as Array[int])
	for node: Node in _hud.find_children("", "Button", true, false):
		assert_gte((node as Button).custom_minimum_size.y, MIN_TOUCH_HEIGHT, (node as Button).text)



# --- Ranged strikes (ADR 0028, J) ---


func test_the_fire_button_shows_its_state_and_signals() -> void:
	var army: Army = _state.armies_of(1)[0]
	_hud.show_army(_state, army, [] as Array[int])
	_hud.set_strike(false)
	assert_eq(_hud.strike_text(), "", "hidden for an army without guns")
	_hud.set_strike(true, false, "Hat geschossen")
	assert_eq(_hud.strike_text(), "Hat geschossen")
	assert_false(_hud.is_strike_ready())
	_hud.set_strike(true, true)
	assert_eq(_hud.strike_text(), TurnHud.STRIKE_TEXT)
	assert_true(_hud.is_strike_ready())
	watch_signals(_hud)
	_hud.press_strike()
	assert_signal_emitted(_hud, "strike_pressed")
	_hud.hide_army()
	assert_eq(_hud.strike_text(), "", "gone with the army bar")


func test_a_notice_shows_and_goes_away() -> void:
	_hud.show_notice("Beschuss: Der Gegner verliert 3 Figuren.")
	assert_eq(_hud.notice_text(), "Beschuss: Der Gegner verliert 3 Figuren.")
	await wait_seconds(TurnHud.NOTICE_SECONDS + 0.6)
	assert_eq(_hud.notice_text(), "")
