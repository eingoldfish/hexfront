extends GutTest

## Tiny map keeps these tests fast; the map itself is tested in tests/sim/map/.
const MAP_RADIUS: int = 3

var _session: GameSession


func before_each() -> void:
	_session = GameSession.start(9_000_000_000_000_000_777, [
		PlayerState.create(1, "Player", false),
		PlayerState.create(2, "Bot", true),
	] as Array[PlayerState], MAP_RADIUS)
	_session.submit(EndTurnCommand.create(1))
	_session.state.rng.next_u32()


func _through_json(data: Dictionary) -> Variant:
	return JSON.parse_string(JSON.stringify(data))


func _encoded() -> Dictionary:
	return SaveCodec.encode(_session, "1.2.3", 1700000000)


func test_header_fields() -> void:
	var data: Dictionary = _encoded()
	assert_eq(data["save_version"], SaveCodec.CURRENT_SAVE_VERSION)
	assert_eq(data["game_version"], "1.2.3")
	assert_eq(data["saved_at"], 1700000000)
	assert_eq(data["seed"], "9000000000000000777")
	assert_false(data.has("commands"), "command log is opt-in")


func test_roundtrip_through_json_restores_state_and_rng() -> void:
	var result: SaveLoadResult = SaveCodec.decode(_through_json(_encoded()))
	assert_true(result.is_ok(), result.message)
	assert_eq(result.session.state.to_dict(), _session.state.to_dict())
	assert_eq(result.session.state.rng.next_u32(), _session.state.rng.next_u32())
	assert_eq(result.game_version, "1.2.3")
	assert_eq(result.saved_at_unix, 1700000000)


func test_loaded_session_continues_playing() -> void:
	var result: SaveLoadResult = SaveCodec.decode(_through_json(_encoded()))
	assert_true(result.session.submit(EndTurnCommand.create(2)))
	assert_eq(result.session.state.turn, 2)


func test_optional_command_log_replays_to_saved_state() -> void:
	# Fresh session: before_each draws a random number outside any command, which a log
	# cannot contain. In real play every draw happens inside a command.
	var session: GameSession = GameSession.start(5, [
		PlayerState.create(1, "Player", false),
		PlayerState.create(2, "Bot", true),
	] as Array[PlayerState], MAP_RADIUS)
	session.submit(EndTurnCommand.create(1))
	session.submit(EndTurnCommand.create(2))
	var data: Variant = _through_json(SaveCodec.encode(session, "1.2.3", 0, true))
	var replayed: GameSession = GameSession.replay(data["initial_state"], CommandCodec.from_dicts(data["commands"]))
	assert_not_null(replayed)
	assert_eq(replayed.state.to_dict(), session.state.to_dict())


func test_not_an_object_is_corrupt() -> void:
	assert_eq(SaveCodec.decode([1, 2, 3]).status, SaveLoadResult.Status.CORRUPT)
	assert_eq(SaveCodec.decode(null).status, SaveLoadResult.Status.CORRUPT)


func test_missing_version_is_corrupt() -> void:
	var data: Dictionary = _encoded()
	data.erase("save_version")
	assert_eq(SaveCodec.decode(data).status, SaveLoadResult.Status.CORRUPT)


func test_newer_version_is_rejected_with_clear_message() -> void:
	var data: Dictionary = _encoded()
	data["save_version"] = SaveCodec.CURRENT_SAVE_VERSION + 1
	var result: SaveLoadResult = SaveCodec.decode(data)
	assert_eq(result.status, SaveLoadResult.Status.TOO_NEW)
	assert_null(result.session)
	assert_string_contains(result.message, "newer")


func test_damaged_state_is_corrupt_and_never_half_loaded() -> void:
	var damaged: Array[Callable] = [
		func(state: Dictionary) -> void: state.erase("turn"),
		func(state: Dictionary) -> void: state["current_player_index"] = 5,
		func(state: Dictionary) -> void: state["players"] = "nobody",
		func(state: Dictionary) -> void: (state["players"] as Array)[0].erase("display_name"),
		func(state: Dictionary) -> void: (state["rng"] as Dictionary)["seed"] = "abc",
		func(state: Dictionary) -> void: (state["rng"] as Dictionary)["state"] = [0, 0, 0, 0],
		func(state: Dictionary) -> void: (state["rng"] as Dictionary)["stream"] = [1],
		func(state: Dictionary) -> void: state["turn"] = 2.5,
		func(state: Dictionary) -> void: state.erase("map"),
		func(state: Dictionary) -> void: (state["map"] as Dictionary).erase("rivers"),
		func(state: Dictionary) -> void: state.erase("armies"),
		func(state: Dictionary) -> void: (state["armies"][0] as Dictionary)["owner_id"] = 99,
		func(state: Dictionary) -> void: (state["armies"][0] as Dictionary)["units"] = [],
		func(state: Dictionary) -> void: (state["armies"][0] as Dictionary)["units"] = [{"type": "dragon"}],
		func(state: Dictionary) -> void: (state["armies"][0] as Dictionary)["hex"] = [99, 0],
		func(state: Dictionary) -> void: (state["armies"] as Array).append((state["armies"][0] as Dictionary).duplicate(true)),
		func(state: Dictionary) -> void: state["next_army_id"] = 1,
		func(state: Dictionary) -> void: state.erase("explored"),
		func(state: Dictionary) -> void: (state["explored"] as Dictionary).erase("1"),
		func(state: Dictionary) -> void: (state["explored"] as Dictionary)["1"] = "AAAA",
	]
	for i: int in damaged.size():
		var data: Dictionary = _through_json(_encoded())
		damaged[i].call(data["state"])
		var result: SaveLoadResult = SaveCodec.decode(data)
		assert_eq(result.status, SaveLoadResult.Status.CORRUPT, "damage #%d not detected" % i)
		assert_null(result.session)


func test_damaged_header_info_does_not_block_loading() -> void:
	var data: Dictionary = _encoded()
	data["game_version"] = 42
	data["saved_at"] = "yesterday"
	var result: SaveLoadResult = SaveCodec.decode(data)
	assert_true(result.is_ok(), result.message)
	assert_eq(result.game_version, "")
	assert_eq(result.saved_at_unix, 0)


func test_migrations_run_in_order_up_to_target() -> void:
	var steps: Dictionary[int, Callable] = {
		1: func(data: Dictionary) -> Dictionary:
			data["log"] = ["v1->v2"]
			return data,
		2: func(data: Dictionary) -> Dictionary:
			(data["log"] as Array).append("v2->v3")
			return data,
	}
	var migrated: Dictionary = SaveMigrations.migrate(_encoded(), 3, steps)
	assert_eq(migrated["save_version"], 3)
	assert_eq(migrated["log"], ["v1->v2", "v2->v3"])


func test_migration_does_not_modify_input() -> void:
	var data: Dictionary = _encoded()
	var steps: Dictionary[int, Callable] = {
		1: func(d: Dictionary) -> Dictionary:
			d["state"] = {}
			return d,
	}
	SaveMigrations.migrate(data, 2, steps)
	assert_eq(data["save_version"], 1)
	assert_true((data["state"] as Dictionary).has("turn"))


func test_decode_uses_migrations_for_old_versions() -> void:
	# Pretend the current format is v2, where "state" was renamed to "game_state".
	var v1: Dictionary = _encoded()
	var steps: Dictionary[int, Callable] = {
		1: func(data: Dictionary) -> Dictionary:
			data["game_state"] = data["state"]
			return data,
	}
	var result: SaveLoadResult = SaveCodec.decode(v1, 2, steps)
	assert_true(result.is_ok(), result.message)
	assert_eq(result.save_version, 1, "reports the version the file was written with")


func test_missing_migration_step_is_corrupt() -> void:
	var result: SaveLoadResult = SaveCodec.decode(_encoded(), 2, {} as Dictionary[int, Callable])
	assert_eq(result.status, SaveLoadResult.Status.CORRUPT)
	assert_push_error("no migration from save version 1")
