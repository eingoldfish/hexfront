extends GutTest
## Uses its own directory so the tests never touch real saves in user://saves.

## Tiny map keeps these tests fast; the map itself is tested in tests/sim/map/.
const MAP_RADIUS: int = 3

const TEST_DIR: String = "user://gut_test_saves"

var _store: SaveStore
var _session: GameSession


func _clear_test_dir() -> void:
	var dir: DirAccess = DirAccess.open(TEST_DIR)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		dir.remove(file_name)
	DirAccess.remove_absolute(TEST_DIR)


func before_each() -> void:
	_clear_test_dir()
	_store = SaveStore.new(TEST_DIR)
	_session = GameSession.start(42, [
		PlayerState.create(1, "Player", false),
		PlayerState.create(2, "Bot", true),
	] as Array[PlayerState], MAP_RADIUS)
	_session.submit(EndTurnCommand.create(1))


func after_all() -> void:
	_clear_test_dir()


func test_save_and_load_roundtrip() -> void:
	assert_eq(_store.save("match one", _session), OK)
	var result: SaveLoadResult = _store.load_save("match one")
	assert_true(result.is_ok(), result.message)
	assert_eq(result.session.state.to_dict(), _session.state.to_dict())
	assert_eq(result.game_version, ProjectSettings.get_setting("application/config/version"))
	assert_gt(result.saved_at_unix, 0)


func test_file_is_compressed_and_no_temp_file_remains() -> void:
	_store.save("slot", _session)
	var raw: PackedByteArray = FileAccess.get_file_as_bytes(_store.path_for("slot"))
	assert_gt(raw.size(), 0)
	assert_ne(raw[0], "{".unicode_at(0), "file should not be plain JSON")
	assert_false(FileAccess.file_exists(_store.path_for("slot") + SaveStore.TEMP_SUFFIX))


func test_overwrite_keeps_latest() -> void:
	_store.save("slot", _session)
	_session.submit(EndTurnCommand.create(2))
	assert_eq(_store.save("slot", _session), OK)
	assert_eq(_store.load_save("slot").session.state.turn, 2)


func test_missing_save_is_not_found() -> void:
	assert_eq(_store.load_save("nothing").status, SaveLoadResult.Status.NOT_FOUND)


func test_garbage_file_is_corrupt() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var file: FileAccess = FileAccess.open(_store.path_for("broken"), FileAccess.WRITE)
	file.store_string("this is not a save")
	file.close()
	var result: SaveLoadResult = _store.load_save("broken")
	assert_eq(result.status, SaveLoadResult.Status.CORRUPT)
	assert_null(result.session)
	# The engine reports the bad file header itself; that is expected here.
	for error: GutTrackedError in get_errors():
		error.handled = true


func test_invalid_names_are_refused() -> void:
	for bad_name: String in ["", "../escape", "a/b", "a:b", ".hidden"]:
		assert_eq(_store.save(bad_name, _session), ERR_INVALID_PARAMETER, "name '%s'" % bad_name)
	assert_eq(_store.list_saves().size(), 0)


func test_list_and_delete() -> void:
	_store.save("zulu", _session)
	_store.save(SaveStore.AUTOSAVE_NAME, _session)
	_store.save("alpha", _session)
	assert_eq(_store.list_saves(), PackedStringArray(["alpha", "autosave", "zulu"]))
	assert_eq(_store.delete("zulu"), OK)
	assert_false(_store.exists("zulu"))
	assert_eq(_store.delete("zulu"), ERR_FILE_NOT_FOUND)
	assert_eq(_store.list_saves(), PackedStringArray(["alpha", "autosave"]))


func test_list_without_directory_is_empty() -> void:
	assert_eq(_store.list_saves().size(), 0)
