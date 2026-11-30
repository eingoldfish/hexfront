extends GutTest
## The tech tree: data, researching and what technologies change (ADR 0021).

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
const HOME: Vector2i = Vector2i.ZERO

var _state: GameState
var _techs: TechCatalog


func before_each() -> void:
	_state = BattleTestWorld.state()
	_techs = _state.rules.techs
	_state.add_city(HOME, ME, true)
	_state.stockpile_of(ME).add({&"gold": 500, &"food": 100, &"wood": 100, &"iron": 100} as Dictionary[StringName, int])


func _start(tech_id: StringName, player_id: int = ME) -> StartResearchCommand:
	return StartResearchCommand.create(player_id, tech_id)


## Both players end their turn: it is ME's turn again, one round later.
func _next_round() -> Array[GameEvent]:
	EndTurnCommand.create(ME).apply(_state)
	return EndTurnCommand.create(OTHER).apply(_state)


func _research(tech_id: StringName) -> void:
	_state.research_of(ME).researched.append(tech_id)


# --- Data ---


func test_the_tree_of_the_game_is_sound() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_eq(rules.techs.problems(rules.resources, rules.units, rules.buildings), PackedStringArray())
	assert_gt(rules.techs.techs.size(), 5)
	assert_eq(rules.techs.branch_names.size(), 6, "six branches (ADR 0021)")
	assert_between(rules.techs.price_percent_per_extra_city, 1, 99)


func test_every_technology_does_something_and_costs_something() -> void:
	var rules: GameRules = GameRules.load_default()
	for tech: TechType in rules.techs.techs:
		assert_ne(tech.display_name, "", String(tech.id))
		assert_false(tech.cost.is_empty(), "%s is free" % tech.id)
		# Some technologies work through what refers to them: a building, a kind of water.
		var opens_building: bool = rules.buildings.building_types.any(
			func(type: BuildingType) -> bool: return type.required_tech_id == tech.id)
		var opens_water: bool = rules.naval.water_access.values().has(tech.id)
		assert_true(
			not tech.unlocks_unit_ids.is_empty() or tech.army_size_bonus > 0
			or not tech.building_yield_bonus.is_empty() or tech.builds_bridges
			or opens_building or opens_water or not tech.unlocks_improvement_ids.is_empty(),
			"%s has no effect" % tech.id
		)
		assert_ne(TechDialog.effect_text(rules, tech), "", "%s tells the player nothing" % tech.id)


func test_early_technologies_are_quick_later_ones_take_longer() -> void:
	var techs: TechCatalog = TechCatalog.load_default()
	for tech: TechType in techs.techs:
		assert_between(tech.research_turns, 1, 3, String(tech.id))
		for required: StringName in tech.requires:
			assert_gte(tech.research_turns, techs.find(required).research_turns, "%s after %s" % [tech.id, required])


func test_players_start_with_infantry_only() -> void:
	var rules: GameRules = GameRules.load_default()
	var open: Array[StringName] = []
	for type: UnitType in rules.units.unit_types:
		if type.is_trainable and rules.techs.unlocking_tech(type.id) == null:
			open.append(type.id)
	assert_eq(open, [&"infantry"] as Array[StringName])
	for type_id: StringName in rules.army.starting_units:
		assert_has(open, type_id)


func test_a_broken_tree_reports_its_problems() -> void:
	var rules: GameRules = GameRules.load_default()
	var catalog: TechCatalog = rules.techs.duplicate()
	var first: TechType = catalog.techs[0].duplicate()
	var second: TechType = catalog.techs[1].duplicate()
	first.requires = [second.id] as Array[StringName]
	second.requires = [first.id] as Array[StringName]
	second.unlocks_unit_ids = [&"dragoons"] as Array[StringName]
	second.branch = &"alchemy"
	var techs: Array[TechType] = [first, second]
	catalog.techs = techs
	var problems: String = "\n".join(catalog.problems(rules.resources, rules.units, rules.buildings))
	assert_string_contains(problems, "circle")
	assert_string_contains(problems, "unknown troop 'dragoons'")
	assert_string_contains(problems, "unknown branch 'alchemy'")


# --- Researching ---


func test_research_is_paid_at_the_start_and_takes_its_time() -> void:
	var tech: TechType = _techs.find(&"mining")
	assert_gt(tech.research_turns, 1)
	var gold: int = _state.stockpile_of(ME).amount(&"gold")
	var command: StartResearchCommand = _start(&"mining")
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_true(events[0] is ResearchStartedEvent)
	assert_eq(_state.stockpile_of(ME).amount(&"gold"), gold - tech.cost[&"gold"])
	assert_eq(_state.research_of(ME).current_id, &"mining")
	for _i: int in tech.research_turns - 1:
		_next_round()
		assert_false(_state.research_of(ME).has(&"mining"))
	var done: Array[GameEvent] = _next_round()
	assert_true(_state.research_of(ME).has(&"mining"))
	assert_false(_state.research_of(ME).is_researching())
	assert_true(done.any(func(event: GameEvent) -> bool: return event is TechResearchedEvent))


func test_a_quick_technology_is_done_next_turn() -> void:
	_start(&"horsemanship").apply(_state)
	EndTurnCommand.create(ME).apply(_state)
	assert_false(_state.research_of(ME).has(&"horsemanship"), "the other player's turn began, not mine")
	EndTurnCommand.create(OTHER).apply(_state)
	assert_true(_state.research_of(ME).has(&"horsemanship"))


func test_what_stops_research() -> void:
	assert_false(_start(&"alchemy").validate(_state), "unknown technology")
	assert_false(_start(&"gun_founding").validate(_state), "mining is missing")
	assert_false(_start(&"horsemanship", OTHER).validate(_state), "not their turn")
	_start(&"horsemanship").apply(_state)
	assert_false(_start(&"mining").validate(_state), "one technology at a time")
	_next_round()
	assert_false(_start(&"horsemanship").validate(_state), "already researched")
	_state.stockpiles.erase(ME)
	assert_false(_start(&"mining").validate(_state), "cannot pay")


func test_requirements_open_the_next_technology() -> void:
	var gun: TechType = _techs.find(&"gun_founding")
	assert_eq(Research.missing_requirements(_state, ME, gun), [&"mining"] as Array[StringName])
	assert_does_not_have(Research.available(_state, ME), gun)
	_research(&"mining")
	assert_has(Research.available(_state, ME), gun)
	assert_true(_start(&"gun_founding").validate(_state))


func test_research_is_each_players_own() -> void:
	_research(&"horsemanship")
	assert_false(_state.research_of(OTHER).has(&"horsemanship"))
	assert_false(Research.is_unit_unlocked(_state, OTHER, &"cavalry"))


# --- Price ---


func test_more_cities_make_research_dearer_but_less_than_in_step() -> void:
	var tech: TechType = _techs.find(&"horsemanship")
	var one: int = Research.price(_state, ME, tech)[&"gold"]
	assert_eq(one, tech.cost[&"gold"])
	_state.add_city(Vector2i(4, 0), ME, false)
	var two: int = Research.price(_state, ME, tech)[&"gold"]
	assert_gt(two, one)
	assert_lt(two, 2 * one, "twice the cities, less than twice the price")
	_state.add_city(Vector2i(-4, 0), OTHER, false)
	assert_eq(Research.price(_state, ME, tech)[&"gold"], two, "other players' cities do not count")


func test_the_price_is_rounded_up() -> void:
	var catalog: TechCatalog = _techs.duplicate()
	catalog.price_percent_per_extra_city = 25
	var tech: TechType = TechType.new()
	tech.cost = {&"gold": 10} as Dictionary[StringName, int]
	assert_eq(catalog.price_for(tech, 1)[&"gold"], 10)
	assert_eq(catalog.price_for(tech, 2)[&"gold"], 13, "12.5 rounded up")
	assert_eq(catalog.price_for(tech, 0)[&"gold"], 10, "no city: the base price")


# --- Effects ---


func test_troops_open_with_their_technology() -> void:
	assert_false(TrainUnitCommand.create(ME, _state.city_at(HOME).id, &"cavalry").validate(_state))
	assert_eq(CityTraining.trainable_types(_state, ME).size(), 1)
	_research(&"horsemanship")
	assert_true(TrainUnitCommand.create(ME, _state.city_at(HOME).id, &"cavalry").validate(_state))
	assert_eq(CityTraining.trainable_types(_state, ME).size(), 2)


func test_staff_work_makes_armies_bigger() -> void:
	var base: int = _state.rules.army.max_units_per_army
	assert_eq(Research.max_units_per_army(_state, ME), base)
	_research(&"staff")
	assert_eq(Research.max_units_per_army(_state, ME), base + _techs.find(&"staff").army_size_bonus)
	_research(&"general_staff")
	assert_eq(Research.max_units_per_army(_state, ME), base + _techs.total_army_size_bonus())
	assert_eq(Research.max_units_per_army(_state, OTHER), base)


func test_a_bigger_army_can_be_merged_trained_into_and_saved() -> void:
	_research(&"staff")
	var big: Army = BattleTestWorld.army(_state, ME, HOME, [&"infantry", &"infantry", &"infantry", &"infantry"])
	var small: Army = BattleTestWorld.army(_state, ME, Vector2i(1, 0), [&"infantry"])
	var join: MoveUnitsCommand = MoveUnitsCommand.create(ME, small.id, [0] as Array[int], HOME)
	assert_true(join.validate(_state), "a fifth troop fits now")
	join.apply(_state)
	TrainUnitCommand.create(ME, _state.city_at(HOME).id, &"infantry").apply(_state)
	_next_round()
	assert_eq(big.units.size(), 6)
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))


func test_a_big_army_can_fight_a_computed_and_a_played_battle() -> void:
	_research(&"staff")
	_research(&"general_staff")
	var types: Array[StringName] = []
	for _i: int in Research.max_units_per_army(_state, ME):
		types.append(&"infantry")
	var big: Army = _state.add_army(ME, HOME, types)
	BattleTestWorld.army(_state, OTHER, Vector2i(1, 0), [&"infantry"])
	AttackArmyCommand.create(ME, big.id, Vector2i(1, 0)).apply(_state)
	var sim: BattleSim = BattleSim.from_state(_state, ME)
	for _step: int in 50:
		sim.step()
	assert_gt(sim.figures.size(), 8 * 8, "every figure of the eight troops has a place")
	var result: BattleResolvedCommand = AutoResolve.resolve(_state)
	assert_true(result.validate(_state))


# --- Building upgrades ---


func _upgrade(hex: Vector2i, player_id: int = ME) -> UpgradeBuildingCommand:
	return UpgradeBuildingCommand.create(player_id, hex)


func test_buildings_that_can_be_improved_have_an_upgrade_price() -> void:
	var rules: GameRules = GameRules.load_default()
	var improvable: int = 0
	for building: BuildingType in rules.buildings.building_types:
		assert_true(rules.resources.is_amount_list(building.upgrade_cost), String(building.id))
		if not Research.building_upgrade_techs(rules, building).is_empty():
			improvable += 1
			assert_false(building.upgrade_cost.is_empty(), "%s upgrades for free" % building.id)
	assert_gte(improvable, 3)


func test_research_alone_changes_no_building() -> void:
	var farm: BuildingType = _state.rules.buildings.find(&"farm")
	_state.buildings[Vector2i(1, 0)] = &"farm"
	var before: int = Economy.income(_state, ME)[&"food"]
	assert_eq(Research.max_building_level(_state, ME, farm), 1)
	_research(&"crop_rotation")
	assert_eq(Economy.income(_state, ME)[&"food"], before, "the field must be upgraded first")
	assert_eq(_state.building_level(Vector2i(1, 0)), 1)
	assert_eq(Research.max_building_level(_state, ME, farm), 2)
	assert_eq(Research.max_building_level(_state, OTHER, farm), 1)


func test_every_building_is_upgraded_on_its_own_and_paid_for() -> void:
	var farm: BuildingType = _state.rules.buildings.find(&"farm")
	var first: Vector2i = Vector2i(1, 0)
	var second: Vector2i = Vector2i(0, 1)
	_state.buildings[first] = &"farm"
	_state.buildings[second] = &"farm"
	_research(&"crop_rotation")
	var food: int = Economy.income(_state, ME)[&"food"]
	var wood: int = _state.stockpile_of(ME).amount(&"wood")
	var command: UpgradeBuildingCommand = _upgrade(first)
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	var bonus: int = int(_techs.find(&"crop_rotation").building_yield_bonus[&"farm"][&"food"])
	assert_eq(_state.building_level(first), 2)
	assert_eq(_state.building_level(second), 1, "the other field is untouched")
	assert_eq(Economy.income(_state, ME)[&"food"], food + bonus)
	assert_eq(_state.stockpile_of(ME).amount(&"wood"), wood - farm.upgrade_cost[&"wood"])
	assert_true(events[0] is BuildingUpgradedEvent)
	assert_eq((events[0] as BuildingUpgradedEvent).new_level, 2)
	assert_eq(farm.yield_per_turn[&"food"], 2, "the data itself is not changed")


func test_what_stops_a_building_upgrade() -> void:
	var field: Vector2i = Vector2i(1, 0)
	assert_false(_upgrade(field).validate(_state), "nothing stands there")
	_state.buildings[field] = &"farm"
	assert_false(_upgrade(field).validate(_state), "not researched")
	_research(&"crop_rotation")
	assert_true(_upgrade(field).validate(_state))
	assert_false(_upgrade(field, OTHER).validate(_state), "not their land, not their turn")
	_state.stockpiles.erase(ME)
	assert_false(_upgrade(field).validate(_state), "cannot pay")
	_state.stockpile_of(ME).add({&"wood": 50} as Dictionary[StringName, int])
	_upgrade(field).apply(_state)
	assert_false(_upgrade(field).validate(_state), "the tree has no further level")


func test_an_upgrade_is_the_one_thing_done_on_its_tile_this_turn() -> void:
	var field: Vector2i = Vector2i(1, 0)
	_research(&"crop_rotation")
	_state.stockpile_of(ME).add({&"wood": 50} as Dictionary[StringName, int])
	BuildOnTileCommand.create(ME, field, &"farm").apply(_state)
	assert_false(_upgrade(field).validate(_state), "built this turn")
	_next_round()
	assert_true(_upgrade(field).validate(_state))
	_upgrade(field).apply(_state)
	assert_true(_state.worked_tiles.has(field))


func test_a_building_keeps_its_level_when_its_city_is_taken() -> void:
	var field: Vector2i = Vector2i(1, 0)
	_state.buildings[field] = &"farm"
	_research(&"crop_rotation")
	_upgrade(field).apply(_state)
	var yields: int = Economy.income(_state, ME)[&"food"]
	_state.city_at(HOME).owner_id = OTHER
	assert_eq(Economy.income(_state, OTHER)[&"food"], yields, "what was built into it stays")
	EndTurnCommand.create(ME).apply(_state)
	assert_false(_upgrade(field, OTHER).validate(_state), "but the new owner cannot go higher without the research")


func test_building_levels_survive_saving() -> void:
	var field: Vector2i = Vector2i(1, 0)
	_state.buildings[field] = &"farm"
	_state.buildings[Vector2i(0, 1)] = &"farm"
	_research(&"crop_rotation")
	_upgrade(field).apply(_state)
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var restored: GameState = GameState.from_dict(data)
	assert_eq(restored.building_level(field), 2)
	assert_eq(restored.building_level(Vector2i(0, 1)), 1)
	assert_eq(restored.building_level(Vector2i(3, 3)), 0, "nothing stands there")
	for change: Callable in [
		func(d: Dictionary) -> void: d["buildings"][0]["level"] = 0,
		func(d: Dictionary) -> void: d["buildings"][0]["level"] = 9,
		func(d: Dictionary) -> void: d["buildings"][0].erase("level"),
	]:
		var broken: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
		change.call(broken)
		assert_false(GameState.is_valid_dict(broken))


func test_the_upgrade_command_survives_the_codec() -> void:
	_state.buildings[Vector2i(1, 0)] = &"farm"
	_research(&"crop_rotation")
	var decoded: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(_upgrade(Vector2i(1, 0)).to_dict())))
	assert_true(decoded is UpgradeBuildingCommand)
	assert_eq((decoded as UpgradeBuildingCommand).hex, Vector2i(1, 0))
	assert_true(decoded.validate(_state))


func test_bridge_building_takes_the_extra_cost_off_roads_at_rivers() -> void:
	_state.map.set_river(Vector2i(2, 0), Vector2i(3, 0), true)
	var plain: Dictionary[StringName, int] = Research.road_cost(_state, ME, Vector2i(-2, 0))
	assert_ne(Research.road_cost(_state, ME, Vector2i(2, 0)), plain)
	_research(&"bridge_building")
	assert_eq(Research.road_cost(_state, ME, Vector2i(2, 0)), plain)
	assert_ne(Research.road_cost(_state, OTHER, Vector2i(2, 0)), plain)


# --- Save and codec ---


func test_research_survives_saving() -> void:
	_research(&"horsemanship")
	_start(&"mining").apply(_state)
	var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_true(GameState.is_valid_dict(data))
	var restored: PlayerResearch = GameState.from_dict(data).research_of(ME)
	assert_eq(restored.researched, [&"horsemanship"] as Array[StringName])
	assert_eq(restored.current_id, &"mining")
	assert_eq(restored.turns_left, _techs.find(&"mining").research_turns)


func test_saves_with_impossible_research_are_rejected() -> void:
	_research(&"horsemanship")
	_start(&"mining").apply(_state)
	var me: String = str(ME)
	for change: Callable in [
		func(d: Dictionary) -> void: d.erase("research"),
		func(d: Dictionary) -> void: d["research"].erase(me),
		func(d: Dictionary) -> void: d["research"][me]["researched"] = ["alchemy"],
		func(d: Dictionary) -> void: d["research"][me]["researched"] = ["horsemanship", "horsemanship"],
		func(d: Dictionary) -> void: d["research"][me]["researched"] = ["gun_founding"],
		func(d: Dictionary) -> void: d["research"][me]["current_id"] = "horsemanship",
		func(d: Dictionary) -> void: d["research"][me]["current_id"] = "alchemy",
		func(d: Dictionary) -> void: d["research"][me]["turns_left"] = 0,
		func(d: Dictionary) -> void: d["research"][me]["current_id"] = "",
	]:
		var data: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
		change.call(data)
		assert_false(GameState.is_valid_dict(data))


func test_the_research_command_survives_the_codec() -> void:
	var decoded: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(_start(&"horsemanship").to_dict())))
	assert_true(decoded is StartResearchCommand)
	assert_eq((decoded as StartResearchCommand).tech_id, &"horsemanship")
	assert_true(decoded.validate(_state))
