extends GutTest
## The menu behind the three lines: the round, the way to the main menu and the debug page.

## Roughly 48 dp on a typical phone after the canvas stretch (CLAUDE.md touch targets).
const MIN_TOUCH_HEIGHT: float = 80.0

var _menu: GameMenu
var _state: GameState


func before_each() -> void:
	_menu = GameMenu.new()
	add_child_autofree(_menu)
	_state = GameState.new_game(1, [
		PlayerState.create(1, "Spieler", false), PlayerState.create(2, "Bot A", true),
	] as Array[PlayerState], 3)


func test_the_menu_shows_the_round_and_whose_turn_it_is() -> void:
	assert_false(_menu.is_open())
	_menu.show_for(_state)
	assert_true(_menu.is_open())
	assert_eq(_menu.round_label_text(), "Runde 1 · Spieler")
	EndTurnCommand.create(1).apply(_state)
	_menu.show_for(_state)
	assert_eq(_menu.round_label_text(), "Runde 1 · Bot A")


func test_main_menu_closes_and_reports() -> void:
	_menu.show_for(_state)
	watch_signals(_menu)
	var buttons: Array[Node] = _menu.find_children("", "Button", true, false)
	var main_menu: Button = buttons.filter(func(b: Node) -> bool: return (b as Button).text == "Hauptmenü")[0]
	main_menu.pressed.emit()
	assert_signal_emitted(_menu, "main_menu_pressed")
	assert_false(_menu.is_open())


func test_debug_page_switches_every_debug_aid() -> void:
	_menu.show_for(_state)
	assert_false(_menu.is_debug_page_open())
	_menu.press_debug()
	assert_true(_menu.is_debug_page_open())
	watch_signals(_menu)
	var signals: Dictionary[String, String] = {
		GameMenu.STATUS_TEXT: "status_toggled",
		GameMenu.REVEAL_TEXT: "reveal_map_toggled",
		GameMenu.FREE_MOVE_TEXT: "free_move_toggled",
		GameMenu.RESOURCES_TEXT: "unlimited_resources_toggled",
		GameMenu.CAMERA_TEXT: "camera_sliders_toggled",
		GameMenu.GAPS_TEXT: "tile_gaps_toggled",
		GameMenu.FOREST_TEXT: "forest_sliders_toggled",
	}
	for text: String in signals:
		var toggle: Button = _menu.debug_toggle(text)
		assert_eq(toggle.text, "%s: aus" % text)
		assert_gte(toggle.custom_minimum_size.y, MIN_TOUCH_HEIGHT, "big enough for a thumb")
		toggle.button_pressed = true
		assert_signal_emitted_with_parameters(_menu, signals[text], [true])
		assert_eq(toggle.text, "%s: an" % text)
		toggle.button_pressed = false
		assert_signal_emitted_with_parameters(_menu, signals[text], [false])


func test_switches_keep_their_state_while_the_menu_is_closed() -> void:
	_menu.show_for(_state)
	_menu.press_debug()
	_menu.debug_toggle(GameMenu.REVEAL_TEXT).button_pressed = true
	_menu.close()
	_menu.show_for(_state)
	assert_false(_menu.is_debug_page_open(), "opens on its first page")
	assert_true(_menu.debug_toggle(GameMenu.REVEAL_TEXT).button_pressed)


func test_the_menu_never_changes_the_game() -> void:
	var before: Dictionary = _state.to_dict()
	_menu.show_for(_state)
	_menu.press_debug()
	_menu.debug_toggle(GameMenu.FREE_MOVE_TEXT).button_pressed = true
	assert_eq(_state.to_dict(), before)


func test_the_graphics_page_holds_the_switches_it_is_given() -> void:
	_menu.add_graphics_toggle(&"shadows", "Schatten", true)
	_menu.add_graphics_toggle(&"wind", "Wind", false)
	_menu.show_for(_state)
	assert_false(_menu.is_graphics_page_open())
	_menu.press_debug()
	_menu.press_graphics()
	assert_true(_menu.is_graphics_page_open())
	assert_false(_menu.is_debug_page_open())
	var shadows: Button = _menu.graphics_toggle(&"shadows")
	var wind: Button = _menu.graphics_toggle(&"wind")
	assert_eq(shadows.text, "Schatten: an", "it starts as it was added")
	assert_true(shadows.button_pressed)
	assert_eq(wind.text, "Wind: aus")
	assert_gte(shadows.custom_minimum_size.y, MIN_TOUCH_HEIGHT, "big enough for a thumb")
	watch_signals(_menu)
	shadows.button_pressed = false
	assert_signal_emitted_with_parameters(_menu, "graphics_toggled", [&"shadows", false])
	assert_eq(shadows.text, "Schatten: aus")
	wind.button_pressed = true
	assert_signal_emitted_with_parameters(_menu, "graphics_toggled", [&"wind", true])
	assert_null(_menu.graphics_toggle(&"unknown"))
