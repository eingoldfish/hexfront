extends GutTest
## Note: test locals here are typed as the concrete command class, not as Command. Under GUT 9.7
## a test script that assigns an EndTurnCommand to a Command-typed local makes GUT leak its
## whole object tree at exit (game code is not affected; checked without GUT).


func test_roundtrip_through_json() -> void:
	var original: EndTurnCommand = EndTurnCommand.create(7)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(original.to_dict()))
	var decoded: Command = CommandCodec.from_dict(parsed)
	assert_true(decoded is EndTurnCommand)
	assert_eq(decoded.player_id, 7)
	assert_typeof(decoded.player_id, TYPE_INT)
	assert_eq(decoded.to_dict(), original.to_dict())


func test_unknown_type_is_rejected() -> void:
	assert_null(CommandCodec.from_dict({"type": "teleport", "player_id": 1}))
	assert_push_error("unknown command type")


func test_missing_fields_are_rejected() -> void:
	assert_null(CommandCodec.from_dict({"player_id": 1}))
	assert_push_error("missing type")


func test_list_with_a_bad_entry_decodes_to_nothing() -> void:
	# A replay missing one command would silently diverge, so all-or-nothing.
	var data: Array = [
		EndTurnCommand.create(1).to_dict(),
		{"type": "teleport", "player_id": 1},
	]
	assert_eq(CommandCodec.from_dicts(data).size(), 0)
	assert_push_error("unknown command type")


func test_list_roundtrip() -> void:
	var data: Array = [EndTurnCommand.create(1).to_dict(), EndTurnCommand.create(2).to_dict()]
	var decoded: Array[Command] = CommandCodec.from_dicts(data)
	assert_eq(decoded.size(), 2)
	assert_eq(CommandCodec.to_dicts(decoded), data)
