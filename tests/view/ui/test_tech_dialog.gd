extends GutTest
## The tech tree on screen and the button that leads to it (ADR 0021).

const ME: int = BattleTestWorld.ME

var _state: GameState
var _dialog: TechDialog


func before_each() -> void:
	_state = BattleTestWorld.state()
	_state.add_city(Vector2i.ZERO, ME, true)
	_state.stockpile_of(ME).add({&"gold": 30} as Dictionary[StringName, int])
	_dialog = TechDialog.new()
	add_child_autofree(_dialog)


func test_every_technology_has_a_button_with_price_time_and_effect() -> void:
	assert_false(_dialog.is_open())
	_dialog.show_for(_state, ME)
	assert_true(_dialog.is_open())
	for tech: TechType in _state.rules.techs.techs:
		assert_false(_dialog.tech_button(tech.id).is_empty(), String(tech.id))
	assert_eq(_dialog.tech_button(&"horsemanship")["text"], "Reiterei · 10 Gold · 1 Runde\nKavallerie ausbilden")
	assert_eq(_dialog.tech_button(&"crop_rotation")["text"], "Fruchtwechsel · 10 Gold · 1 Runde\nFeld ausbaubar: +1 Nahrung")
	assert_string_contains(_dialog.tech_button(&"staff")["text"], "Armeen mit 2 Truppen mehr")
	assert_string_contains(_dialog.tech_button(&"bridge_building")["text"], "Wege am Fluss ohne Aufpreis")


func test_what_can_be_started_is_enabled() -> void:
	_dialog.show_for(_state, ME)
	assert_false(_dialog.tech_button(&"horsemanship")["disabled"])
	assert_true(_dialog.tech_button(&"gun_founding")["disabled"], "mining is missing")
	assert_string_contains(_dialog.tech_button(&"gun_founding")["text"], "braucht Bergbau")
	assert_true(_dialog.tech_button(&"general_staff")["disabled"])
	_state.stockpiles.erase(ME)
	_dialog.refresh(_state, ME)
	assert_true(_dialog.tech_button(&"horsemanship")["disabled"], "cannot pay")


func test_pressing_a_technology_asks_for_its_research() -> void:
	_dialog.show_for(_state, ME)
	watch_signals(_dialog)
	_dialog.press_tech(&"horsemanship")
	assert_signal_emitted_with_parameters(_dialog, "research_chosen", [&"horsemanship"])


func test_running_and_finished_research_is_told_apart() -> void:
	StartResearchCommand.create(ME, &"mining").apply(_state)
	_state.research_of(ME).researched.append(&"horsemanship")
	_dialog.show_for(_state, ME)
	assert_string_contains(_dialog.tech_button(&"mining")["text"], "läuft, noch 2 Runden")
	assert_string_contains(_dialog.tech_button(&"horsemanship")["text"], "erforscht")
	assert_true(_dialog.tech_button(&"horsemanship")["disabled"])
	assert_true(_dialog.tech_button(&"forestry")["disabled"], "one technology at a time")
	assert_eq(_dialog.title(), "Forschung: Bergbau · noch 2 Runden")


func test_the_price_on_the_button_grows_with_the_cities() -> void:
	_state.add_city(Vector2i(4, 0), ME, false)
	_dialog.show_for(_state, ME)
	assert_string_contains(_dialog.tech_button(&"horsemanship")["text"], "13 Gold")


func test_the_bar_tells_what_is_researched() -> void:
	var bar: ResourceBar = ResourceBar.new()
	add_child_autofree(bar)
	bar.show_state(_state, ME)
	assert_eq(bar.research_button_text(), "Forschung wählen")
	StartResearchCommand.create(ME, &"horsemanship").apply(_state)
	bar.show_state(_state, ME)
	assert_eq(bar.research_button_text(), "Forschung: Reiterei · noch 1 Runde")
	watch_signals(bar)
	(bar.find_children("", "Button", true, false)[0] as Button).pressed.emit()
	assert_signal_emitted(bar, "research_pressed")


func test_an_improvable_building_offers_its_upgrade_and_shows_its_level() -> void:
	_state.stockpile_of(ME).add({&"wood": 10} as Dictionary[StringName, int])
	var field: Vector2i = Vector2i(1, 0)
	_state.buildings[field] = &"farm"
	var panel: TilePanel = TilePanel.new()
	add_child_autofree(panel)
	panel.show_tile(_state, ME, field)
	assert_eq(panel.offers().size(), 0, "nothing to upgrade to yet")
	assert_eq(TilePanel.describe(_state, ME, field), "Feld · +2 Nahrung je Runde")
	_state.research_of(ME).researched.append(&"crop_rotation")
	panel.show_tile(_state, ME, field)
	assert_eq(panel.offers().size(), 1)
	assert_eq(panel.offers()[0]["text"], "Feld ausbauen · 3 Holz → +1 Nahrung")
	assert_false(panel.offers()[0]["disabled"])
	watch_signals(panel)
	panel.press_offer(0)
	assert_signal_emitted_with_parameters(panel, "building_upgrade_chosen", [field])
	UpgradeBuildingCommand.create(ME, field).apply(_state)
	assert_eq(TilePanel.describe(_state, ME, field), "Feld · Stufe 2 · +3 Nahrung je Runde")
	panel.show_tile(_state, ME, field)
	assert_eq(panel.offers().size(), 0, "one thing per tile and turn, and no higher level")


func test_an_upgrade_the_player_cannot_pay_is_disabled() -> void:
	_state.stockpiles.erase(ME)
	_state.buildings[Vector2i(1, 0)] = &"farm"
	_state.research_of(ME).researched.append(&"crop_rotation")
	var panel: TilePanel = TilePanel.new()
	add_child_autofree(panel)
	panel.show_tile(_state, ME, Vector2i(1, 0))
	assert_true(panel.offers()[0]["disabled"])


func test_a_new_building_is_offered_with_its_basic_yield() -> void:
	_state.stockpile_of(ME).add({&"wood": 10} as Dictionary[StringName, int])
	_state.research_of(ME).researched.append(&"crop_rotation")
	var panel: TilePanel = TilePanel.new()
	add_child_autofree(panel)
	panel.show_tile(_state, ME, Vector2i(1, 0))
	assert_eq(panel.offers()[0]["text"], "Feld · 2 Holz → +2 Nahrung", "a new field starts at level 1")


# --- The dialog never leaves the screen (Philipp, 2026-11-19) ---


## The dialog in a screen of `screen_size`, opened and laid out.
func _dialog_in(screen_size: Vector2) -> TechDialog:
	_dialog.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dialog.size = screen_size
	_dialog.show_for(_state, ME)
	await wait_process_frames(3)
	return _dialog


func test_the_dialog_fits_narrow_and_low_screens() -> void:
	for screen_size: Vector2 in [Vector2(1000, 620), Vector2(700, 900), Vector2(640, 360), Vector2(2400, 1080)]:
		var dialog: TechDialog = await _dialog_in(screen_size)
		var screen: Rect2 = Rect2(dialog.global_position, screen_size)
		assert_true(screen.encloses(dialog.panel_rect()), "dialog leaves a screen of %s: %s" % [screen_size, dialog.panel_rect()])
		assert_true(screen.encloses(dialog.close_button().get_global_rect()), "close button outside a screen of %s" % screen_size)


func test_the_dialog_is_no_bigger_than_its_tree_on_a_big_screen() -> void:
	var dialog: TechDialog = await _dialog_in(Vector2(4000, 3000))
	assert_lt(dialog.panel_rect().size.x, 3000.0)
	assert_lt(dialog.panel_rect().size.y, 2000.0)

