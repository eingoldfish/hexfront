extends GutTest

## Tiny map keeps these tests fast; the map itself is tested in tests/sim/map/.
const MAP_RADIUS: int = 3

const SEED: int = 4711


func _players() -> Array[PlayerState]:
	return [
		PlayerState.create(10, "Player", false),
		PlayerState.create(20, "Bot A", true),
		PlayerState.create(30, "Bot B", true),
	] as Array[PlayerState]


func test_new_game_starts_at_first_turn_with_first_player() -> void:
	var state: GameState = GameState.new_game(SEED, _players(), MAP_RADIUS)
	assert_eq(state.turn, GameState.FIRST_TURN)
	assert_eq(state.current_player().id, 10)
	assert_eq(state.players.size(), 3)
	assert_eq(state.rng.get_seed(), SEED)


func test_new_game_does_not_share_the_callers_player_list() -> void:
	var players: Array[PlayerState] = _players()
	var state: GameState = GameState.new_game(SEED, players, MAP_RADIUS)
	players.clear()
	assert_eq(state.players.size(), 3)


func test_find_player() -> void:
	var state: GameState = GameState.new_game(SEED, _players(), MAP_RADIUS)
	assert_eq(state.find_player(20).display_name, "Bot A")
	assert_null(state.find_player(99))


func test_json_roundtrip_preserves_everything() -> void:
	var state: GameState = GameState.new_game(9_000_000_000_000_000_001, _players(), MAP_RADIUS)
	state.turn = 17
	state.current_player_index = 2
	state.rng.next_u32()
	var json: String = JSON.stringify(state.to_dict())
	var restored: GameState = GameState.from_dict(JSON.parse_string(json))
	assert_eq(restored.to_dict(), state.to_dict())
	assert_eq(restored.rng.next_u32(), state.rng.next_u32(), "rng must continue identically")
	assert_typeof(restored.turn, TYPE_INT)
	assert_typeof(restored.players[0].id, TYPE_INT)


func test_new_game_gives_every_player_one_army_on_its_own_tile() -> void:
	var state: GameState = GameState.new_game(SEED, _players(), 14)
	assert_eq(state.armies.size(), 3)
	var tiles: Dictionary[Vector2i, bool] = {}
	for player: PlayerState in state.players:
		var own: Array[Army] = state.armies_of(player.id)
		assert_eq(own.size(), 1, "player %d" % player.id)
		assert_eq(own[0].units.size(), ArmyRules.load_default().starting_units.size())
		assert_true(state.map.contains(own[0].hex))
		tiles[own[0].hex] = true
	assert_eq(tiles.size(), 3)


func test_army_lookup() -> void:
	var state: GameState = GameState.new_game(SEED, _players(), 14)
	var army: Army = state.armies[1]
	assert_same(state.find_army(army.id), army)
	assert_same(state.army_at(army.hex), army)
	assert_null(state.find_army(999))
	assert_eq(state.next_army_id, 4)
