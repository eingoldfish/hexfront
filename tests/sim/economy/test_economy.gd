extends GutTest
## Resources, buildings, population and income (ADR 0019) on a hand-made grassland map.

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
const HOME: Vector2i = Vector2i.ZERO
const FIELD: Vector2i = Vector2i(1, 0)

var _state: GameState
var _city: City


func before_each() -> void:
	_state = BattleTestWorld.state()
	_city = _state.add_city(HOME, ME, true)
	_state.stockpile_of(ME).add({&"gold": 20, &"wood": 20} as Dictionary[StringName, int])


func _build(hex: Vector2i, building_id: StringName, player_id: int = ME) -> BuildOnTileCommand:
	return BuildOnTileCommand.create(player_id, hex, building_id)


func _type(building_id: StringName) -> BuildingType:
	return _state.rules.buildings.find(building_id)


## Both players end their turn: it is ME's turn again, one round later.
func _next_round() -> void:
	EndTurnCommand.create(ME).apply(_state)
	EndTurnCommand.create(OTHER).apply(_state)


# --- Data ---


func test_there_are_four_resources() -> void:
	var catalog: ResourceCatalog = ResourceCatalog.load_default()
	assert_eq(catalog.resource_types.size(), 4)
	for type: ResourceType in catalog.resource_types:
		assert_ne(type.id, &"")
		assert_ne(type.display_name, "")
		assert_same(catalog.find(type.id), type)


func test_every_building_uses_known_resources_and_terrain() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_gt(rules.buildings.building_types.size(), 0)
	var ids: Dictionary[StringName, bool] = {}
	for type: BuildingType in rules.buildings.building_types:
		assert_false(ids.has(type.id), "%s twice" % type.id)
		ids[type.id] = true
		assert_ne(type.display_name, "", String(type.id))
		for amounts: Dictionary[StringName, int] in [type.cost, type.yield_per_turn, type.one_time_yield]:
			assert_true(rules.resources.is_amount_list(amounts), String(type.id))
		for climate_id: StringName in type.allowed_climate_ids:
			assert_gte(rules.terrain.climate_index(climate_id), 0, "%s: %s" % [type.id, climate_id])
		for relief_id: StringName in type.allowed_relief_ids:
			assert_true(rules.terrain.reliefs.any(func(relief: TerrainRelief) -> bool: return relief.id == relief_id), "%s: %s" % [type.id, relief_id])
		if type.is_action:
			assert_true(type.yield_per_turn.is_empty() and type.population == 0, "%s leaves nothing standing" % type.id)


func test_economy_rules_use_known_resources() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_true(rules.resources.has(rules.economy.tax_resource_id))
	assert_gt(rules.economy.base_population, 0)
	for amounts: Dictionary[StringName, int] in [rules.economy.starting_stockpile, rules.economy.road_cost, rules.economy.road_river_extra_cost]:
		assert_true(rules.resources.is_amount_list(amounts))


func test_the_starting_stockpile_pays_for_a_first_building_and_a_road() -> void:
	var rules: GameRules = GameRules.load_default()
	var start: Stockpile = Stockpile.create(rules.economy.starting_stockpile)
	assert_true(start.can_pay(rules.economy.road_cost))
	assert_true(rules.buildings.building_types.any(func(type: BuildingType) -> bool: return not type.is_action and start.can_pay(type.cost)))


# --- Stockpile ---


func test_stockpile_pays_and_never_goes_negative() -> void:
	var stockpile: Stockpile = Stockpile.create({&"wood": 3} as Dictionary[StringName, int])
	assert_true(stockpile.can_pay({&"wood": 3} as Dictionary[StringName, int]))
	assert_false(stockpile.can_pay({&"wood": 4} as Dictionary[StringName, int]))
	assert_false(stockpile.can_pay({&"wood": 1, &"iron": 1} as Dictionary[StringName, int]))
	stockpile.pay({&"wood": 2} as Dictionary[StringName, int])
	assert_eq(stockpile.amount(&"wood"), 1)
	assert_eq(stockpile.amount(&"iron"), 0)


func test_new_game_gives_everyone_the_starting_stockpile() -> void:
	var state: GameState = GameState.new_game(5, [
		PlayerState.create(1, "A", false), PlayerState.create(2, "B", true),
	] as Array[PlayerState], 8)
	for player: PlayerState in state.players:
		for resource_id: StringName in state.rules.economy.starting_stockpile:
			assert_eq(state.stockpile_of(player.id).amount(resource_id), state.rules.economy.starting_stockpile[resource_id])


# --- Building ---


func test_a_field_is_built_in_the_own_territory_and_paid_for() -> void:
	var command: BuildOnTileCommand = _build(FIELD, &"farm")
	assert_true(command.validate(_state))
	var wood: int = _state.stockpile_of(ME).amount(&"wood")
	var events: Array[GameEvent] = command.apply(_state)
	assert_same(_state.building_at(FIELD), _type(&"farm"))
	assert_eq(_state.stockpile_of(ME).amount(&"wood"), wood - _type(&"farm").cost[&"wood"])
	assert_true(events[0] is BuildingBuiltEvent)
	assert_false((events[0] as BuildingBuiltEvent).forest_changed)


func test_where_nothing_can_be_built() -> void:
	_state.add_city(Vector2i(4, 0), OTHER, true)
	_state.map.set_climate(Vector2i(0, 1), &"shallow_water")
	assert_false(_build(Vector2i(3, 0), &"farm").validate(_state), "another city's territory")
	assert_false(_build(Vector2i(2, 0), &"farm").validate(_state), "nobody's land")
	assert_false(_build(HOME, &"farm").validate(_state), "the city's own tile")
	assert_false(_build(Vector2i(0, 1), &"farm").validate(_state), "water")
	assert_false(_build(FIELD, &"farm", OTHER).validate(_state), "not their turn, not their land")
	assert_false(_build(FIELD, &"castle").validate(_state), "unknown building")
	_build(FIELD, &"farm").apply(_state)
	assert_false(_build(FIELD, &"farm").validate(_state), "one building per tile")


func test_nothing_is_built_without_the_resources() -> void:
	_state.stockpiles.erase(ME)
	assert_false(_build(FIELD, &"farm").validate(_state))


func test_buildings_need_their_terrain() -> void:
	assert_false(_build(FIELD, &"sawmill").validate(_state), "a sawmill needs forest")
	assert_false(_build(FIELD, &"mine").validate(_state), "a mine needs hills")
	_state.map.set_forest(FIELD, true)
	assert_true(_build(FIELD, &"sawmill").validate(_state))
	assert_false(_build(FIELD, &"farm").validate(_state), "no field in the forest")
	_state.map.set_relief(Vector2i(-1, 0), &"hills")
	assert_true(_build(Vector2i(-1, 0), &"mine").validate(_state))
	assert_false(_build(Vector2i(-1, 0), &"farm").validate(_state), "no field on hills")


func test_clearing_pays_wood_once_and_removes_the_forest() -> void:
	_state.map.set_forest(FIELD, true)
	var wood: int = _state.stockpile_of(ME).amount(&"wood")
	var events: Array[GameEvent] = _build(FIELD, &"clearing").apply(_state)
	assert_false(_state.map.has_forest(FIELD))
	assert_null(_state.building_at(FIELD), "an action leaves no building")
	assert_gt(_state.stockpile_of(ME).amount(&"wood"), wood)
	assert_true((events[0] as BuildingBuiltEvent).forest_changed)
	_next_round()
	assert_true(_build(FIELD, &"farm").validate(_state), "the cleared tile can take a field")
	assert_false(_build(FIELD, &"clearing").validate(_state), "nothing left to clear")


func test_forest_can_be_planted_again() -> void:
	assert_true(_build(FIELD, &"planting").validate(_state))
	_build(FIELD, &"planting").apply(_state)
	assert_true(_state.map.has_forest(FIELD))
	_next_round()
	assert_true(_build(FIELD, &"sawmill").validate(_state))


func test_a_sawmill_keeps_its_forest() -> void:
	_state.map.set_forest(FIELD, true)
	_build(FIELD, &"sawmill").apply(_state)
	assert_false(_build(FIELD, &"clearing").validate(_state))


# --- One thing per tile and turn ---


func test_a_tile_takes_one_action_per_turn() -> void:
	_state.map.set_forest(FIELD, true)
	_build(FIELD, &"clearing").apply(_state)
	assert_false(_build(FIELD, &"planting").validate(_state), "cleared this turn")
	assert_false(_build(FIELD, &"farm").validate(_state), "building counts too")
	assert_true(_build(Vector2i(0, 1), &"farm").validate(_state), "other tiles are free")
	_next_round()
	assert_true(_build(FIELD, &"planting").validate(_state))
	_build(FIELD, &"planting").apply(_state)
	assert_false(_build(FIELD, &"clearing").validate(_state), "planted this turn")
	_next_round()
	assert_true(_build(FIELD, &"clearing").validate(_state))


func test_the_wait_ends_with_the_turn_not_before() -> void:
	_state.map.set_forest(FIELD, true)
	_build(FIELD, &"clearing").apply(_state)
	assert_true(_state.worked_tiles.has(FIELD))
	EndTurnCommand.create(ME).apply(_state)
	assert_true(_state.worked_tiles.is_empty())


func test_worked_tiles_survive_saving() -> void:
	_state.map.set_forest(FIELD, true)
	_build(FIELD, &"clearing").apply(_state)
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var restored: GameState = GameState.from_dict(data)
	assert_false(_build(FIELD, &"planting").validate(restored))
	data["worked_tiles"].append([FIELD.x, FIELD.y])
	assert_false(GameState.is_valid_dict(data), "a tile listed twice")
	data.erase("worked_tiles")
	assert_false(GameState.is_valid_dict(data))


# --- Population and income ---


func test_buildings_let_the_population_grow() -> void:
	var base: int = _state.rules.economy.base_population
	assert_eq(Economy.population(_state, _city), base)
	_build(FIELD, &"farm").apply(_state)
	_build(Vector2i(0, 1), &"farm").apply(_state)
	assert_eq(Economy.population(_state, _city), base + 2 * _type(&"farm").population)


func test_income_is_what_buildings_yield_plus_the_tax() -> void:
	var rules: EconomyRules = _state.rules.economy
	assert_eq(Economy.income(_state, ME), {rules.tax_resource_id: rules.base_population * rules.tax_per_population} as Dictionary[StringName, int])
	_build(FIELD, &"farm").apply(_state)
	var income: Dictionary[StringName, int] = Economy.income(_state, ME)
	assert_eq(income[&"food"], _type(&"farm").yield_per_turn[&"food"])
	assert_eq(income[rules.tax_resource_id], Economy.population(_state, _city) * rules.tax_per_population)


func test_income_arrives_when_the_own_turn_begins() -> void:
	_build(FIELD, &"farm").apply(_state)
	var food: int = _state.stockpile_of(ME).amount(&"food")
	EndTurnCommand.create(ME).apply(_state)
	assert_eq(_state.stockpile_of(ME).amount(&"food"), food, "not yet: it is the other player's turn")
	EndTurnCommand.create(OTHER).apply(_state)
	assert_eq(_state.stockpile_of(ME).amount(&"food"), food + _type(&"farm").yield_per_turn[&"food"])


func test_a_player_without_cities_earns_nothing() -> void:
	assert_true(Economy.income(_state, OTHER).is_empty())


func test_buildings_go_with_the_city_when_it_is_taken() -> void:
	_build(FIELD, &"farm").apply(_state)
	_city.owner_id = OTHER
	assert_false(Economy.income(_state, ME).has(&"food"))
	assert_eq(Economy.income(_state, OTHER)[&"food"], _type(&"farm").yield_per_turn[&"food"])


func test_neutral_cities_earn_for_nobody() -> void:
	_build(FIELD, &"farm").apply(_state)
	_city.owner_id = City.NO_OWNER
	assert_true(Economy.income(_state, ME).is_empty())


# --- Save and codec ---


func test_buildings_and_stockpiles_survive_saving() -> void:
	_state.map.set_forest(Vector2i(-1, 0), true)
	_build(FIELD, &"farm").apply(_state)
	_build(Vector2i(-1, 0), &"sawmill").apply(_state)
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var restored: GameState = GameState.from_dict(data)
	assert_eq(restored.buildings, _state.buildings)
	for resource_id: StringName in [&"gold", &"wood", &"food", &"iron"]:
		assert_eq(restored.stockpile_of(ME).amount(resource_id), _state.stockpile_of(ME).amount(resource_id))
	assert_eq(JSON.stringify(restored.to_dict()), JSON.stringify(_state.to_dict()))


func test_saves_with_broken_economy_are_rejected() -> void:
	_build(FIELD, &"farm").apply(_state)
	for change: Callable in [
		func(d: Dictionary) -> void: d.erase("buildings"),
		func(d: Dictionary) -> void: d.erase("stockpiles"),
		func(d: Dictionary) -> void: d["buildings"][0]["id"] = "castle",
		func(d: Dictionary) -> void: d["buildings"][0]["id"] = "clearing",
		func(d: Dictionary) -> void: d["buildings"].append(d["buildings"][0]),
		func(d: Dictionary) -> void: d["buildings"][0]["hex"] = [90, 0],
		func(d: Dictionary) -> void: d["stockpiles"]["1"]["gold"] = -1,
		func(d: Dictionary) -> void: d["stockpiles"]["1"]["diamonds"] = 3,
		func(d: Dictionary) -> void: d["stockpiles"].erase("2"),
	]:
		var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
		change.call(data)
		assert_false(GameState.is_valid_dict(data))


func test_build_command_survives_the_codec() -> void:
	var decoded: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(_build(FIELD, &"farm").to_dict())))
	assert_true(decoded is BuildOnTileCommand)
	assert_eq((decoded as BuildOnTileCommand).hex, FIELD)
	assert_eq((decoded as BuildOnTileCommand).building_id, &"farm")
	assert_true(decoded.validate(_state))


# --- Fields on plains and at desert rivers (Philipp, 2026-11-19) ---


func test_fields_fit_hills_in_the_plains_only() -> void:
	var farm: BuildingType = _type(&"farm")
	_state.map.set_relief(FIELD, &"hills")
	assert_false(farm.fits_terrain(_state.map, FIELD), "grassland hills stay without fields")
	_state.map.set_climate(FIELD, &"plains")
	assert_true(farm.fits_terrain(_state.map, FIELD), "plains take fields on hills too")
	_state.map.set_forest(FIELD, true)
	assert_false(farm.fits_terrain(_state.map, FIELD), "but not in a forest")
	_state.map.set_forest(FIELD, false)
	_state.map.set_relief(FIELD, &"mountains")
	assert_false(farm.fits_terrain(_state.map, FIELD))


func test_fields_fit_the_desert_only_at_a_river() -> void:
	var farm: BuildingType = _type(&"farm")
	_state.map.set_climate(FIELD, &"desert")
	assert_false(farm.fits_terrain(_state.map, FIELD), "dry desert")
	_state.map.set_river(FIELD, Vector2i(2, 0), true)
	assert_true(_state.map.touches_river(FIELD))
	assert_true(farm.fits_terrain(_state.map, FIELD), "a river waters the field")
	assert_true(_build(FIELD, &"farm").validate(_state))
	assert_false(_state.map.touches_river(Vector2i(-1, 0)))


# --- Smithy and windmill (Philipp, 2026-11-19) ---

const MINE_A: Vector2i = Vector2i(1, 0)
const BESIDE: Vector2i = Vector2i(0, 1)
const MINE_B: Vector2i = Vector2i(-1, 1)
const FAR: Vector2i = Vector2i(-1, 0)


func _with_mines() -> void:
	for hex: Vector2i in [MINE_A, MINE_B, FAR]:
		_state.map.set_relief(hex, &"hills")
	_state.stockpile_of(ME).add({&"iron": 10} as Dictionary[StringName, int])
	_state.research_of(ME).researched.append(&"smithing")
	_state.research_of(ME).researched.append(&"milling")


func test_smithy_and_windmill_must_be_researched() -> void:
	_state.stockpile_of(ME).add({&"iron": 10} as Dictionary[StringName, int])
	assert_false(_build(BESIDE, &"smithy").validate(_state))
	assert_false(_build(BESIDE, &"windmill").validate(_state))
	_state.research_of(ME).researched.append(&"smithing")
	assert_true(_build(BESIDE, &"smithy").validate(_state))
	assert_false(_build(BESIDE, &"windmill").validate(_state))
	_state.research_of(ME).researched.append(&"milling")
	assert_true(_build(BESIDE, &"windmill").validate(_state))
	var techs: TechCatalog = _state.rules.techs
	assert_has(techs.find(&"smithing").requires, &"mining")
	assert_has(techs.find(&"milling").requires, &"crop_rotation")


func test_a_city_has_one_smithy_and_one_windmill() -> void:
	_with_mines()
	_build(BESIDE, &"smithy").apply(_state)
	assert_false(_build(Vector2i(0, -1), &"smithy").validate(_state), "one smithy per city")
	assert_true(_build(Vector2i(0, -1), &"windmill").validate(_state), "a windmill is another building")
	_build(Vector2i(0, -1), &"windmill").apply(_state)
	assert_false(_build(Vector2i(1, -1), &"windmill").validate(_state), "one windmill per city")


func test_smithy_brings_people_for_itself_and_for_every_mine_beside_it() -> void:
	_with_mines()
	var before: int = Economy.population(_state, _city)
	_build(BESIDE, &"smithy").apply(_state)
	assert_eq(Economy.population(_state, _city), before + 1, "alone it brings one")
	_build(MINE_A, &"mine").apply(_state)
	_build(MINE_B, &"mine").apply(_state)
	_build(FAR, &"mine").apply(_state)
	assert_eq(Economy.population(_state, _city), before + 1 + 2 + 3, "two mines beside it, three mines' own people")


func test_smithy_raises_the_yield_of_mines_beside_it_by_half() -> void:
	_with_mines()
	_build(MINE_A, &"mine").apply(_state)
	_build(FAR, &"mine").apply(_state)
	var plain: int = _type(&"mine").yield_per_turn[&"iron"]
	assert_eq(Economy.income(_state, ME)[&"iron"], 2 * plain)
	_build(BESIDE, &"smithy").apply(_state)
	@warning_ignore("integer_division")
	assert_eq(Economy.income(_state, ME)[&"iron"], plain * 150 / 100 + plain, "only the mine beside the smithy")
	var owners: Dictionary[Vector2i, int] = Territory.city_by_hex(_state)
	assert_eq(Economy.boost_percent(_state, MINE_A, owners), 50)
	assert_eq(Economy.boost_percent(_state, FAR, owners), 0)


func test_windmill_brings_people_per_field_and_raises_their_yield() -> void:
	_with_mines()
	var before: int = Economy.population(_state, _city)
	_build(BESIDE, &"windmill").apply(_state)
	assert_eq(Economy.population(_state, _city), before, "without fields a windmill brings nobody")
	assert_false(Economy.income(_state, ME).has(&"food"))
	_state.map.set_relief(MINE_A, &"flat")
	_build(MINE_A, &"farm").apply(_state)
	assert_eq(Economy.population(_state, _city), before + 2, "the field's own and one for the windmill")
	assert_eq(Economy.income(_state, ME)[&"food"], 3, "2 food and half as much again")
	# An upgraded field: 3 food, with the windmill 4 (rounded down).
	_state.building_levels[MINE_A] = 2
	assert_eq(Economy.income(_state, ME)[&"food"], 4)


func test_a_helper_in_foreign_land_helps_nobody() -> void:
	_with_mines()
	_build(MINE_A, &"mine").apply(_state)
	# A foreign city whose territory reaches the tile beside the mine.
	_state.add_city(Vector2i(2, 1), OTHER, true)
	var beside_mine: Vector2i = Vector2i(2, 0)
	assert_eq(_state.find_city(Territory.city_by_hex(_state)[beside_mine]).owner_id, OTHER, "test setup")
	_state.buildings[beside_mine] = &"smithy"
	assert_eq(Economy.income(_state, ME)[&"iron"], _type(&"mine").yield_per_turn[&"iron"])


# --- Roads from the city, without an army (Philipp, 2026-11-19) ---


func _road(hex: Vector2i, player_id: int = ME) -> BuildTileRoadCommand:
	return BuildTileRoadCommand.create(player_id, hex)


func test_a_road_is_built_in_own_territory_without_an_army() -> void:
	assert_null(_state.army_at(FIELD), "test setup: no army there")
	var wood: int = _state.stockpile_of(ME).amount(&"wood")
	var command: BuildTileRoadCommand = _road(FIELD)
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_true(_state.map.has_road(FIELD))
	assert_eq(_state.stockpile_of(ME).amount(&"wood"), wood - _state.rules.economy.road_cost[&"wood"])
	assert_true(events[0] is RoadBuiltEvent)
	assert_eq((events[0] as RoadBuiltEvent).hex, FIELD)
	assert_false(_road(FIELD).validate(_state), "no second road on the same tile")


func test_a_road_needs_own_territory_the_own_turn_and_the_price() -> void:
	assert_false(_road(Vector2i(3, 0)).validate(_state), "outside every territory")
	assert_false(_road(FIELD, OTHER).validate(_state), "not their turn, not their land")
	_state.add_city(Vector2i(4, 0), OTHER, true)
	assert_false(_road(Vector2i(4, -1)).validate(_state), "foreign territory")
	_state.stockpiles.erase(ME)
	assert_false(_road(FIELD).validate(_state), "nothing to pay with")


func test_a_road_at_a_river_costs_more_from_the_city_too() -> void:
	_state.map.set_river(FIELD, Vector2i(2, 0), true)
	var wood: int = _state.stockpile_of(ME).amount(&"wood")
	_road(FIELD).apply(_state)
	assert_eq(wood - _state.stockpile_of(ME).amount(&"wood"), _state.rules.economy.road_cost_at(_state.map, FIELD)[&"wood"])
	assert_gt(wood - _state.stockpile_of(ME).amount(&"wood"), _state.rules.economy.road_cost[&"wood"])


func test_roads_go_on_flat_land_and_hills_only() -> void:
	assert_true(_road(FIELD).validate(_state), "flat")
	_state.map.set_relief(FIELD, &"hills")
	assert_true(_road(FIELD).validate(_state), "hills")
	_state.map.set_relief(FIELD, &"mountains")
	assert_false(_road(FIELD).validate(_state), "mountains")
	_state.map.set_relief(FIELD, &"high_mountains")
	assert_false(_road(FIELD).validate(_state), "high mountains")


func test_a_road_gets_along_with_forest_buildings_and_the_city() -> void:
	_state.map.set_forest(FIELD, true)
	assert_true(_road(FIELD).validate(_state), "through a forest")
	_road(FIELD).apply(_state)
	assert_true(_state.map.has_forest(FIELD), "the forest stays")
	var with_farm: Vector2i = Vector2i(0, 1)
	_state.buildings[with_farm] = &"farm"
	assert_true(_road(with_farm).validate(_state), "beside a field on the same tile")
	_road(with_farm).apply(_state)
	assert_eq(_state.buildings[with_farm], &"farm", "the field stays")
	assert_true(_road(HOME).validate(_state), "on the city's own tile")


func test_a_tile_with_a_road_still_takes_buildings_and_forest() -> void:
	_state.map.set_road(FIELD, true)
	_state.stockpile_of(ME).add({&"iron": 10} as Dictionary[StringName, int])
	_state.research_of(ME).researched.append(&"smithing")
	_state.research_of(ME).researched.append(&"milling")
	for id: StringName in [&"farm", &"smithy", &"windmill", &"planting"]:
		assert_true(_build(FIELD, id).validate(_state), "%s on a road" % id)
	_state.map.set_relief(FIELD, &"hills")
	assert_true(_build(FIELD, &"mine").validate(_state), "a mine on a road")
	_build(FIELD, &"mine").apply(_state)
	assert_true(_state.map.has_road(FIELD), "the road stays")


func test_a_road_is_the_one_thing_done_on_its_tile_that_turn() -> void:
	_road(FIELD).apply(_state)
	assert_false(_build(FIELD, &"farm").validate(_state), "the field waits for the next turn")
	_next_round()
	assert_true(_build(FIELD, &"farm").validate(_state))
	_build(FIELD, &"farm").apply(_state)
	var other: Vector2i = Vector2i(0, 1)
	_build(other, &"farm").apply(_state)
	assert_false(_road(other).validate(_state), "and a road waits after a field")


func test_the_tile_road_command_survives_the_codec() -> void:
	var command: BuildTileRoadCommand = _road(FIELD)
	var copy: Command = CommandCodec.from_dict(command.to_dict())
	assert_true(copy is BuildTileRoadCommand)
	assert_eq((copy as BuildTileRoadCommand).hex, FIELD)
	assert_eq(copy.player_id, ME)
	assert_null(CommandCodec.from_dict({"type": "build_tile_road", "player_id": ME}), "a road without a tile")
	assert_push_error("malformed build_tile_road command")


# --- Debug: unlimited resources ---


func test_debug_fill_tops_up_every_resource_and_never_takes_any() -> void:
	var full: int = _state.rules.economy.debug_fill_amount
	assert_gt(full, 100)
	_state.stockpile_of(ME).add({&"gold": full + 50} as Dictionary[StringName, int])
	assert_true(DebugFillStockpileCommand.is_needed(_state, ME))
	var command: DebugFillStockpileCommand = DebugFillStockpileCommand.create(ME)
	assert_true(command.validate(_state))
	command.apply(_state)
	for type: ResourceType in _state.rules.resources.resource_types:
		assert_gte(_state.stockpile_of(ME).amount(type.id), full, String(type.id))
	assert_eq(_state.stockpile_of(ME).amount(&"gold"), 20 + full + 50, "more than full stays")
	assert_false(DebugFillStockpileCommand.is_needed(_state, ME))
	assert_eq(_state.stockpile_of(OTHER).amount(&"gold"), 0, "nobody else gets anything")


func test_debug_fill_waits_for_the_own_turn_and_survives_the_codec() -> void:
	assert_false(DebugFillStockpileCommand.create(OTHER).validate(_state))
	var copy: Command = CommandCodec.from_dict(DebugFillStockpileCommand.create(ME).to_dict())
	assert_true(copy is DebugFillStockpileCommand)
	assert_eq(copy.player_id, ME)


# --- Tearing down buildings (Philipp, 2026-11-19) ---


func _demolish(hex: Vector2i, player_id: int = ME) -> DemolishBuildingCommand:
	return DemolishBuildingCommand.create(player_id, hex)


func test_tearing_down_removes_the_building_and_costs_gold() -> void:
	_build(FIELD, &"farm").apply(_state)
	_next_round()
	var gold: int = _state.stockpile_of(ME).amount(&"gold")
	var people: int = Economy.population(_state, _city)
	var command: DemolishBuildingCommand = _demolish(FIELD)
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_false(_state.buildings.has(FIELD))
	assert_eq(_state.stockpile_of(ME).amount(&"gold"), gold - _state.rules.economy.demolish_cost[&"gold"])
	assert_eq(_state.rules.economy.demolish_cost, {&"gold": 1} as Dictionary[StringName, int])
	assert_eq(Economy.population(_state, _city), people - 1, "its inhabitant leaves")
	assert_false(Economy.income(_state, ME).has(&"food"), "and its yield stops")
	assert_true(events[0] is BuildingDemolishedEvent)
	assert_eq((events[0] as BuildingDemolishedEvent).building_id, &"farm")


func test_the_tile_is_free_again_from_the_next_turn_on() -> void:
	_state.buildings[FIELD] = &"farm"
	_demolish(FIELD).apply(_state)
	assert_false(_build(FIELD, &"farm").validate(_state), "not in the same turn")
	assert_false(BuildTileRoadCommand.create(ME, FIELD).validate(_state), "nothing else either")
	_next_round()
	assert_true(_build(FIELD, &"farm").validate(_state))


func test_every_kind_of_building_can_be_torn_down() -> void:
	for type: BuildingType in _state.rules.buildings.building_types:
		if type.is_action:
			continue
		_state.buildings[FIELD] = type.id
		assert_true(_demolish(FIELD).validate(_state), String(type.id))


func test_tearing_down_needs_a_building_on_own_land_the_own_turn_and_gold() -> void:
	assert_false(_demolish(FIELD).validate(_state), "nothing stands there")
	assert_false(_demolish(HOME).validate(_state), "a city is no building")
	_state.buildings[FIELD] = &"farm"
	assert_false(_demolish(FIELD, OTHER).validate(_state), "not theirs, not their turn")
	_state.add_city(Vector2i(4, 0), OTHER, true)
	_state.buildings[Vector2i(4, -1)] = &"farm"
	assert_false(_demolish(Vector2i(4, -1)).validate(_state), "a foreign building")
	_state.stockpiles.erase(ME)
	assert_false(_demolish(FIELD).validate(_state), "no gold")


func test_a_building_built_this_turn_stands_until_the_next() -> void:
	_build(FIELD, &"farm").apply(_state)
	assert_false(_demolish(FIELD).validate(_state), "one thing per tile and turn")


func test_tearing_down_takes_the_level_and_leaves_forest_and_road() -> void:
	_state.map.set_forest(FIELD, true)
	_state.map.set_road(FIELD, true)
	_state.buildings[FIELD] = &"sawmill"
	_state.building_levels[FIELD] = 2
	_demolish(FIELD).apply(_state)
	assert_true(_state.map.has_forest(FIELD))
	assert_true(_state.map.has_road(FIELD))
	_next_round()
	_build(FIELD, &"sawmill").apply(_state)
	assert_eq(_state.building_level(FIELD), 1, "a new building starts at level 1")


func test_the_demolish_command_survives_the_codec() -> void:
	var copy: Command = CommandCodec.from_dict(_demolish(FIELD).to_dict())
	assert_true(copy is DemolishBuildingCommand)
	assert_eq((copy as DemolishBuildingCommand).hex, FIELD)
	assert_null(CommandCodec.from_dict({"type": "demolish_building", "player_id": ME}))
	assert_push_error("malformed demolish_building command")


# --- Fishery (Philipp, 2026-11-19) ---

const WATER: Vector2i = Vector2i(-1, 0)


func test_a_fishery_stands_on_water_in_the_territory_only() -> void:
	var fishery: BuildingType = _type(&"fishery")
	assert_false(_build(WATER, &"fishery").validate(_state), "land")
	_state.map.set_climate(WATER, &"shallow_water")
	assert_true(_build(WATER, &"fishery").validate(_state), "water in the own territory")
	_state.map.set_climate(WATER, &"deep_ocean")
	assert_true(fishery.fits_terrain(_state.map, WATER), "any water")
	var far: Vector2i = Vector2i(-3, 0)
	_state.map.set_climate(far, &"shallow_water")
	assert_false(_build(far, &"fishery").validate(_state), "water outside the territory")


func test_nothing_else_is_built_on_water() -> void:
	_state.map.set_climate(WATER, &"shallow_water")
	_state.stockpile_of(ME).add({&"iron": 10} as Dictionary[StringName, int])
	for type: BuildingType in _state.rules.buildings.building_types:
		if type.id != &"fishery":
			assert_false(type.fits_terrain(_state.map, WATER), String(type.id))
	assert_false(BuildTileRoadCommand.create(ME, WATER).validate(_state), "no road either")


func test_a_fishery_yields_food_and_brings_an_inhabitant() -> void:
	_state.map.set_climate(WATER, &"shallow_water")
	var before: int = Economy.population(_state, _city)
	_build(WATER, &"fishery").apply(_state)
	assert_eq(_state.buildings[WATER], &"fishery")
	assert_eq(Economy.income(_state, ME)[&"food"], _type(&"fishery").yield_per_turn[&"food"])
	assert_eq(Economy.population(_state, _city), before + 1)


func test_a_fishery_is_upgraded_once_sailing_is_researched() -> void:
	_state.map.set_climate(WATER, &"shallow_water")
	_build(WATER, &"fishery").apply(_state)
	_next_round()
	var upgrade: UpgradeBuildingCommand = UpgradeBuildingCommand.create(ME, WATER)
	assert_false(upgrade.validate(_state), "no technology for it yet")
	_state.research_of(ME).researched.append(&"sailing")
	assert_true(upgrade.validate(_state))
	var wood: int = _state.stockpile_of(ME).amount(&"wood")
	upgrade.apply(_state)
	assert_eq(_state.building_level(WATER), 2)
	assert_eq(wood - _state.stockpile_of(ME).amount(&"wood"), _type(&"fishery").upgrade_cost[&"wood"])
	assert_eq(Economy.income(_state, ME)[&"food"], _type(&"fishery").yield_per_turn[&"food"] + 1)
	_next_round()
	assert_false(UpgradeBuildingCommand.create(ME, WATER).validate(_state), "one level per technology")

