extends GutTest
## Roads per ADR 0008 on a hand-made grassland map.

const RADIUS: int = 6
const ME: int = 1
const OTHER: int = 2

var _state: GameState
var _catalog: TerrainCatalog


func before_each() -> void:
	_catalog = TerrainCatalog.load_default()
	_state = GameState.new()
	_state.players = [PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true)] as Array[PlayerState]
	_state.map = HexMap.create(RADIUS, _catalog)
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	FogOfWar.reveal_all(_state, ME)
	FogOfWar.reveal_all(_state, OTHER)
	# Roads cost resources (ADR 0019); these tests are not about paying.
	_state.stockpile_of(ME).add(_state.rules.economy.starting_stockpile)


func _flat_cost() -> int:
	return _catalog.climates[_catalog.climate_index(&"grassland")].move_cost


func test_step_between_road_tiles_costs_road_cost() -> void:
	_state.map.set_road(Vector2i.ZERO, true)
	_state.map.set_road(Vector2i(1, 0), true)
	assert_eq(_state.map.land_move_cost(Vector2i.ZERO, Vector2i(1, 0), false), _catalog.road_move_cost)
	assert_lt(_catalog.road_move_cost, _flat_cost(), "roads must be faster than open land")


func test_road_needs_both_ends() -> void:
	_state.map.set_road(Vector2i.ZERO, true)
	assert_eq(_state.map.land_move_cost(Vector2i.ZERO, Vector2i(1, 0), false), _flat_cost())
	assert_eq(_state.map.land_move_cost(Vector2i(1, 0), Vector2i.ZERO, false), _flat_cost())


func test_road_ignores_hills_forest_and_river() -> void:
	var to: Vector2i = Vector2i(1, 0)
	_state.map.set_relief(to, &"hills")
	_state.map.set_forest(to, true)
	_state.map.set_river(Vector2i.ZERO, to, true)
	_state.map.set_road(Vector2i.ZERO, true)
	_state.map.set_road(to, true)
	assert_eq(_state.map.land_move_cost(Vector2i.ZERO, to, false), _catalog.road_move_cost)


func test_road_never_opens_blocked_terrain() -> void:
	_state.map.set_road(Vector2i.ZERO, true)
	for blocked: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		_state.map.set_road(blocked, true)
	_state.map.set_relief(Vector2i(1, 0), &"high_mountains")
	_state.map.set_relief(Vector2i(0, 1), &"mountains")
	assert_eq(_state.map.land_move_cost(Vector2i.ZERO, Vector2i(1, 0), true), HexPathfinder.IMPASSABLE)
	assert_eq(_state.map.land_move_cost(Vector2i.ZERO, Vector2i(0, 1), false), HexPathfinder.IMPASSABLE)
	assert_eq(_state.map.land_move_cost(Vector2i.ZERO, Vector2i(0, 1), true), _catalog.road_move_cost, "climbers use it")


func test_build_road_uses_up_movement() -> void:
	var army: Army = _state.add_army(ME, Vector2i(2, 0), [&"infantry"] as Array[StringName])
	var command: BuildRoadCommand = BuildRoadCommand.create(ME, army.id)
	assert_true(command.validate(_state))
	command.apply(_state)
	assert_true(_state.map.has_road(Vector2i(2, 0)))
	assert_eq(army.movement_left, 0)


func test_build_road_rules() -> void:
	var mine: Army = _state.add_army(ME, Vector2i.ZERO, [&"infantry"] as Array[StringName])
	var theirs: Army = _state.add_army(OTHER, Vector2i(3, 0), [&"infantry"] as Array[StringName])
	assert_false(BuildRoadCommand.create(ME, theirs.id).validate(_state), "not my army")
	assert_false(BuildRoadCommand.create(OTHER, theirs.id).validate(_state), "not their turn")
	assert_false(BuildRoadCommand.create(ME, 999).validate(_state), "unknown army")
	mine.movement_left = 0
	assert_false(BuildRoadCommand.create(ME, mine.id).validate(_state), "no movement left")
	mine.movement_left = 1
	_state.map.set_road(mine.hex, true)
	assert_false(BuildRoadCommand.create(ME, mine.id).validate(_state), "road already there")


func test_roads_speed_up_armies() -> void:
	for q: int in range(-3, 4):
		_state.map.set_road(Vector2i(q, 0), true)
	var army: Army = _state.add_army(ME, Vector2i(-3, 0), [&"infantry"] as Array[StringName])
	@warning_ignore("integer_division")
	var road_steps: int = army.movement_left / _catalog.road_move_cost
	assert_true(MoveArmyCommand.create(ME, army.id, Vector2i(-3 + road_steps, 0)).validate(_state))
	@warning_ignore("integer_division")
	assert_gt(road_steps, army.movement_left / _flat_cost(), "farther on roads than off them")


func test_roads_survive_save_and_codec() -> void:
	_state.map.set_road(Vector2i(2, -1), true)
	var restored: HexMap = HexMap.from_dict(JSON.parse_string(JSON.stringify(_state.map.to_dict())), _catalog)
	assert_true(restored.has_road(Vector2i(2, -1)))
	assert_false(restored.has_road(Vector2i.ZERO))
	var command: BuildRoadCommand = BuildRoadCommand.create(ME, 4)
	var decoded: Command = CommandCodec.from_dict(JSON.parse_string(JSON.stringify(command.to_dict())))
	assert_eq(decoded.to_dict(), command.to_dict())


func test_damaged_road_data_is_rejected() -> void:
	var data: Dictionary = _state.map.to_dict()
	(data["roads"] as Array)[0] = 3
	assert_false(HexMap.is_valid_dict(data, _catalog))
	data.erase("roads")
	assert_false(HexMap.is_valid_dict(data, _catalog))


func test_a_road_costs_resources() -> void:
	var cost: Dictionary[StringName, int] = _state.rules.economy.road_cost_at(_state.map, Vector2i(2, 0))
	assert_false(cost.is_empty(), "roads are not free")
	var army: Army = _state.add_army(ME, Vector2i(2, 0), [&"infantry"] as Array[StringName])
	var resource_id: StringName = cost.keys()[0]
	var before: int = _state.stockpile_of(ME).amount(resource_id)
	BuildRoadCommand.create(ME, army.id).apply(_state)
	assert_eq(_state.stockpile_of(ME).amount(resource_id), before - cost[resource_id])


func test_no_road_without_the_resources() -> void:
	_state.stockpiles.erase(ME)
	var army: Army = _state.add_army(ME, Vector2i(2, 0), [&"infantry"] as Array[StringName])
	assert_false(BuildRoadCommand.create(ME, army.id).validate(_state))


func test_a_road_at_a_river_costs_more() -> void:
	_state.map.set_river(Vector2i(2, 0), Vector2i(3, 0), true)
	var rules: EconomyRules = _state.rules.economy
	var plain: Dictionary[StringName, int] = rules.road_cost_at(_state.map, Vector2i(-2, 0))
	var bridge: Dictionary[StringName, int] = rules.road_cost_at(_state.map, Vector2i(2, 0))
	var resource_id: StringName = rules.road_river_extra_cost.keys()[0]
	assert_eq(bridge[resource_id], plain.get(resource_id, 0) + rules.road_river_extra_cost[resource_id])
	assert_eq(rules.road_cost_at(_state.map, Vector2i(3, 0)), bridge, "both banks")
