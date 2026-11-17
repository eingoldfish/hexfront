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


func _battle_event(winner_id: int, retreated: bool) -> BattleResolvedEvent:
	var event: BattleResolvedEvent = BattleResolvedEvent.new()
	event.attacker_owner_id = 1
	event.defender_owner_id = 2
	event.winner_id = winner_id
	event.attacker_retreated = retreated
	event.attacker_figures_lost = 4
	event.defender_figures_lost = 9
	return event


func test_battle_report_is_told_from_the_viewers_side() -> void:
	assert_eq(TurnHud.battle_report_text(_battle_event(1, false), 1), "Sieg! Eigene Verluste: 4 Figuren · Verluste des Gegners: 9 Figuren")
	assert_string_starts_with(TurnHud.battle_report_text(_battle_event(2, false), 1), "Niederlage!")
	assert_eq(TurnHud.battle_report_text(_battle_event(2, false), 2), "Sieg! Eigene Verluste: 9 Figuren · Verluste des Gegners: 4 Figuren")
	assert_string_starts_with(TurnHud.battle_report_text(_battle_event(2, true), 1), "Rückzug!")
	assert_string_starts_with(TurnHud.battle_report_text(_battle_event(2, true), 2), "Angriff abgewehrt!")
	assert_eq(TurnHud.battle_report_text(_battle_event(1, false), 3), "", "other players' battles are not reported")


func test_battle_report_shows_up_and_does_not_block_touches() -> void:
	assert_eq(_hud.report_text(), "")
	_hud.show_battle_report(_battle_event(1, false), 3)
	assert_eq(_hud.report_text(), "", "nothing for a bystander")
	_hud.show_battle_report(_battle_event(1, false), 1)
	assert_string_starts_with(_hud.report_text(), "Sieg!")
	assert_eq((_hud.get_node("%ReportPanel") as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)
