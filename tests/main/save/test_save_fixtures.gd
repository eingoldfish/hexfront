extends GutTest
## Every released save format keeps an example in tests/fixtures/saves/ (ADR 0003).
## Once a version is released these files are never deleted or edited: they prove old saves
## still load after updates. Until the first release, v1 may still change (ADR 0003 addendum).

const FIXTURE_DIR: String = "res://tests/fixtures/saves"


func _read_fixture(file_name: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_DIR.path_join(file_name)))


func test_every_fixture_loads_with_current_version() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(FIXTURE_DIR)
	var fixtures: Array[String] = []
	for file_name: String in files:
		if file_name.ends_with(".json"):
			fixtures.append(file_name)
	assert_gt(fixtures.size(), 0, "no save fixtures found")
	for file_name: String in fixtures:
		var result: SaveLoadResult = SaveCodec.decode(_read_fixture(file_name))
		assert_true(result.is_ok(), "%s: %s" % [file_name, result.message])


func test_there_is_a_fixture_for_every_save_version() -> void:
	for version: int in range(1, SaveCodec.CURRENT_SAVE_VERSION + 1):
		var file_name: String = "save_v%d.json" % version
		assert_true(FileAccess.file_exists(FIXTURE_DIR.path_join(file_name)), "missing fixture %s" % file_name)


func test_v1_content_is_restored_exactly() -> void:
	var result: SaveLoadResult = SaveCodec.decode(_read_fixture("save_v1.json"))
	assert_true(result.is_ok(), result.message)
	var state: GameState = result.session.state
	assert_eq(state.turn, 4)
	assert_eq(state.current_player().id, 2)
	assert_eq(state.players.size(), 3)
	assert_eq(state.rng.get_seed(), 9_000_000_000_000_000_123)
	# The match must continue with exactly the random numbers it would have drawn.
	assert_eq(state.rng.next_u32(), 3780178748)
	assert_eq(state.map.radius, 6)
	assert_eq(state.map.tile_count(), 127)
	var land: int = state.map.all_hexes().filter(
		func(hex: Vector2i) -> bool: return not state.map.get_climate(hex).is_water
	).size()
	assert_eq(land, 51)
	assert_eq(state.armies.size(), 3)
	assert_eq(state.find_army(1).hex, Vector2i(2, 0))
	assert_eq(state.find_army(3).owner_id, 3)
	assert_eq(state.find_army(2).units.size(), 2)
	assert_eq(state.next_army_id, 4)
	assert_eq(state.cities.size(), 4)
	assert_eq(state.city_at(Vector2i(2, 0)).owner_id, 1)
	assert_true(state.city_at(Vector2i(2, 0)).is_capital)
	assert_true(state.city_at(Vector2i(0, -2)).is_neutral())
	assert_eq(state.next_city_id, 5)
	assert_eq(state.game_mode, GameMode.CLASSIC)
	assert_eq(state.difficulty, Difficulty.NORMAL)
	assert_false(state.is_over)
	assert_eq(state.winner_id, Victory.NO_WINNER)
	assert_eq(state.city_at(Vector2i(2, 0)).capital_of, 1)
	assert_false(state.find_player(2).is_eliminated)
	assert_eq(state.buildings, {Vector2i(3, 0): &"farm"} as Dictionary[Vector2i, StringName])
	assert_true(state.worked_tiles.has(Vector2i(3, 0)))
	assert_eq(state.stockpile_of(1).amount(&"gold"), 12)
	assert_eq(state.research_of(1).researched, [&"horsemanship"] as Array[StringName])
	assert_eq(state.research_of(1).current_id, &"mining")
	assert_eq(state.research_of(1).turns_left, 2)
	assert_false(state.research_of(2).is_researching())
	assert_eq(state.stockpile_of(1).amount(&"wood"), 4)
	assert_eq(state.stockpile_of(3).amount(&"gold"), 0)
	assert_true(FogOfWar.is_explored(state, 1, Vector2i(2, 0)), "own start is explored")
	assert_false(FogOfWar.is_explored(state, 1, Vector2i(-3, 0)), "another player's start is not")
	assert_eq(state.explored.size(), 3)
	assert_eq(result.save_version, 1)
	assert_eq(result.game_version, "0.1.0")
	assert_eq(result.saved_at_unix, 1795300000)
