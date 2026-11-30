extends GutTest
## Fog of war rules (ADR 0007) on a hand-made grassland map without any explored tiles.

const RADIUS: int = 8
const ME: int = 1
const OTHER: int = 2

var _state: GameState
var _sight: int


func before_each() -> void:
	_state = GameState.new()
	_state.players = [PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true)] as Array[PlayerState]
	_state.map = HexMap.create(RADIUS, TerrainCatalog.load_default())
	for hex: Vector2i in _state.map.all_hexes():
		_state.map.set_climate(hex, &"grassland")
	_sight = UnitCatalog.load_default().find(&"infantry").sight_radius


func _army(owner: int, hex: Vector2i) -> Army:
	return _state.add_army(owner, hex, [&"infantry"] as Array[StringName])


func test_explored_tiles_bitmap_roundtrip() -> void:
	var tiles: ExploredTiles = ExploredTiles.create(19)
	for index: int in [0, 7, 8, 18]:
		tiles.mark(index)
	var restored: ExploredTiles = ExploredTiles.from_base64(tiles.to_base64(), 19)
	for index: int in 19:
		assert_eq(restored.is_explored(index), index in [0, 7, 8, 18], "tile %d" % index)
	assert_eq(restored.explored_count(), 4)
	tiles.mark(7)
	assert_eq(tiles.explored_count(), 4, "marking a tile twice counts once")
	assert_true(ExploredTiles.is_valid_base64(tiles.to_base64(), 19))
	assert_false(ExploredTiles.is_valid_base64(tiles.to_base64(), 40), "wrong map size")
	assert_false(ExploredTiles.is_valid_base64("not base64 at all", 19))


func test_sight_is_the_union_of_own_army_radii() -> void:
	_army(ME, Vector2i.ZERO)
	_army(ME, Vector2i(5, 0))
	_army(OTHER, Vector2i(-5, 0))
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(_state, ME)
	for hex: Vector2i in _state.map.all_hexes():
		var expected: bool = HexMath.distance(hex, Vector2i.ZERO) <= _sight or HexMath.distance(hex, Vector2i(5, 0)) <= _sight
		assert_eq(visible.has(hex), expected, str(hex))


func test_new_game_explores_only_around_own_start() -> void:
	var state: GameState = GameState.new_game(3, [
		PlayerState.create(ME, "Player", false), PlayerState.create(OTHER, "Bot", true),
	] as Array[PlayerState], 14)
	var mine: Army = state.armies_of(ME)[0]
	var theirs: Army = state.armies_of(OTHER)[0]
	assert_true(FogOfWar.is_explored(state, ME, mine.hex))
	assert_false(FogOfWar.is_explored(state, ME, theirs.hex), "starts are far apart")
	assert_eq(state.explored[ME].explored_count(), FogOfWar.visible_hexes(state, ME).size())


func test_moving_reveals_everything_seen_along_the_route() -> void:
	var army: Army = _army(ME, Vector2i.ZERO)
	FogOfWar.reveal_visible(_state, ME)
	var command: MoveArmyCommand = MoveArmyCommand.create(ME, army.id, Vector2i(2, 0))
	assert_true(command.validate(_state))
	var moved: ArmyMovedEvent = command.apply(_state)[0]
	for step: Vector2i in moved.route:
		for hex: Vector2i in HexMath.within(step, _sight):
			if _state.map.contains(hex):
				assert_true(FogOfWar.is_explored(_state, ME, hex), "%s seen from %s" % [hex, step])
	assert_false(FogOfWar.is_explored(_state, OTHER, Vector2i.ZERO), "other players learn nothing")


func test_explored_stays_explored_but_leaves_sight() -> void:
	var army: Army = _army(ME, Vector2i.ZERO)
	FogOfWar.reveal_visible(_state, ME)
	var far_corner: Vector2i = Vector2i(-_sight, 0)
	MoveArmyCommand.create(ME, army.id, Vector2i(2, 0)).apply(_state)
	assert_true(FogOfWar.is_explored(_state, ME, far_corner))
	assert_false(FogOfWar.visible_hexes(_state, ME).has(far_corner))


func test_unexplored_tiles_are_no_move_targets() -> void:
	var army: Army = _army(ME, Vector2i.ZERO)
	_state.explored[ME] = ExploredTiles.create(_state.map.tile_count())
	FogOfWar.reveal_around(_state, ME, Vector2i.ZERO, 0)
	FogOfWar.reveal_around(_state, ME, Vector2i(1, 0), 0)
	assert_true(MoveArmyCommand.create(ME, army.id, Vector2i(1, 0)).validate(_state))
	assert_false(MoveArmyCommand.create(ME, army.id, Vector2i(-1, 0)).validate(_state), "unexplored")
	var reach: Dictionary[Vector2i, int] = ArmyMovement.reachable(_state, army)
	assert_eq(reach.keys(), [Vector2i(1, 0)], "highlights never reveal unexplored land")


func test_bots_explore_with_the_same_rules() -> void:
	var bot_army: Army = _army(OTHER, Vector2i(-4, 0))
	FogOfWar.reveal_visible(_state, OTHER)
	EndTurnCommand.create(ME).apply(_state)
	MoveArmyCommand.create(OTHER, bot_army.id, Vector2i(-2, 0)).apply(_state)
	assert_true(FogOfWar.is_explored(_state, OTHER, Vector2i(-2 + _sight, 0)))
	assert_false(_state.explored.has(ME), "a bot's move explores nothing for anyone else")


# --- Sight from a height ---


func test_an_army_on_a_mountain_sees_farther() -> void:
	var bonus: int = TerrainCatalog.load_default().reliefs.filter(
		func(relief: TerrainRelief) -> bool: return relief.id == &"mountains"
	)[0].sight_bonus
	assert_gt(bonus, 0)
	_state.map.set_relief(Vector2i.ZERO, &"mountains")
	var army: Army = _state.add_army(ME, Vector2i.ZERO, [&"mountain_infantry"] as Array[StringName])
	assert_eq(FogOfWar.army_sight_radius(_state, army, army.hex), _sight + bonus)
	var visible: Dictionary[Vector2i, bool] = FogOfWar.visible_hexes(_state, ME)
	assert_true(visible.has(Vector2i(_sight + bonus, 0)))
	assert_false(visible.has(Vector2i(_sight + bonus + 1, 0)))


func test_on_flat_land_and_hills_sight_is_unchanged() -> void:
	_state.map.set_relief(Vector2i(3, 0), &"hills")
	var flat: Army = _army(ME, Vector2i(-3, 0))
	var hill: Army = _army(ME, Vector2i(3, 0))
	assert_eq(FogOfWar.army_sight_radius(_state, flat, flat.hex), _sight)
	assert_eq(FogOfWar.army_sight_radius(_state, hill, hill.hex), _sight)


func test_the_higher_the_relief_the_farther_the_sight() -> void:
	var reliefs: Array[TerrainRelief] = TerrainCatalog.load_default().reliefs.duplicate()
	reliefs.sort_custom(func(a: TerrainRelief, b: TerrainRelief) -> bool: return a.elevation_level < b.elevation_level)
	for i: int in range(1, reliefs.size()):
		assert_gte(reliefs[i].sight_bonus, reliefs[i - 1].sight_bonus, String(reliefs[i].id))


func test_walking_over_a_mountain_explores_the_wider_view() -> void:
	_state.map.set_relief(Vector2i(1, 0), &"mountains")
	var army: Army = _state.add_army(ME, Vector2i.ZERO, [&"mountain_infantry"] as Array[StringName])
	FogOfWar.reveal_visible(_state, ME)
	var bonus: int = _state.map.get_relief(Vector2i(1, 0)).sight_bonus
	var far: Vector2i = Vector2i(1 + _sight + bonus, 0)
	assert_false(FogOfWar.is_explored(_state, ME, far))
	var move: MoveArmyCommand = MoveArmyCommand.create(ME, army.id, Vector2i(1, 0))
	assert_true(move.validate(_state))
	move.apply(_state)
	assert_true(FogOfWar.is_explored(_state, ME, far))


## Big maps (ADR 0025): the view asks only for what was explored since it last looked.
func test_newly_explored_tiles_are_listed_in_the_order_they_were_explored() -> void:
	var tiles: ExploredTiles = ExploredTiles.create(20)
	tiles.mark(7)
	tiles.mark(3)
	tiles.mark(7)
	assert_eq(tiles.explored_since(0), PackedInt32Array([7, 3]), "a tile counts once")
	var seen: int = tiles.explored_count()
	tiles.mark(12)
	assert_eq(tiles.explored_since(seen), PackedInt32Array([12]))
	assert_eq(tiles.explored_since(99), PackedInt32Array())
	assert_eq(tiles.copy().explored_since(0), PackedInt32Array([7, 3, 12]))
	var loaded: ExploredTiles = ExploredTiles.from_base64(tiles.to_base64(), 20)
	assert_eq(loaded.explored_since(0), PackedInt32Array([3, 7, 12]), "a loaded one lists its tiles in storage order")
