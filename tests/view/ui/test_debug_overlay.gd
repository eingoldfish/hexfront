extends GutTest

## Tiny map keeps these tests fast; the map itself is tested in tests/sim/map/.
const MAP_RADIUS: int = 3

const OVERLAY_SCENE: PackedScene = preload("res://src/view/ui/debug_overlay.tscn")
const SCREEN: Vector2i = Vector2i(2400, 1080)


func _session() -> GameSession:
	return GameSession.start(123456789, [
		PlayerState.create(1, "Player", false),
		PlayerState.create(2, "Bot A", true),
	] as Array[PlayerState], MAP_RADIUS)


func _overlay() -> DebugOverlay:
	var overlay: DebugOverlay = OVERLAY_SCENE.instantiate()
	add_child_autofree(overlay)
	return overlay


func _label_text(overlay: DebugOverlay) -> String:
	return (overlay.get_node("%InfoLabel") as Label).text


func test_text_without_session_shows_placeholders() -> void:
	var text: String = DebugOverlay.build_text(58, null, false, Vector2i.ZERO, SCREEN, "build")
	assert_string_contains(text, "FPS 58 · 2400x1080")
	assert_string_contains(text, "Seed – · Turn –")
	assert_string_contains(text, "Hex –")
	assert_string_contains(text, "build")


func test_text_with_session_and_hex() -> void:
	var text: String = DebugOverlay.build_text(60, _session(), true, Vector2i(3, -2), SCREEN, "build")
	assert_string_contains(text, "Seed 123456789 · Turn 1 · Player 1 Player")
	assert_string_contains(text, "Hex q=3 r=-2")


func test_bot_is_marked() -> void:
	var session: GameSession = _session()
	session.submit(EndTurnCommand.create(1))
	var text: String = DebugOverlay.build_text(60, session, false, Vector2i.ZERO, SCREEN, "")
	assert_string_contains(text, "Player 2 Bot A (bot)")


func test_build_info_line() -> void:
	var line: String = DebugOverlay.build_info_line(
		"0.1.0", {"major": 4, "minor": 7, "patch": 2}, "mobile", "vulkan"
	)
	assert_eq(line, "Hexfront 0.1.0 · Godot 4.7.2 · mobile/vulkan")


func test_scene_updates_when_a_command_is_applied() -> void:
	var overlay: DebugOverlay = _overlay()
	var session: GameSession = _session()
	overlay.bind_session(session)
	assert_string_contains(_label_text(overlay), "Turn 1 · Player 1")
	session.submit(EndTurnCommand.create(1))
	assert_string_contains(_label_text(overlay), "Turn 1 · Player 2")


func test_overlay_never_changes_the_game_state() -> void:
	var overlay: DebugOverlay = _overlay()
	var session: GameSession = _session()
	var before: Dictionary = session.state.to_dict()
	overlay.bind_session(session)
	overlay.set_hovered_hex(Vector2i(1, 1))
	overlay.refresh()
	assert_eq(session.state.to_dict(), before)


func test_rebinding_disconnects_old_session() -> void:
	var overlay: DebugOverlay = _overlay()
	var old_session: GameSession = _session()
	overlay.bind_session(old_session)
	overlay.bind_session(null)
	assert_false(old_session.command_applied.is_connected(overlay._on_command_applied))
	assert_string_contains(_label_text(overlay), "Seed –")


func test_toggle_action_hides_and_shows() -> void:
	var overlay: DebugOverlay = _overlay()
	var press: InputEventAction = InputEventAction.new()
	press.action = DebugOverlay.TOGGLE_ACTION
	press.pressed = true
	assert_true(overlay.visible)
	overlay._unhandled_input(press)
	assert_false(overlay.visible)
	overlay._unhandled_input(press)
	assert_true(overlay.visible)


func test_overlay_does_not_block_touch_input() -> void:
	var overlay: DebugOverlay = _overlay()
	for path: String in ["Margin", "Margin/Rows", "Margin/Rows/Panel"]:
		assert_eq((overlay.get_node(path) as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, path)
	assert_eq((overlay.get_node("%InfoLabel") as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_reveal_map_button_reports_its_state() -> void:
	var overlay: DebugOverlay = _overlay()
	var button: Button = overlay.get_node("%RevealMapButton")
	watch_signals(overlay)
	assert_false(overlay.is_map_revealed())
	assert_gte(button.custom_minimum_size.y, 80.0, "big enough for a thumb")
	button.button_pressed = true
	assert_signal_emitted_with_parameters(overlay, "reveal_map_toggled", [true])
	assert_true(overlay.is_map_revealed())
	button.button_pressed = false
	assert_signal_emitted_with_parameters(overlay, "reveal_map_toggled", [false])


func test_free_move_button_reports_its_state() -> void:
	var overlay: DebugOverlay = _overlay()
	var button: Button = overlay.get_node("%FreeMoveButton")
	watch_signals(overlay)
	assert_gte(button.custom_minimum_size.y, 80.0, "big enough for a thumb")
	button.button_pressed = true
	assert_signal_emitted_with_parameters(overlay, "free_move_toggled", [true])
	button.button_pressed = false
	assert_signal_emitted_with_parameters(overlay, "free_move_toggled", [false])


func test_hex_line_tells_about_cities() -> void:
	var session: GameSession = _session()
	var capital: City = session.state.cities[0]
	var on_city: String = DebugOverlay.build_text(60, session, true, capital.hex, SCREEN, "")
	assert_string_contains(on_city, "Capital %d (player %d, level 1)" % [capital.id, capital.owner_id])
	var beside: Vector2i = Territory.tiles_of(session.state, capital.id).filter(
		func(hex: Vector2i) -> bool: return hex != capital.hex
	)[0]
	assert_string_contains(DebugOverlay.build_text(60, session, true, beside, SCREEN, ""), "territory of city %d" % capital.id)


func test_hex_line_tells_climate_and_relief() -> void:
	var session: GameSession = _session()
	var hex: Vector2i = Vector2i(1, 0)
	session.state.map.set_climate(hex, &"grassland")
	session.state.map.set_relief(hex, &"hills")
	session.state.map.set_forest(hex, true)
	var text: String = DebugOverlay.build_text(60, session, true, hex, SCREEN, "")
	assert_string_contains(text, "Hex q=1 r=0 · Grassland, Hills, Forest")
	session.state.map.set_relief(hex, &"mountains")
	session.state.map.set_forest(hex, false)
	assert_string_contains(DebugOverlay.build_text(60, session, true, hex, SCREEN, ""), "Hex q=1 r=0 · Grassland, Mountains")


func test_hex_outside_the_map_shows_only_coordinates() -> void:
	var text: String = DebugOverlay.build_text(60, _session(), true, Vector2i(40, 0), SCREEN, "")
	assert_string_contains(text, "Hex q=40 r=0\n")


func test_text_is_compact() -> void:
	var text: String = DebugOverlay.build_text(60, _session(), true, Vector2i.ZERO, SCREEN, "build")
	assert_eq(text.split("\n").size(), 3, "three short lines, so the overlay covers little of the map")

