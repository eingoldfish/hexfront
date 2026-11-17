extends GutTest
## Moves are planned with what the player knows and carried out against the truth
## (ADR 0007, addendum). A road lets infantry walk four tiles, farther than it sees (two).

const RADIUS: int = 8
const ME: int = 1
const OTHER: int = 2
const HIDDEN: Vector2i = Vector2i(3, 0)
const BEYOND: Vector2i = Vector2i(4, 0)

var _state: GameState
var _mine: Army
var _theirs: Army


func before_each() -> void:
	_state = GameState.new()
	_state.players = [PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true)] as Array[PlayerState]
	_state.map = HexMap.create(RADIUS, _state.rules.terrain)
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	for q: int in 5:
		_state.map.set_road(Vector2i(q, 0), true)
	FogOfWar.reveal_all(_state, ME)
	_mine = _state.add_army(ME, Vector2i.ZERO, [&"infantry"] as Array[StringName])
	_theirs = _state.add_army(OTHER, HIDDEN, [&"infantry"] as Array[StringName])


func test_setup_the_other_army_is_out_of_sight() -> void:
	assert_false(FogOfWar.visible_hexes(_state, ME).has(HIDDEN))


func test_highlight_does_not_give_a_hidden_army_away() -> void:
	var reach: Dictionary[Vector2i, int] = ArmyMovement.reachable(_state, _mine)
	assert_true(reach.has(HIDDEN), "its tile lights up like any free tile")
	assert_true(reach.has(BEYOND), "and so does the tile behind it")
	assert_true(MoveArmyCommand.create(ME, _mine.id, HIDDEN).validate(_state))


func test_army_stops_in_front_of_a_hidden_army_and_keeps_its_points() -> void:
	var points: int = _mine.movement_left
	var events: Array[GameEvent] = MoveArmyCommand.create(ME, _mine.id, BEYOND).apply(_state)
	assert_eq(_mine.hex, Vector2i(2, 0), "stopped on the last free tile")
	assert_eq(_mine.movement_left, points - 2 * _state.rules.terrain.road_move_cost, "paid only for what it walked")
	assert_eq(_theirs.hex, HIDDEN, "nothing happens to the other army")
	var moved: ArmyMovedEvent = events[0]
	assert_eq(moved.route, [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])
	var blocked: MoveBlockedEvent = events[1]
	assert_eq(blocked.army_id, _mine.id)
	assert_eq(blocked.blocked_hex, HIDDEN)


func test_the_army_is_seen_afterwards_and_blocks_like_any_visible_army() -> void:
	MoveArmyCommand.create(ME, _mine.id, BEYOND).apply(_state)
	assert_true(FogOfWar.visible_hexes(_state, ME).has(HIDDEN))
	assert_false(ArmyMovement.reachable(_state, _mine).has(HIDDEN))
	assert_false(MoveArmyCommand.create(ME, _mine.id, HIDDEN).validate(_state), "no moving onto a visible army")


func test_moving_straight_onto_a_hidden_armys_tile_stops_in_front_too() -> void:
	MoveArmyCommand.create(ME, _mine.id, HIDDEN).apply(_state)
	assert_eq(_mine.hex, Vector2i(2, 0))


func test_own_armies_always_block() -> void:
	_state.add_army(ME, Vector2i(1, 0), [&"infantry"] as Array[StringName])
	assert_false(ArmyMovement.reachable(_state, _mine).has(Vector2i(1, 0)))


func test_routes_never_lead_through_unexplored_tiles() -> void:
	# The only cheap way to the far end of the road is the road itself; hide its middle.
	_state.explored[ME] = ExploredTiles.create(_state.map.tile_count())
	for hex: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(3, 0), Vector2i(4, 0)]:
		FogOfWar.reveal_around(_state, ME, hex, 0)
	_theirs.hex = Vector2i(-6, 0)
	assert_true(FogOfWar.is_explored(_state, ME, HIDDEN))
	assert_null(ArmyMovement.plan(_state, _mine, HIDDEN), "explored, but only reachable across unknown land")
	assert_eq(ArmyMovement.reachable(_state, _mine).keys(), [Vector2i(1, 0)])


func test_a_bots_order_into_a_hidden_army_is_accepted_and_ends_in_front_of_it() -> void:
	var state: GameState = GameState.new()
	state.players = [PlayerState.create(OTHER, "Bot", true), PlayerState.create(ME, "Player", false)] as Array[PlayerState]
	state.map = HexMap.create(RADIUS, state.rules.terrain)
	for hex: Vector2i in state.map.all_hexes():
		state.map.set_climate(hex, &"grassland")
	for q: int in 5:
		state.map.set_road(Vector2i(q, 0), true)
	var bot_army: Army = state.add_army(OTHER, Vector2i.ZERO, [&"infantry"] as Array[StringName])
	state.add_army(ME, HIDDEN, [&"infantry"] as Array[StringName])
	# The bot knows the road and nothing else, so its frontier lies along the road.
	state.explored[OTHER] = ExploredTiles.create(state.map.tile_count())
	for q: int in 5:
		FogOfWar.reveal_around(state, OTHER, Vector2i(q, 0), 0)
	var session: GameSession = GameSession.from_state(state)
	var command: Command = ExplorerBot.new(OTHER).next_command(state)
	assert_true(command is MoveArmyCommand)
	assert_true(session.submit(command), "planned with the bot's knowledge, so never refused")
	assert_lt(HexMath.distance(bot_army.hex, HIDDEN), 3)
	assert_ne(bot_army.hex, HIDDEN)
