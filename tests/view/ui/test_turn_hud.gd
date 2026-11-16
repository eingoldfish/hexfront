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


func test_shows_round_and_player_and_enables_button_on_human_turn() -> void:
	_hud.show_state(_state, 1)
	assert_eq((_hud.get_node("%TurnLabel") as Label).text, "Runde 1 · Spieler")
	assert_true(_hud.is_end_turn_enabled())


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
