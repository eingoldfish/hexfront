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


## Regression: wooded hills behind a river cost more than a full turn, so only the single-step rule
## gets the army there. A road detour is cheaper than the direct step but still too expensive;
## the tile was highlighted and the move refused all the same.
func test_single_step_stays_legal_when_a_detour_would_be_cheaper() -> void:
	# Artillery, the slowest troop: since hills cost less, infantry can afford the detour.
	var army: Army = _state.add_army(1, Vector2i.ZERO, [&"artillery"] as Array[StringName])
	var hills: Vector2i = Vector2i(1, 0)
	_state.map.set_relief(hills, &"hills")
	_state.map.set_forest(hills, true)
	_state.map.set_river(Vector2i.ZERO, hills, true)
	assert_gt(_state.map.land_move_cost(Vector2i.ZERO, hills, false), army.movement_left, "test setup: more than a full turn")
	_state.map.set_road(Vector2i.ZERO, true)
	_state.map.set_road(Vector2i(1, -1), true)
	var detour: int = _state.map.land_move_cost(Vector2i.ZERO, Vector2i(1, -1), false) + _state.map.land_move_cost(Vector2i(1, -1), hills, false)
	assert_lt(detour, _state.map.land_move_cost(Vector2i.ZERO, hills, false), "test setup: the detour is cheaper")
	assert_gt(detour, army.movement_left, "test setup: and still more than a full turn")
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


# --- Moving by what the player knows (ADR 0007, addendum of 2026-11-17) ---


## A road along the q axis lets infantry walk four tiles, farther than it sees (two).
func _road_east(length: int) -> void:
	for q: int in range(0, length + 1):
		_state.map.set_road(Vector2i(q, 0), true)


func test_unseen_army_does_not_block_planning() -> void:
	_road_east(4)
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	_infantry_at(2, Vector2i(3, 0))
	assert_false(FogOfWar.visible_hexes(_state, 1).has(Vector2i(3, 0)), "test setup: the other army is out of sight")
	var planned: MovePlan = ArmyMovement.plan(_state, army, Vector2i(4, 0))
	assert_not_null(planned, "the player does not know the road is blocked")
	assert_true(planned.path.has(Vector2i(3, 0)), "the plan goes straight through the unseen army's tile")
	assert_true(ArmyMovement.reachable(_state, army).has(Vector2i(3, 0)), "the highlight must not give the army away")


func test_army_stops_in_front_of_unseen_army_and_keeps_its_points() -> void:
	_road_east(4)
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	var other: Army = _infantry_at(2, Vector2i(3, 0))
	var command: MoveArmyCommand = MoveArmyCommand.create(1, army.id, Vector2i(4, 0))
	assert_true(command.validate(_state))
	var events: Array[GameEvent] = command.apply(_state)
	assert_eq(army.hex, Vector2i(2, 0), "stops on the tile before the other army")
	assert_eq(other.hex, Vector2i(3, 0), "no battle by accident, nobody is pushed away")
	var road_cost: int = _state.map.land_move_cost(Vector2i.ZERO, Vector2i(1, 0), false)
	assert_eq(army.movement_left, army.movement_points(_units) - 2 * road_cost, "pays only for the two steps taken")
	assert_eq(events.size(), 2)
	var moved: ArmyMovedEvent = events[0] as ArmyMovedEvent
	assert_eq(moved.route, [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])
	var blocked: MoveBlockedEvent = events[1] as MoveBlockedEvent
	assert_eq(blocked.army_id, army.id)
	assert_eq(blocked.blocked_hex, Vector2i(3, 0))
	assert_true(FogOfWar.visible_hexes(_state, 1).has(Vector2i(3, 0)), "now the player sees what stopped them")


func test_army_can_move_on_after_being_stopped() -> void:
	_road_east(4)
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	_infantry_at(2, Vector2i(3, 0))
	assert_true(_move(army, Vector2i(4, 0)))
	assert_null(ArmyMovement.plan(_state, army, Vector2i(3, 0)), "the army is in sight now and blocks its tile")
	assert_true(_move(army, Vector2i(2, -1)), "the points it kept are still usable")


func test_seen_foreign_army_blocks_planning() -> void:
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	_infantry_at(2, Vector2i(1, 0))
	assert_null(ArmyMovement.plan(_state, army, Vector2i(1, 0)))
	var around: MovePlan = ArmyMovement.plan(_state, army, Vector2i(1, -1))
	assert_not_null(around)
	assert_false(around.path.has(Vector2i(1, 0)))


func test_own_army_blocks_planning_even_out_of_sight_of_the_mover() -> void:
	_road_east(4)
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	_infantry_at(1, Vector2i(3, 0))
	var planned: MovePlan = ArmyMovement.plan(_state, army, Vector2i(4, 0))
	assert_true(planned == null or not planned.path.has(Vector2i(3, 0)), "a player always knows where their own armies are")


func test_unexplored_tiles_are_not_planned_through() -> void:
	_state.explored.erase(1)
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	FogOfWar.reveal_around(_state, 1, Vector2i.ZERO, 1)
	assert_null(ArmyMovement.plan(_state, army, Vector2i(2, 0)), "the target is unknown land")
	assert_not_null(ArmyMovement.plan(_state, army, Vector2i(1, 0)))


func test_walk_blocked_on_the_first_step_moves_nothing() -> void:
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	_infantry_at(2, Vector2i(1, 0))
	var planned: MovePlan = MovePlan.create([Vector2i.ZERO, Vector2i(1, 0)] as Array[Vector2i], 0)
	var walked: MovePlan = ArmyMovement.walk(_state, army, planned)
	assert_true(walked.is_blocked)
	assert_eq(walked.blocked_hex, Vector2i(1, 0))
	assert_eq(walked.path, [Vector2i.ZERO] as Array[Vector2i])
	assert_eq(walked.movement_left, army.movement_left, "nothing walked, nothing paid")


func test_walk_without_obstacle_is_the_plan() -> void:
	var army: Army = _infantry_at(1, Vector2i.ZERO)
	var planned: MovePlan = ArmyMovement.plan(_state, army, Vector2i(2, 0))
	var walked: MovePlan = ArmyMovement.walk(_state, army, planned)
	assert_false(walked.is_blocked)
	assert_eq(walked.path, planned.path)
	assert_eq(walked.movement_left, planned.movement_left)
