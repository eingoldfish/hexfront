extends GutTest
## Resource bar, tile panel and buildings on the map (ADR 0019).

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
const HOME: Vector2i = Vector2i.ZERO
const FIELD: Vector2i = Vector2i(1, 0)

var _state: GameState
var _panel: TilePanel


func before_each() -> void:
	_state = BattleTestWorld.state()
	_state.add_city(HOME, ME, true)
	_state.stockpile_of(ME).add({&"gold": 20, &"wood": 20} as Dictionary[StringName, int])
	_panel = TilePanel.new()
	add_child_autofree(_panel)


func _offer_names() -> Array[String]:
	var names: Array[String] = []
	for offer: Dictionary in _panel.offers():
		names.append((offer["text"] as String).get_slice(" · ", 0))
	return names


func test_resource_bar_lists_every_resource_with_its_income() -> void:
	BuildOnTileCommand.create(ME, FIELD, &"farm").apply(_state)
	var text: String = ResourceBar.build_text(_state, ME)
	assert_string_contains(text, "Gold 20 (+2)")
	assert_string_contains(text, "Nahrung 0 (+2)")
	assert_string_contains(text, "Holz 18 (+0)")
	assert_string_contains(text, "Eisen 0 (+0)")
	var bar: ResourceBar = ResourceBar.new()
	add_child_autofree(bar)
	bar.show_state(_state, ME)
	assert_eq(bar.text(), text)


func test_own_land_offers_what_fits_the_terrain() -> void:
	_panel.show_tile(_state, ME, FIELD)
	assert_true(_panel.is_shown())
	assert_eq(_offer_names(), ["Feld", "Aufforsten", "Weg"] as Array[String])
	_state.map.set_forest(FIELD, true)
	_panel.show_tile(_state, ME, FIELD)
	assert_eq(_offer_names(), ["Sägewerk", "Roden", "Weg"] as Array[String], "a road goes through a forest too")


func test_an_offer_names_price_and_gain() -> void:
	var resources: ResourceCatalog = _state.rules.resources
	assert_eq(TilePanel.offer_text(_state.rules.buildings.find(&"farm"), resources), "Feld · 2 Holz → +2 Nahrung")
	assert_eq(TilePanel.offer_text(_state.rules.buildings.find(&"clearing"), resources), "Roden · 1 Gold → +6 Holz")
	assert_eq(TilePanel.offer_text(_state.rules.buildings.find(&"planting"), resources), "Aufforsten · 3 Gold")
	var buildings: BuildingCatalog = _state.rules.buildings
	assert_eq(TilePanel.offer_text(buildings.find(&"smithy"), resources, buildings), "Schmiede · 5 Holz, 2 Eisen → Mine daneben +50 %")
	assert_eq(TilePanel.offer_text(buildings.find(&"windmill"), resources, buildings), "Windmühle · 5 Holz → Feld daneben +50 %")


func test_offers_the_player_cannot_pay_are_disabled() -> void:
	_state.stockpiles.erase(ME)
	_panel.show_tile(_state, ME, FIELD)
	assert_gt(_panel.offers().size(), 0)
	for offer: Dictionary in _panel.offers():
		assert_true(offer["disabled"])


func test_offers_are_disabled_outside_the_own_turn() -> void:
	EndTurnCommand.create(ME).apply(_state)
	_panel.show_tile(_state, ME, FIELD)
	assert_true(_panel.offers()[0]["disabled"])


func test_pressing_an_offer_asks_for_the_building() -> void:
	_panel.show_tile(_state, ME, FIELD)
	watch_signals(_panel)
	_panel.press_offer(0)
	assert_signal_emitted_with_parameters(_panel, "build_chosen", [FIELD, &"farm"])


func test_foreign_and_free_land_shows_nothing() -> void:
	_state.add_city(Vector2i(4, 0), OTHER, true)
	_panel.show_tile(_state, ME, Vector2i(3, 0))
	assert_false(_panel.is_shown(), "another city's territory")
	_panel.show_tile(_state, ME, Vector2i(2, 0))
	assert_false(_panel.is_shown(), "nobody's land")


func test_a_city_tile_tells_about_the_city() -> void:
	_state.add_city(Vector2i(4, 0), OTHER, false)
	_state.add_city(Vector2i(-4, 0), City.NO_OWNER, false)
	assert_eq(
		TilePanel.describe(_state, ME, HOME),
		"Hauptstadt · Player · Stufe 1 · Bevölkerung 1 von 3 für den Ausbau\nMoral 55 ↓ · Besatzung 0 von 1 · Unruhe",
		"no food in store: hunger costs morale (ADR 0027)"
	)
	assert_eq(TilePanel.describe(_state, ME, Vector2i(4, 0)), "Stadt · Bot · Stufe 1")
	assert_eq(TilePanel.describe(_state, ME, Vector2i(-4, 0)), "Stadt · neutral · Stufe 1")
	_panel.show_tile(_state, ME, Vector2i(4, 0))
	assert_true(_panel.is_shown())
	assert_eq(_panel.offers().size(), 0, "nothing to do in a foreign city")


func test_a_built_tile_names_its_building() -> void:
	BuildOnTileCommand.create(ME, FIELD, &"farm").apply(_state)
	assert_eq(TilePanel.describe(_state, ME, FIELD), "Feld · +2 Nahrung je Runde")
	_panel.show_tile(_state, ME, FIELD)
	assert_eq(_panel.offers().size(), 0)


func test_unexplored_tiles_tell_nothing() -> void:
	_state.explored.erase(ME)
	assert_eq(TilePanel.describe(_state, ME, HOME), "")


func test_buildings_are_drawn_on_explored_tiles() -> void:
	_state.map.set_forest(Vector2i(0, 1), true)
	BuildOnTileCommand.create(ME, FIELD, &"farm").apply(_state)
	BuildOnTileCommand.create(ME, Vector2i(0, 1), &"sawmill").apply(_state)
	var view: BuildingsView = BuildingsView.new()
	add_child_autofree(view)
	view.setup(HexLayout.new(), load("res://assets/visual_sets/cities_procedural.tres"))
	view.sync(_state, ME)
	assert_eq(view.shown(&"farm"), [FIELD] as Array[Vector2i])
	assert_eq(view.shown(&"sawmill"), [Vector2i(0, 1)] as Array[Vector2i])
	assert_eq((view.get_node("Building_farm_1") as MultiMeshInstance3D).multimesh.instance_count, 1)
	view.sync(_state, ME)
	assert_eq(view.rebuild_count, 1, "nothing changed")
	_state.explored.erase(ME)
	view.sync(_state, ME)
	assert_eq(view.shown(&"farm").size(), 0, "unexplored")
	view.sync(_state, ME, true)
	assert_eq(view.shown(&"farm").size(), 1, "the debug view shows everything")


func test_every_building_of_the_game_has_a_mesh() -> void:
	var visuals: CityVisualSet = load("res://assets/visual_sets/cities_procedural.tres")
	for type: BuildingType in _state.rules.buildings.building_types:
		if not type.is_action:
			assert_not_null(visuals.building_mesh(type.visual_key), String(type.id))
	assert_not_null(visuals.building_mesh(&"something new"), "unknown keys get a placeholder")


func test_a_tile_worked_on_this_turn_says_so_and_offers_nothing() -> void:
	_state.map.set_forest(FIELD, true)
	BuildOnTileCommand.create(ME, FIELD, &"clearing").apply(_state)
	_panel.show_tile(_state, ME, FIELD)
	assert_true(_panel.is_shown())
	assert_eq(_panel.offers().size(), 0)
	assert_eq(_panel.title(), "Hier geht erst nächste Runde wieder etwas.")
	EndTurnCommand.create(ME).apply(_state)
	EndTurnCommand.create(OTHER).apply(_state)
	_panel.show_tile(_state, ME, FIELD)
	assert_gt(_panel.offers().size(), 0)


# --- City upgrades (ADR 0018) ---


func _grow(buildings: int) -> void:
	var tiles: Array[Vector2i] = HexMath.ring(HOME, 1)
	for i: int in buildings:
		_state.buildings[tiles[i]] = &"farm"


## How many of the offers are upgrades; a city also offers troops to train.
func _upgrade_offers() -> int:
	return _panel.offers().filter(func(offer: Dictionary) -> bool: return (offer["text"] as String).begins_with("Ausbauen")).size()


func test_an_own_city_offers_one_upgrade_button() -> void:
	_panel.show_tile(_state, ME, HOME)
	assert_eq(_upgrade_offers(), 1)
	assert_eq(_panel.offers()[0]["text"], "Ausbauen · 5 Holz → Verbesserung nach Wahl")


func test_the_upgrade_waits_for_population_and_resources() -> void:
	_state.stockpile_of(ME).add({&"iron": 20} as Dictionary[StringName, int])
	_panel.show_tile(_state, ME, HOME)
	assert_true(_panel.offers()[0]["disabled"], "too few inhabitants")
	_grow(2)
	_panel.show_tile(_state, ME, HOME)
	assert_false(_panel.offers()[0]["disabled"])
	assert_eq(_panel.title().get_slice("\n", 0), "Hauptstadt · Player · Stufe 1 · Bevölkerung 3")
	_state.stockpiles.erase(ME)
	_panel.show_tile(_state, ME, HOME)
	assert_true(_panel.offers()[0]["disabled"], "cannot pay")


func test_pressing_the_upgrade_asks_for_it() -> void:
	_panel.show_tile(_state, ME, HOME)
	watch_signals(_panel)
	_panel.press_offer(0)
	assert_signal_emitted_with_parameters(_panel, "upgrade_chosen", [_state.city_at(HOME).id])


func test_a_city_owed_an_improvement_offers_the_choice_first() -> void:
	var city: City = _state.city_at(HOME)
	city.level = 2
	city.open_choices = 1
	_panel.show_tile(_state, ME, HOME)
	assert_eq(_panel.offers()[0]["text"], "Verbesserung wählen")
	assert_string_contains(_panel.offers()[1]["text"], "Ausbauen")
	watch_signals(_panel)
	_panel.press_offer(0)
	assert_signal_emitted_with_parameters(_panel, "improvement_wanted", [city.id])


func test_an_upgraded_city_lists_its_improvements() -> void:
	var city: City = _state.city_at(HOME)
	city.level = 2
	city.improvements.append(&"market")
	_panel.show_tile(_state, ME, HOME)
	assert_string_contains(_panel.title(), "Stufe 2")
	assert_string_contains(_panel.title(), "Verbesserungen: Markt")
	assert_eq(_upgrade_offers(), 1)


func test_a_city_with_every_improvement_upgrades_for_gold() -> void:
	var city: City = _state.city_at(HOME)
	for improvement: CityImprovement in _state.rules.city.improvements:
		city.improvements.append(improvement.id)
	city.level = City.FIRST_LEVEL + city.improvements.size()
	_panel.show_tile(_state, ME, HOME)
	assert_eq(_upgrade_offers(), 1, "there is always a next level")
	assert_string_contains(_panel.offers()[0]["text"], "→ +2 Gold")


# --- Choosing an improvement ---


func _dialog() -> ImprovementDialog:
	var dialog: ImprovementDialog = ImprovementDialog.new()
	add_child_autofree(dialog)
	return dialog


func test_the_dialog_lists_every_improvement_the_city_can_still_get() -> void:
	var city: City = _state.city_at(HOME)
	city.level = 3
	city.improvements.append(&"market")
	city.open_choices = 1
	var dialog: ImprovementDialog = _dialog()
	assert_false(dialog.is_open())
	dialog.show_for(_state, city)
	assert_true(dialog.is_open())
	assert_string_contains(dialog.title(), "Stufe 3")
	assert_eq(dialog.choices(), [
		"Kornspeicher · +2 Nahrung je Runde, +10 Moral", "Werkstatt · +1 Holz, +1 Eisen je Runde",
		"Kaserne · +1 Miliz", "Wachturm · +1 Sicht",
		"Stadtmauer · Mauer mit Toren im Gefecht, +50 % Schutz berechnet",
	] as Array[String], "the theater waits for its technology")
	_state.research_of(city.owner_id).researched.append(&"stagecraft")
	dialog.show_for(_state, city)
	assert_eq(dialog.choices().back(), "Theater · +15 Moral")


func test_choosing_asks_for_the_improvement_and_closes() -> void:
	var city: City = _state.city_at(HOME)
	city.level = 2
	city.open_choices = 1
	var dialog: ImprovementDialog = _dialog()
	dialog.show_for(_state, city)
	watch_signals(dialog)
	dialog.press_choice(1)
	assert_signal_emitted_with_parameters(dialog, "improvement_chosen", [city.id, &"granary"])
	assert_false(dialog.is_open())


func test_the_dialog_stays_shut_for_a_city_that_is_owed_nothing() -> void:
	var dialog: ImprovementDialog = _dialog()
	dialog.show_for(_state, _state.city_at(HOME))
	assert_false(dialog.is_open())


# --- Training troops (ADR 0020) ---


func _offer_texts() -> Array[String]:
	var texts: Array[String] = []
	for offer: Dictionary in _panel.offers():
		texts.append(offer["text"])
	return texts


func test_an_idle_city_offers_every_troop_it_can_train() -> void:
	BattleTestWorld.unlock_all_troops(_state, ME)
	_state.stockpile_of(ME).add({&"food": 50, &"iron": 50} as Dictionary[StringName, int])
	_panel.show_tile(_state, ME, HOME)
	var texts: Array[String] = _offer_texts()
	assert_has(texts, "Infanterie ausbilden · 4 Gold, 4 Nahrung · 1 Runde")
	assert_has(texts, "Kavallerie ausbilden · 6 Gold, 8 Nahrung · 2 Runden")
	assert_false(texts.any(func(text: String) -> bool: return text.begins_with("Miliz")))


func test_troops_the_player_cannot_pay_are_disabled() -> void:
	_panel.show_tile(_state, ME, HOME)
	for offer: Dictionary in _panel.offers():
		if (offer["text"] as String).begins_with("Infanterie"):
			assert_true(offer["disabled"], "no food in the stockpile")


func test_pressing_a_troop_asks_for_its_training() -> void:
	_state.stockpile_of(ME).add({&"food": 50} as Dictionary[StringName, int])
	_panel.show_tile(_state, ME, HOME)
	watch_signals(_panel)
	_panel.press_offer(_offer_texts().find("Infanterie ausbilden · 4 Gold, 4 Nahrung · 1 Runde"))
	assert_signal_emitted_with_parameters(_panel, "train_chosen", [_state.city_at(HOME).id, &"infantry"])


func test_a_training_city_says_so_and_offers_repeat_and_cancel() -> void:
	var city: City = _state.city_at(HOME)
	city.training_unit_id = &"cavalry"
	city.training_turns_left = 2
	_panel.show_tile(_state, ME, HOME)
	assert_string_contains(_panel.title(), "Bildet aus: Kavallerie · noch 2 Runden")
	var texts: Array[String] = _offer_texts()
	assert_has(texts, "Wiederholen einschalten")
	assert_has(texts, "Ausbildung abbrechen")
	assert_false(texts.any(func(text: String) -> bool: return text.contains("ausbilden")), "one troop at a time")
	watch_signals(_panel)
	_panel.press_offer(texts.find("Wiederholen einschalten"))
	assert_signal_emitted_with_parameters(_panel, "repeat_chosen", [city.id, true])
	_panel.press_offer(texts.find("Ausbildung abbrechen"))
	assert_signal_emitted_with_parameters(_panel, "training_cancelled", [city.id])


func test_a_repeating_and_a_waiting_city_are_told_apart() -> void:
	var city: City = _state.city_at(HOME)
	city.training_unit_id = &"infantry"
	city.training_turns_left = 1
	city.repeat_training = true
	assert_eq(TilePanel.training_text(city, _state.rules.units), "Bildet aus: Infanterie · noch 1 Runde · wiederholt")
	_panel.show_tile(_state, ME, HOME)
	assert_has(_offer_texts(), "Wiederholen ausschalten")
	city.training_turns_left = 0
	city.repeat_training = false
	assert_eq(TilePanel.training_text(city, _state.rules.units), "Bildet aus: Infanterie · fertig, wartet auf Platz in der Stadt")


# --- The bar at the bottom centre and the city's two menus ---


func test_a_tile_shows_its_offers_as_buttons_of_the_bar() -> void:
	_panel.show_tile(_state, ME, Vector2i(1, 0))
	assert_true(_panel.is_shown())
	assert_has(_panel.bar_texts(), "Feld\n2 Holz → +2 Nahrung", "name above, the rest below")
	assert_eq(_panel.bar_texts()[-1], "Schließen")
	assert_eq(_panel.open_group(), TilePanel.GROUP_BAR, "a tile needs no menu")
	watch_signals(_panel)
	(_panel.find_children("", "Button", true, false).filter(func(b: Node) -> bool: return (b as Button).text == "Schließen" and (b as Button).is_visible_in_tree())[0] as Button).pressed.emit()
	assert_signal_emitted(_panel, "closed")


func test_a_city_shows_buttons_that_open_menus_in_the_middle() -> void:
	_state.stockpile_of(ME).add({&"food": 50} as Dictionary[StringName, int])
	_panel.show_tile(_state, ME, HOME)
	assert_string_contains(_panel.title(), "Stufe 1")
	assert_string_contains(_panel.title(), "Bevölkerung")
	assert_eq(_panel.bar_texts(), ["Weg\n1 Holz", "Moral", "Ausbauen", "Ausbilden", "Schließen"] as Array[String])
	_panel.open_menu(TilePanel.GROUP_TRAIN)
	assert_eq(_panel.open_group(), TilePanel.GROUP_TRAIN)
	assert_has(_panel.menu_texts(), "Infanterie ausbilden · 4 Gold, 4 Nahrung · 1 Runde")
	assert_false(_panel.menu_texts().any(func(text: String) -> bool: return text.begins_with("Ausbauen")))
	_panel.open_menu(TilePanel.GROUP_UPGRADE)
	assert_eq(_panel.menu_texts().size(), 1)
	assert_true(_panel.menu_texts()[0].begins_with("Ausbauen · "))


func test_the_morale_menu_lists_the_factors() -> void:
	_state.stockpile_of(ME).add({&"food": 50} as Dictionary[StringName, int])
	_state.city_at(HOME).improvements.append(&"granary")
	_panel.show_tile(_state, ME, HOME)
	assert_eq(_panel.title().get_slice("\n", 1), "Moral 85 → · keine Besatzung nötig")
	_panel.open_menu(TilePanel.GROUP_MORALE)
	assert_eq(_panel.menu_texts(), [
		"Grundwert +60", "Hauptstadt +15", "Kornspeicher +10", "Ziel 85, die Moral folgt um höchstens 5 je Runde",
	] as Array[String])


func test_the_morale_menu_tells_about_unrest_and_tax() -> void:
	var city: City = _state.city_at(HOME)
	city.morale = 20
	_panel.show_tile(_state, ME, HOME)
	assert_eq(_panel.title().get_slice("\n", 1), "Moral 20 ↓ · Besatzung 0 von 3 · Unruhe")
	_panel.open_menu(TilePanel.GROUP_MORALE)
	assert_has(_panel.menu_texts(), "Hunger, keine Nahrung im Vorrat −20")
	assert_has(_panel.menu_texts(), "Unruhe: 3 Truppen fehlen, −15 je Runde")
	assert_has(_panel.menu_texts(), "Moral unter 30: nur 50 % Steuer")


func test_taking_an_entry_closes_the_menu() -> void:
	_state.stockpile_of(ME).add({&"food": 50} as Dictionary[StringName, int])
	_panel.show_tile(_state, ME, HOME)
	_panel.open_menu(TilePanel.GROUP_TRAIN)
	watch_signals(_panel)
	_panel.press_offer(_offer_texts().find("Infanterie ausbilden · 4 Gold, 4 Nahrung · 1 Runde"))
	assert_signal_emitted(_panel, "train_chosen")
	assert_eq(_panel.open_group(), TilePanel.GROUP_BAR)


func test_an_open_menu_survives_a_refresh_of_the_same_city() -> void:
	_panel.show_tile(_state, ME, HOME)
	_panel.open_menu(TilePanel.GROUP_TRAIN)
	_panel.show_tile(_state, ME, HOME)
	assert_eq(_panel.open_group(), TilePanel.GROUP_TRAIN)
	_panel.show_tile(_state, ME, Vector2i(1, 0))
	assert_eq(_panel.open_group(), TilePanel.GROUP_BAR, "another tile closes it")


func test_the_resource_bar_has_the_menu_symbol_beside_the_resources() -> void:
	var bar: ResourceBar = ResourceBar.new()
	add_child_autofree(bar)
	bar.show_state(_state, ME)
	assert_string_contains(bar.text(), "Gold")
	var button: Button = bar.menu_button()
	assert_eq(button.get_node("Center/Lines").get_child_count(), 3, "three lines, one above the other")
	assert_gte(button.custom_minimum_size.y, 80.0)
	assert_eq(button.get_parent().get_child(0).get_child(0), bar.find_children("", "Label", true, false)[0], "the resources are left of the button, in the same row")
	watch_signals(bar)
	button.pressed.emit()
	assert_signal_emitted(bar, "menu_pressed")


# --- Roads from the city (Philipp, 2026-11-19) ---


func test_a_tile_of_the_territory_offers_a_road_until_it_has_one() -> void:
	_panel.show_tile(_state, ME, FIELD)
	assert_has(_offer_texts(), "Weg · 1 Holz")
	watch_signals(_panel)
	_panel.press_offer(_offer_texts().find("Weg · 1 Holz"))
	assert_signal_emitted_with_parameters(_panel, "road_chosen", [FIELD])
	_state.map.set_road(FIELD, true)
	_panel.show_tile(_state, ME, FIELD)
	assert_does_not_have(_offer_texts(), "Weg · 1 Holz")
	assert_has(_offer_names(), "Feld", "a tile with a road still takes a field")


func test_a_tile_with_a_building_still_offers_a_road() -> void:
	_state.buildings[FIELD] = &"farm"
	_panel.show_tile(_state, ME, FIELD)
	assert_eq(_offer_texts(), ["Weg · 1 Holz", "Abreißen · 1 Gold"] as Array[String])


# --- Tearing down (Philipp, 2026-11-19) ---


func test_a_building_offers_to_be_torn_down() -> void:
	_state.buildings[FIELD] = &"farm"
	_panel.show_tile(_state, ME, FIELD)
	assert_has(_offer_texts(), "Abreißen · 1 Gold")
	watch_signals(_panel)
	_panel.press_offer(_offer_texts().find("Abreißen · 1 Gold"))
	assert_signal_emitted_with_parameters(_panel, "demolish_chosen", [FIELD])
	_state.stockpiles.erase(ME)
	_panel.show_tile(_state, ME, FIELD)
	assert_true(_panel.offers()[_offer_texts().find("Abreißen · 1 Gold")]["disabled"], "no gold")


func test_an_empty_tile_and_a_city_offer_no_tearing_down() -> void:
	_panel.show_tile(_state, ME, FIELD)
	assert_does_not_have(_offer_texts(), "Abreißen · 1 Gold")
	_panel.show_tile(_state, ME, HOME)
	assert_does_not_have(_offer_texts(), "Abreißen · 1 Gold")


func test_water_in_the_territory_offers_a_fishery() -> void:
	var water: Vector2i = Vector2i(-1, 0)
	_state.map.set_climate(water, &"shallow_water")
	_panel.show_tile(_state, ME, water)
	assert_true(_panel.is_shown())
	assert_eq(_offer_texts(), ["Fischerei · 3 Holz → +2 Nahrung"] as Array[String])
	BuildOnTileCommand.create(ME, water, &"fishery").apply(_state)
	assert_eq(TilePanel.describe(_state, ME, water), "Fischerei · +2 Nahrung je Runde")


# --- One more house per level (Philipp, 2026-11-19) ---


func test_every_upgrade_adds_a_house_to_the_building() -> void:
	var visuals: ProceduralCityVisualSet = load("res://assets/visual_sets/cities_procedural.tres")
	for key: StringName in [&"sawmill", &"mine", &"fishery"]:
		assert_eq(visuals.house_count(key, 1), 1, String(key))
		assert_eq(visuals.house_count(key, 2), 2, String(key))
		assert_eq(visuals.house_count(key, 3), 3, String(key))
	assert_eq(visuals.house_count(&"farm", 1), 0, "a field starts as strips alone")
	assert_eq(visuals.house_count(&"farm", 2), 1, "and gets its first house with the first upgrade")
	assert_ne(visuals.building_mesh(&"sawmill", 1), visuals.building_mesh(&"sawmill", 2))
	assert_eq(visuals.building_mesh(&"sawmill", 2), visuals.building_mesh(&"sawmill", 2), "one mesh per kind and level")
	var top: int = visuals.max_drawn_building_level()
	assert_eq(visuals.building_mesh(&"sawmill", top + 5), visuals.building_mesh(&"sawmill", top), "no more houses than the tile has room for")


func test_the_map_draws_an_upgraded_building_with_its_level() -> void:
	_state.buildings[FIELD] = &"farm"
	_state.buildings[Vector2i(0, 1)] = &"farm"
	var view: BuildingsView = BuildingsView.new()
	add_child_autofree(view)
	view.setup(HexLayout.new(), load("res://assets/visual_sets/cities_procedural.tres"))
	view.sync(_state, ME)
	assert_eq(view.drawn_level(FIELD), 1)
	assert_eq((view.get_node("Building_farm_1") as MultiMeshInstance3D).multimesh.instance_count, 2)
	_state.research_of(ME).researched.append(&"crop_rotation")
	_state.stockpile_of(ME).add({&"wood": 10} as Dictionary[StringName, int])
	UpgradeBuildingCommand.create(ME, FIELD).apply(_state)
	view.sync(_state, ME)
	assert_eq(view.drawn_level(FIELD), 2, "the upgrade shows at once")
	assert_eq(view.drawn_level(Vector2i(0, 1)), 1, "the other field stays as it was")
	assert_eq((view.get_node("Building_farm_1") as MultiMeshInstance3D).multimesh.instance_count, 1)
	assert_eq((view.get_node("Building_farm_2") as MultiMeshInstance3D).multimesh.instance_count, 1)
	assert_eq(view.shown(&"farm").size(), 2)
	DemolishBuildingCommand.create(ME, Vector2i(0, 1)).apply(_state)
	view.sync(_state, ME)
	assert_eq(view.drawn_level(Vector2i(0, 1)), 0)
	assert_eq((view.get_node("Building_farm_1") as MultiMeshInstance3D).multimesh.instance_count, 0)

