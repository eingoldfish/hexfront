extends GutTest
## The playtest command that puts an own army anywhere it could stand.

const RADIUS: int = 8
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


func _jump(army: Army, target: Vector2i) -> DebugMoveArmyCommand:
	return DebugMoveArmyCommand.create(army.owner_id, army.id, target)


func test_moves_across_the_map_onto_unexplored_land_for_free() -> void:
	var far: Vector2i = Vector2i(-RADIUS, 0)
	var points: int = _army.movement_left
	assert_false(FogOfWar.is_explored(_state, ME, far))
	var command: DebugMoveArmyCommand = _jump(_army, far)
	assert_true(command.validate(_state))
	command.apply(_state)
	assert_eq(_army.hex, far)
	assert_eq(_army.movement_left, points, "costs no movement")
	assert_true(FogOfWar.is_explored(_state, ME, far + Vector2i(1, 0)), "sees its new surroundings")


func test_only_onto_free_tiles_the_army_could_stand_on() -> void:
	_state.map.set_climate(Vector2i(3, 0), &"deep_ocean")
	_state.map.set_relief(Vector2i(4, 0), &"mountains")
	_state.map.set_relief(Vector2i(5, 0), &"high_mountains")
	_state.add_army(OTHER, Vector2i(6, 0), [&"infantry"] as Array[StringName])
	assert_false(_jump(_army, Vector2i(3, 0)).validate(_state), "water")
	assert_false(_jump(_army, Vector2i(4, 0)).validate(_state), "mountains without the ability")
	assert_false(_jump(_army, Vector2i(5, 0)).validate(_state), "high mountains")
	assert_false(_jump(_army, Vector2i(6, 0)).validate(_state), "occupied")
	assert_false(_jump(_army, Vector2i(RADIUS + 1, 0)).validate(_state), "off the map")
	assert_false(_jump(_army, _army.hex).validate(_state), "its own tile is occupied by itself")
	var climbers: Army = _state.add_army(ME, Vector2i(0, 2), [&"mountain_infantry"] as Array[StringName])
	assert_true(_jump(climbers, Vector2i(4, 0)).validate(_state), "mountain troops may")
	assert_false(_jump(climbers, Vector2i(5, 0)).validate(_state), "nobody enters high mountains")


func test_only_own_armies_on_the_own_turn() -> void:
	var theirs: Army = _state.add_army(OTHER, Vector2i(6, 0), [&"infantry"] as Array[StringName])
	assert_false(DebugMoveArmyCommand.create(ME, theirs.id, Vector2i(2, 0)).validate(_state), "not my army")
	assert_false(_jump(theirs, Vector2i(2, 0)).validate(_state), "not their turn")
	assert_false(DebugMoveArmyCommand.create(ME, 999, Vector2i(2, 0)).validate(_state), "unknown army")


func test_roundtrip_through_codec() -> void:
	var original: DebugMoveArmyCommand = DebugMoveArmyCommand.create(ME, 7, Vector2i(-2, 3))
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(original.to_dict()))
	assert_eq(CommandCodec.from_dict(parsed).to_dict(), original.to_dict())
	assert_null(CommandCodec.from_dict({"type": "debug_move_army", "player_id": 1, "army_id": 3}))
	assert_push_error("malformed debug_move_army")
