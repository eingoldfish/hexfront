extends GutTest
## Every command reports what it did as events (ADR 0002, addendum of 2026-11-17).

const RADIUS: int = 4
const ME: int = 1
const OTHER: int = 2

var _state: GameState


func before_each() -> void:
	_state = GameState.new()
	_state.players = [PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true)] as Array[PlayerState]
	_state.map = HexMap.create(RADIUS, TerrainCatalog.load_default())
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	FogOfWar.reveal_all(_state, ME)
	FogOfWar.reveal_all(_state, OTHER)
	# Roads cost resources (ADR 0019); these tests are not about paying.
	_state.stockpile_of(ME).add(_state.rules.economy.starting_stockpile)


func _army(owner: int, hex: Vector2i) -> Army:
	var army: Army = _state.add_army(owner, hex, _state.rules.army.starting_units)
	army.movement_left = army.movement_points(_state.rules.units)
	return army


func _apply(command: Command) -> Array[GameEvent]:
	assert_true(command.validate(_state), "the command under test must be legal")
	return command.apply(_state)


func test_move_reports_the_walked_route() -> void:
	var army: Army = _army(ME, Vector2i.ZERO)
	var events: Array[GameEvent] = _apply(MoveArmyCommand.create(ME, army.id, Vector2i(2, 0)))
	assert_eq(events.size(), 1)
	var moved: ArmyMovedEvent = events[0] as ArmyMovedEvent
	assert_not_null(moved)
	assert_eq(moved.army_id, army.id)
	assert_eq(moved.owner_id, ME)
	assert_eq(moved.route.front(), Vector2i.ZERO, "starts where the army stood")
	assert_eq(moved.route.back(), army.hex, "ends where the army stands now")
	for i: int in range(1, moved.route.size()):
		assert_eq(HexMath.distance(moved.route[i - 1], moved.route[i]), 1, "route skips a tile")


func test_end_turn_reports_whose_turn_started() -> void:
	var first: TurnStartedEvent = _apply(EndTurnCommand.create(ME))[0] as TurnStartedEvent
	assert_eq(first.player_id, OTHER)
	assert_eq(first.turn, _state.turn)
	var round_before: int = _state.turn
	var second: TurnStartedEvent = _apply(EndTurnCommand.create(OTHER))[0] as TurnStartedEvent
	assert_eq(second.player_id, ME)
	assert_eq(second.turn, round_before + 1, "a new round begins after the last player")


func test_build_road_reports_the_tile() -> void:
	var army: Army = _army(ME, Vector2i(1, 1))
	var events: Array[GameEvent] = _apply(BuildRoadCommand.create(ME, army.id))
	assert_eq(events.size(), 1)
	var built: RoadBuiltEvent = events[0] as RoadBuiltEvent
	assert_not_null(built)
	assert_eq(built.player_id, ME)
	assert_eq(built.hex, Vector2i(1, 1))


func test_debug_move_reports_both_tiles() -> void:
	var army: Army = _army(OTHER, Vector2i(-2, 0))
	var events: Array[GameEvent] = _apply(DebugMoveArmyCommand.create(ME, army.id, Vector2i(3, -1)))
	assert_eq(events.size(), 1)
	var placed: ArmyPlacedEvent = events[0] as ArmyPlacedEvent
	assert_not_null(placed)
	assert_eq(placed.army_id, army.id)
	assert_eq(placed.owner_id, OTHER, "the owner of the army, not the player who moved it")
	assert_eq(placed.from, Vector2i(-2, 0))
	assert_eq(placed.to, Vector2i(3, -1))


func test_events_are_not_part_of_saved_commands() -> void:
	var army: Army = _army(ME, Vector2i.ZERO)
	var command: MoveArmyCommand = MoveArmyCommand.create(ME, army.id, Vector2i(2, 0))
	_apply(command)
	assert_eq(command.to_dict().keys().size(), 4, "type, player_id, army_id, target and nothing else")
	assert_false(command.to_dict().has("route"))
