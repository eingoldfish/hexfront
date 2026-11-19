extends GutTest
## Harbours, boarding, sailing, landing and battles at sea (ADR 0022).
##
## The map: grassland with a strait of shallow water (q = 2 and 3) and deep ocean beyond it
## (q = 4), then land again from q = 5 on. HOME is a city on the west shore with a harbour.

const ME: int = BattleTestWorld.ME
const OTHER: int = BattleTestWorld.OTHER
const HOME: Vector2i = Vector2i(0, 0)
const HARBOR: Vector2i = Vector2i(1, 0)
const WATER: Vector2i = Vector2i(2, 0)
const FAR_WATER: Vector2i = Vector2i(3, 0)
const DEEP: Vector2i = Vector2i(4, 0)

var _state: GameState


func before_each() -> void:
	_state = BattleTestWorld.state()
	for hex: Vector2i in _state.map.all_hexes():
		if hex.x == 2 or hex.x == 3:
			_state.map.set_climate(hex, &"shallow_water")
		elif hex.x == 4:
			_state.map.set_climate(hex, &"deep_ocean")
	_state.add_city(HOME, ME, true)
	_state.buildings[HARBOR] = &"harbor"
	_state.research_of(ME).researched.append(&"sailing")
	_state.research_of(OTHER).researched.append(&"sailing")
	_state.stockpile_of(ME).add({&"gold": 100, &"wood": 100} as Dictionary[StringName, int])


func _army(owner: int, hex: Vector2i, types: Array = [&"infantry"]) -> Army:
	var army: Army = BattleTestWorld.army(_state, owner, hex, types)
	army.movement_left = SeaTravel.turn_movement(_state, army)
	return army


func _move(army: Army, target: Vector2i) -> MoveArmyCommand:
	return MoveArmyCommand.create(army.owner_id, army.id, target)


# --- Data ---


func test_naval_rules_point_to_things_that_exist() -> void:
	var rules: GameRules = GameRules.load_default()
	assert_not_null(rules.buildings.find(rules.naval.harbor_building_id))
	assert_gt(rules.naval.water_move_cost, 0)
	for climate_id: StringName in rules.naval.water_access:
		assert_gte(rules.terrain.climate_index(climate_id), 0, String(climate_id))
		assert_true(rules.terrain.climates[rules.terrain.climate_index(climate_id)].is_water)
		assert_not_null(rules.techs.find(rules.naval.water_access[climate_id]))
	for climate: TerrainClimate in rules.terrain.climates:
		if climate.is_water:
			assert_true(rules.naval.water_access.has(climate.id), "%s can never be sailed" % climate.id)


func test_a_ship_is_faster_than_an_army_on_land() -> void:
	var rules: GameRules = GameRules.load_default()
	var grass: TerrainClimate = rules.terrain.climates[rules.terrain.climate_index(&"grassland")]
	var infantry: UnitType = rules.units.find(&"infantry")
	@warning_ignore("integer_division")
	assert_gt(rules.naval.ship_movement_points / rules.naval.water_move_cost, infantry.movement_points / grass.move_cost)


func test_deep_water_needs_the_second_technology() -> void:
	var techs: TechCatalog = TechCatalog.load_default()
	var naval: NavalRules = NavalRules.load_default()
	assert_has(techs.find(naval.water_access[&"deep_ocean"]).requires, naval.water_access[&"shallow_water"])


# --- Harbour ---


func test_a_harbour_is_built_on_the_coast_of_the_own_territory() -> void:
	_state.buildings.erase(HARBOR)
	assert_true(BuildOnTileCommand.create(ME, HARBOR, &"harbor").validate(_state))
	assert_false(BuildOnTileCommand.create(ME, Vector2i(-1, 0), &"harbor").validate(_state), "no water next to it")
	BuildOnTileCommand.create(ME, HARBOR, &"harbor").apply(_state)
	assert_true(SeaTravel.has_harbor_of(_state, ME, HARBOR))
	assert_false(SeaTravel.has_harbor_of(_state, OTHER, HARBOR))


func test_a_harbour_needs_its_technology() -> void:
	_state.buildings.erase(HARBOR)
	_state.research_of(ME).researched.clear()
	assert_false(BuildOnTileCommand.create(ME, HARBOR, &"harbor").validate(_state))


func test_a_harbour_changes_hands_with_its_city() -> void:
	_state.city_at(HOME).owner_id = OTHER
	assert_false(SeaTravel.has_harbor_of(_state, ME, HARBOR))
	assert_true(SeaTravel.has_harbor_of(_state, OTHER, HARBOR))


func test_coast_is_land_next_to_water() -> void:
	assert_true(SeaTravel.is_coast(_state.map, HARBOR))
	assert_false(SeaTravel.is_coast(_state.map, HOME))
	assert_false(SeaTravel.is_coast(_state.map, WATER), "water is no coast")


# --- Boarding ---


func test_an_army_boards_its_ship_from_a_harbour() -> void:
	var army: Army = _army(ME, HARBOR)
	var command: MoveArmyCommand = _move(army, WATER)
	assert_true(command.validate(_state))
	command.apply(_state)
	assert_eq(army.hex, WATER)
	assert_true(SeaTravel.is_at_sea(_state, army))
	assert_eq(army.movement_left, 0, "boarding takes the rest of the turn")


func test_boarding_is_shown_as_a_reachable_tile() -> void:
	var army: Army = _army(ME, HARBOR)
	assert_true(ArmyMovement.reachable(_state, army).has(WATER))
	assert_false(ArmyMovement.reachable(_state, army).has(FAR_WATER), "only the water next to the harbour")


func test_what_keeps_an_army_on_land() -> void:
	var beach: Army = _army(ME, Vector2i(1, 1))
	assert_false(_move(beach, Vector2i(2, 1)).validate(_state), "no harbour here")
	assert_false(ArmyMovement.reachable(_state, beach).has(Vector2i(2, 1)))
	var army: Army = _army(ME, HARBOR)
	assert_false(_move(army, FAR_WATER).validate(_state), "not next to the harbour")
	_state.research_of(ME).researched.clear()
	assert_false(_move(army, WATER).validate(_state), "no ships without the technology")
	_state.research_of(ME).researched.append(&"sailing")
	army.movement_left = 0
	assert_false(_move(army, WATER).validate(_state), "no movement left")


func test_a_foreign_harbour_is_no_way_to_sea() -> void:
	_state.city_at(HOME).owner_id = OTHER
	var army: Army = _army(ME, HARBOR)
	assert_false(_move(army, WATER).validate(_state))


func test_an_army_can_walk_to_the_harbour_and_board_in_one_turn() -> void:
	var army: Army = _army(ME, HOME)
	_move(army, HARBOR).apply(_state)
	assert_gt(army.movement_left, 0)
	assert_true(_move(army, WATER).validate(_state))


# --- Sailing ---


func test_a_ship_sails_with_its_own_movement() -> void:
	var ship: Army = _army(ME, WATER, [&"artillery"])
	assert_eq(ship.movement_left, _state.rules.naval.ship_movement_points, "whatever troops it carries")
	_move(ship, Vector2i(2, -3)).apply(_state)
	assert_eq(ship.hex, Vector2i(2, -3))
	assert_eq(ship.movement_left, _state.rules.naval.ship_movement_points - 3 * _state.rules.naval.water_move_cost)


func test_a_new_turn_gives_a_ship_the_ships_movement() -> void:
	var ship: Army = _army(ME, WATER)
	var land: Army = _army(ME, HOME)
	ship.movement_left = 0
	land.movement_left = 0
	EndTurnCommand.create(ME).apply(_state)
	EndTurnCommand.create(OTHER).apply(_state)
	assert_eq(ship.movement_left, _state.rules.naval.ship_movement_points)
	assert_eq(land.movement_left, land.movement_points(_state.rules.units))


func test_deep_water_is_closed_until_researched() -> void:
	var ship: Army = _army(ME, FAR_WATER)
	assert_false(_move(ship, DEEP).validate(_state))
	assert_false(ArmyMovement.reachable(_state, ship).has(DEEP))
	_state.research_of(ME).researched.append(&"deep_sea")
	assert_true(_move(ship, DEEP).validate(_state))


func test_ships_do_not_sail_through_each_other() -> void:
	var ship: Army = _army(ME, WATER)
	_army(ME, Vector2i(2, -1))
	assert_false(_move(ship, Vector2i(2, -1)).validate(_state), "an own ship is there")


# --- Landing ---


func test_a_ship_lands_its_army_and_is_gone() -> void:
	_state.research_of(ME).researched.append(&"deep_sea")
	var ship: Army = _army(ME, WATER)
	var shore: Vector2i = Vector2i(5, 0)
	var command: MoveArmyCommand = _move(ship, shore)
	assert_true(command.validate(_state), "over the strait and onto the far shore")
	command.apply(_state)
	assert_eq(ship.hex, shore)
	assert_false(SeaTravel.is_at_sea(_state, ship))
	assert_eq(ship.movement_left, 0, "landing takes the rest of the turn")


func test_landing_tiles_are_shown_as_reachable() -> void:
	var ship: Army = _army(ME, WATER)
	var reachable: Dictionary[Vector2i, int] = ArmyMovement.reachable(_state, ship)
	assert_true(reachable.has(HARBOR), "the shore next to the ship")
	assert_true(reachable.has(Vector2i(1, -2)), "a shore farther along")
	assert_false(reachable.has(HOME), "inland is out of reach from a ship")
	for hex: Vector2i in reachable:
		assert_true(_move(ship, hex).validate(_state), str(hex))


func test_reachable_tiles_at_sea_agree_with_the_command() -> void:
	var ship: Army = _army(ME, WATER)
	ship.movement_left = 2
	var reachable: Dictionary[Vector2i, int] = ArmyMovement.reachable(_state, ship)
	for hex: Vector2i in _state.map.all_hexes():
		assert_eq(reachable.has(hex), _move(ship, hex).validate(_state), str(hex))


func test_a_landed_army_is_stranded_without_a_harbour() -> void:
	_state.research_of(ME).researched.append(&"deep_sea")
	var ship: Army = _army(ME, WATER)
	_move(ship, Vector2i(5, 0)).apply(_state)
	ship.movement_left = ship.movement_points(_state.rules.units)
	assert_false(_move(ship, DEEP).validate(_state), "no harbour on this shore")
	assert_false(ArmyMovement.reachable(_state, ship).has(DEEP))


func test_nobody_lands_on_an_army_or_in_a_foreign_city() -> void:
	var ship: Army = _army(ME, WATER)
	_army(OTHER, Vector2i(1, 1))
	_army(ME, Vector2i(1, -1))
	_state.add_city(Vector2i(1, 2), OTHER, false)
	assert_false(_move(ship, Vector2i(1, 1)).validate(_state), "a foreign army: no attack from the water")
	assert_false(AttackArmyCommand.create(ME, ship.id, Vector2i(1, 1)).validate(_state))
	assert_false(_move(ship, Vector2i(1, -1)).validate(_state), "an own army: no room")
	var near_city: Army = _army(ME, Vector2i(2, 2))
	assert_false(_move(near_city, Vector2i(1, 2)).validate(_state), "a foreign city")
	assert_false(AttackArmyCommand.create(ME, near_city.id, Vector2i(1, 2)).validate(_state))


func test_landing_needs_movement_to_spare() -> void:
	var ship: Army = _army(ME, Vector2i(2, -3))
	ship.movement_left = 2
	assert_true(_move(ship, Vector2i(1, -1)).validate(_state), "one tile of water, then the landing")
	assert_false(_move(ship, Vector2i(1, 0)).validate(_state), "two tiles of water leave nothing for the landing")


func test_a_ship_cannot_land_on_mountains_its_troops_cannot_climb() -> void:
	_state.map.set_relief(Vector2i(1, -1), &"mountains")
	var ship: Army = _army(ME, Vector2i(2, -1))
	assert_false(_move(ship, Vector2i(1, -1)).validate(_state))


# --- Land and sea do not fight ---


func test_land_cannot_attack_a_ship_and_a_ship_cannot_attack_land() -> void:
	var ship: Army = _army(OTHER, WATER)
	var land: Army = _army(ME, HARBOR)
	assert_false(AttackArmyCommand.create(ME, land.id, WATER).validate(_state))
	assert_does_not_have(ArmyMovement.attackable(_state, land), WATER)
	EndTurnCommand.create(ME).apply(_state)
	assert_false(AttackArmyCommand.create(OTHER, ship.id, HARBOR).validate(_state))
	assert_does_not_have(ArmyMovement.attackable(_state, ship), HARBOR)


func test_a_harbour_with_a_foreign_ship_in_front_is_blocked() -> void:
	_army(OTHER, WATER)
	var land: Army = _army(ME, HARBOR)
	assert_false(_move(land, WATER).validate(_state))


# --- Battles at sea ---


func test_a_ship_attacks_a_ship() -> void:
	var mine: Army = _army(ME, WATER, [&"infantry", &"infantry"])
	var theirs: Army = _army(OTHER, Vector2i(2, -2))
	assert_has(ArmyMovement.attackable(_state, mine), theirs.hex)
	var attack: AttackArmyCommand = AttackArmyCommand.create(ME, mine.id, theirs.hex)
	assert_true(attack.validate(_state))
	attack.apply(_state)
	assert_not_null(_state.pending_battle)
	assert_eq(mine.hex, Vector2i(2, -1), "the attacker sails up next to the defender")
	var result: BattleResolvedCommand = AutoResolve.resolve(_state)
	assert_true(result.validate(_state))
	result.apply(_state)
	assert_null(_state.pending_battle)


func test_the_loser_of_a_sea_battle_goes_down_with_the_ship() -> void:
	var mine: Army = _army(ME, WATER, [&"infantry", &"infantry"])
	var theirs: Army = _army(OTHER, Vector2i(2, -1))
	AttackArmyCommand.create(ME, mine.id, theirs.hex).apply(_state)
	BattleResolvedCommand.create(ME, BattleOutcome.ATTACKER_WON, [8, 5] as Array[int], [0] as Array[int]).apply(_state)
	assert_null(_state.find_army(theirs.id), "the army is destroyed with its ship")
	assert_eq(mine.hex, Vector2i(2, -1))
	assert_true(SeaTravel.is_at_sea(_state, mine))


# --- Other rules at sea ---


func test_nothing_is_split_or_merged_at_sea() -> void:
	var ship: Army = _army(ME, WATER, [&"infantry", &"infantry"])
	var other: Army = _army(ME, Vector2i(2, -1))
	var one: Array[int] = [0]
	assert_false(MoveUnitsCommand.create(ME, ship.id, one, Vector2i(2, 1)).validate(_state), "no second ship")
	assert_false(MoveUnitsCommand.create(ME, other.id, one, WATER).validate(_state), "no merging of ships")
	assert_false(MoveUnitsCommand.create(ME, ship.id, one, HARBOR).validate(_state), "no landing in parts")
	assert_eq(ArmySplit.reachable(_state, ship, one).size(), 0)
	assert_eq(ArmySplit.joinable(_state, ship, ArmySplit.all_indices(ship)).size(), 0)


func test_part_of_an_army_does_not_board() -> void:
	var army: Army = _army(ME, HARBOR, [&"infantry", &"infantry"])
	var one: Array[int] = [0]
	assert_false(MoveUnitsCommand.create(ME, army.id, one, WATER).validate(_state))
	assert_does_not_have(ArmySplit.reachable(_state, army, one), WATER)


func test_no_road_is_built_at_sea() -> void:
	var ship: Army = _army(ME, WATER)
	assert_false(BuildRoadCommand.create(ME, ship.id).validate(_state))


func test_a_ship_explores_what_it_sees() -> void:
	_state.explored.erase(ME)
	var ship: Army = _army(ME, WATER)
	# The owner knows the water up to the tile the ship sails to, and nothing beyond.
	FogOfWar.reveal_around(_state, ME, WATER, 3)
	var far: Vector2i = Vector2i(2, -3 - ship.sight_radius(_state.rules.units))
	assert_false(FogOfWar.is_explored(_state, ME, far))
	_move(ship, Vector2i(2, -3)).apply(_state)
	assert_true(FogOfWar.is_explored(_state, ME, far))
