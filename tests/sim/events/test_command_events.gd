extends GutTest
## Every command reports what it caused as events, in order (ADR 0002, addendum).

const RADIUS: int = 6
const ME: int = 1
const OTHER: int = 2

var _state: GameState
var _army: Army


func before_each() -> void:
	_state = GameState.new()
	_state.players = [PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true)] as Array[PlayerState]
	_state.map = HexMap.create(RADIUS, _state.rules.terrain)
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	_army = _state.add_army(ME, Vector2i.ZERO, [&"infantry"] as Array[StringName])
	FogOfWar.reveal_visible(_state, ME)


func test_move_reports_the_walk_then_the_newly_explored_tiles() -> void:
	var explored_before: int = _state.explored[ME].explored_count()
	var events: Array[GameEvent] = MoveArmyCommand.create(ME, _army.id, Vector2i(2, 0)).apply(_state)
	assert_eq(events.size(), 2)
	var moved: ArmyMovedEvent = events[0]
	assert_eq(moved.army_id, _army.id)
	assert_eq(moved.owner_id, ME)
	assert_eq(moved.route, [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])
	var explored: TilesExploredEvent = events[1]
	assert_eq(explored.player_id, ME)
	assert_eq(explored.hexes.size(), _state.explored[ME].explored_count() - explored_before, "exactly the new tiles")
	for hex: Vector2i in explored.hexes:
		assert_gt(HexMath.distance(Vector2i.ZERO, hex), 2, "%s was known before" % hex)


func test_move_over_known_land_reports_no_exploring() -> void:
	FogOfWar.reveal_all(_state, ME)
	var events: Array[GameEvent] = MoveArmyCommand.create(ME, _army.id, Vector2i(1, 0)).apply(_state)
	assert_eq(events.size(), 1)
	assert_true(events[0] is ArmyMovedEvent)


func test_end_turn_reports_whose_turn_started() -> void:
	var first: TurnStartedEvent = EndTurnCommand.create(ME).apply(_state)[0]
	assert_eq(first.player_id, OTHER)
	assert_eq(first.turn, 1)
	var second: TurnStartedEvent = EndTurnCommand.create(OTHER).apply(_state)[0]
	assert_eq(second.player_id, ME)
	assert_eq(second.turn, 2, "a new round after the last player")


func test_build_road_reports_the_tile() -> void:
	var events: Array[GameEvent] = BuildRoadCommand.create(ME, _army.id).apply(_state)
	assert_eq(events.size(), 1)
	var built: RoadBuiltEvent = events[0]
	assert_eq(built.hex, Vector2i.ZERO)
	assert_eq(built.player_id, ME)


func test_debug_move_reports_a_placement_not_a_walk() -> void:
	var far: Vector2i = Vector2i(-RADIUS, 0)
	var events: Array[GameEvent] = DebugMoveArmyCommand.create(ME, _army.id, far).apply(_state)
	var placed: ArmyPlacedEvent = events[0]
	assert_eq(placed.from, Vector2i.ZERO)
	assert_eq(placed.to, far)
	assert_true(events[1] is TilesExploredEvent)


func test_session_passes_the_events_on() -> void:
	var session: GameSession = GameSession.from_state(_state)
	var seen: Array[GameEvent] = []
	session.command_applied.connect(func(_command: Command, events: Array[GameEvent]) -> void: seen.append_array(events))
	assert_true(session.submit(MoveArmyCommand.create(ME, _army.id, Vector2i(1, 0))))
	assert_true(session.submit(EndTurnCommand.create(ME)))
	assert_true(seen[0] is ArmyMovedEvent)
	assert_true(seen.back() is TurnStartedEvent)


func test_commands_carry_no_results() -> void:
	var command: MoveArmyCommand = MoveArmyCommand.create(ME, _army.id, Vector2i(1, 0))
	var before: Dictionary = command.to_dict()
	command.apply(_state)
	assert_eq(command.to_dict(), before)
	assert_false("route" in command, "the route lives in the event, not in the order")
