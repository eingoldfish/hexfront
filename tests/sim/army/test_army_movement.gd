extends GutTest
## Movement on a hand-made map: grassland everywhere (cost 2 per tile with the default data),
## with water, mountains and other armies placed where a test needs them.

const RADIUS: int = 6

var _state: GameState
var _units: UnitCatalog
var _flat_cost: int


func before_each() -> void:
	_units = UnitCatalog.load_default()
	var terrain: TerrainCatalog = TerrainCatalog.load_default()
	_flat_cost = terrain.climates[terrain.climate_index(&"grassland")].move_cost
	_state = GameState.new()
	_state.players = [PlayerState.create(1, "Player", false), PlayerState.create(2, "Bot", true)] as Array[PlayerState]
	_state.map = HexMap.create(RADIUS, terrain)
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	# These tests are about movement, not fog: both players know the whole map.
	FogOfWar.reveal_all(_state, 1)
	FogOfWar.reveal_all(_state, 2)


func _infantry_at(owner: int, hex: Vector2i) -> Army:
	return _state.add_army(owner, hex, [&"infantry"] as Array[StringName])


func _move(army: Army, target: Vector2i) -> bool:
	var command: MoveArmyCommand = MoveArmyCommand.create(army.owner_id, army.id, target)
	if not command.validate(_state):
		return false
	command.apply(_state)
	return true


func _points(army: Army) -> int:
	return army.movement_points(_units)


func test_army_values_come_from_its_units() -> void:
	var mixed: Army = _state.add_army(1, Vector2i.ZERO, [&"infantry", &"mountain_infantry"] as Array[StringName])
	assert_eq(_points(mixed), _units.find(&"infantry").movement_points)
	assert_eq(mixed.sight_radius(_units), _units.find(&"infantry").sight_radius)
	assert_false(mixed.can_enter_mountains(_units), "one infantry keeps the whole army out")
	var climbers: Army = _state.add_army(1, Vector2i(3, 0), [&"mountain_infantry"] as Array[StringName])
	assert_true(climbers.can_enter_mountains(_units))


func test_new_army_has_full_movement() -> void:
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	assert_eq(army.movement_left, _points(army))


func test_moves_within_movement_points_and_pays_terrain() -> void:
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	var start_points: int = army.movement_left
	assert_true(_move(army, Vector2i(1, 0)))
	assert_eq(army.hex, Vector2i(1, 0))
	assert_eq(army.movement_left, start_points - _flat_cost)


func test_cannot_move_farther_than_points_allow() -> void:
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	var start_points: int = army.movement_left
	@warning_ignore("integer_division")
	var tiles_in_reach: int = start_points / _flat_cost
	assert_false(_move(army, Vector2i(tiles_in_reach + 1, 0)))
	assert_true(_move(army, Vector2i(tiles_in_reach, 0)))
	assert_eq(army.movement_left, start_points - tiles_in_reach * _flat_cost)


func test_water_and_high_mountains_block() -> void:
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	_state.map.set_climate(Vector2i(1, 0), &"shallow_water")
	_state.map.set_relief(Vector2i(0, 1), &"high_mountains")
	assert_false(_move(army, Vector2i(1, 0)))
	assert_false(_move(army, Vector2i(0, 1)))


func test_mountains_only_for_mountain_units_and_only_with_full_movement() -> void:
	_state.map.set_relief(Vector2i(1, 0), &"mountains")
	var infantry: Army = _infantry_at(1, Vector2i.ZERO)
	assert_false(_move(infantry, Vector2i(1, 0)), "infantry cannot enter mountains")
	var climbers: Army = _state.add_army(1, Vector2i(2, -1), [&"mountain_infantry"] as Array[StringName])
	# Mountains cost more than a full turn, but a fresh army may always take one step.
	assert_true(_move(climbers, Vector2i(1, 0)))
	assert_eq(climbers.movement_left, 0)


func test_expensive_single_step_needs_full_movement() -> void:
	_state.map.set_relief(Vector2i(2, 0), &"mountains")
	var climbers: Army = _state.add_army(1, Vector2i.ZERO, [&"mountain_infantry"] as Array[StringName])
	assert_true(_move(climbers, Vector2i(1, 0)), "first a normal step")
	assert_false(_move(climbers, Vector2i(2, 0)), "mountain step without full movement")


func test_armies_block_tiles_and_routes_go_around() -> void:
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	_infantry_at(2, Vector2i(1, 0))
	assert_false(_move(army, Vector2i(1, 0)), "occupied tile")
	assert_true(_move(army, Vector2i(2, -1)), "around the other army")


func test_only_current_player_moves_only_own_armies() -> void:
	var mine: Army = _infantry_at(1, Vector2i.ZERO)
	var theirs: Army = _infantry_at(2, Vector2i(-3, 0))
	assert_false(MoveArmyCommand.create(1, theirs.id, Vector2i(-2, 0)).validate(_state), "not my army")
	assert_false(MoveArmyCommand.create(2, theirs.id, Vector2i(-2, 0)).validate(_state), "not their turn")
	assert_false(MoveArmyCommand.create(1, 999, Vector2i(1, 0)).validate(_state), "unknown army")
	assert_false(MoveArmyCommand.create(1, mine.id, mine.hex).validate(_state), "staying is no move")
	assert_false(MoveArmyCommand.create(1, mine.id, Vector2i(RADIUS + 1, 0)).validate(_state), "off the map")


func test_reachable_matches_what_the_command_accepts() -> void:
	_state.map.set_relief(Vector2i(1, 0), &"hills")
	_state.map.set_climate(Vector2i(-1, 1), &"deep_ocean")
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	_infantry_at(2, Vector2i(0, -1))
	var reach: Dictionary[Vector2i, int] = ArmyMovement.reachable(_state, army)
	assert_gt(reach.size(), 0)
	for hex: Vector2i in HexMath.within(Vector2i.ZERO, 4):
		var accepted: bool = MoveArmyCommand.create(1, army.id, hex).validate(_state)
		assert_eq(reach.has(hex), accepted, "disagree on %s" % hex)
		if accepted:
			assert_eq(reach[hex], ArmyMovement.plan(_state, army, hex).movement_left, "points left at %s" % hex)


## Regression: hills behind a river cost more than a full turn, so only the single-step rule
## gets the army there. A road detour is cheaper than the direct step but still too expensive;
## the tile was highlighted and the move refused all the same.
func test_single_step_stays_legal_when_a_detour_would_be_cheaper() -> void:
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	var hills: Vector2i = Vector2i(1, 0)
	_state.map.set_relief(hills, &"hills")
	_state.map.set_river(Vector2i.ZERO, hills, true)
	_state.map.set_road(Vector2i.ZERO, true)
	_state.map.set_road(Vector2i(1, -1), true)
	assert_true(ArmyMovement.reachable(_state, army).has(hills), "highlighted")
	var command: MoveArmyCommand = MoveArmyCommand.create(1, army.id, hills)
	assert_true(command.validate(_state), "a highlighted tile is a legal move")
	var moved: ArmyMovedEvent = command.apply(_state)[0]
	assert_eq(moved.route, [Vector2i.ZERO, hills] as Array[Vector2i], "the one step, not the detour")
	assert_eq(army.hex, hills)
	assert_eq(army.movement_left, 0)


## Highlight and command must agree on every tile, whatever the terrain. Random hills, forest,
## rivers, roads and water around the army, from a fixed seed so a failure is reproducible.
func test_highlight_and_command_agree_on_scrambled_terrain() -> void:
	var rng: GameRng = GameRng.new(4242)
	var area: Array[Vector2i] = HexMath.within(Vector2i.ZERO, 4)
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	for round_index: int in 40:
		for hex: Vector2i in area:
			_state.map.set_relief(hex, &"hills" if rng.chance(30, 100) else &"flat")
			_state.map.set_forest(hex, rng.chance(25, 100))
			_state.map.set_road(hex, rng.chance(35, 100))
			_state.map.set_climate(hex, &"shallow_water" if hex != Vector2i.ZERO and rng.chance(10, 100) else &"grassland")
			for n: Vector2i in HexMath.neighbors(hex):
				_state.map.set_river(hex, n, rng.chance(20, 100))
		army.movement_left = _points(army) if rng.chance(1, 2) else _points(army) - 1
		var reach: Dictionary[Vector2i, int] = ArmyMovement.reachable(_state, army)
		for hex: Vector2i in area:
			var plan: MovePlan = ArmyMovement.plan(_state, army, hex)
			var accepted: bool = MoveArmyCommand.create(1, army.id, hex).validate(_state)
			if reach.has(hex) != accepted or (accepted and reach[hex] != plan.movement_left):
				fail_test("round %d: highlight and command disagree on %s" % [round_index, hex])
				return
	pass_test("highlight and command agree")


func test_end_turn_refills_movement_of_the_next_player() -> void:
	var mine: Army = _infantry_at(1, Vector2i.ZERO)
	var theirs: Army = _infantry_at(2, Vector2i(-3, 0))
	theirs.movement_left = 0
	_move(mine, Vector2i(1, 0))
	EndTurnCommand.create(1).apply(_state)
	assert_eq(theirs.movement_left, _points(theirs), "bot's armies refilled at the start of its turn")
	assert_lt(mine.movement_left, _points(mine), "my armies wait for my next turn")
	EndTurnCommand.create(2).apply(_state)
	assert_eq(mine.movement_left, _points(mine))


func test_move_command_roundtrip_through_codec() -> void:
	var original: MoveArmyCommand = MoveArmyCommand.create(1, 7, Vector2i(-2, 3))
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(original.to_dict()))
	var decoded: Command = CommandCodec.from_dict(parsed)
	assert_eq(decoded.to_dict(), original.to_dict())


func test_malformed_move_command_is_rejected() -> void:
	assert_null(CommandCodec.from_dict({"type": "move_army", "player_id": 1, "army_id": 3}))
	assert_push_error("malformed move_army")
