class_name SaveStore
extends RefCounted
## Save files on disk: compressed JSON in user://saves/<name>.save (ADR 0003).
##
## Writes go to a temporary file first and are then renamed over the old save, so a crash or
## an empty phone battery mid-write never destroys the previous save.

const DEFAULT_DIR: String = "user://saves"
const EXTENSION: String = ".save"
const TEMP_SUFFIX: String = ".tmp"
const AUTOSAVE_NAME: String = "autosave"
const COMPRESSION: FileAccess.CompressionMode = FileAccess.COMPRESSION_ZSTD

var _dir: String


## `dir` is configurable so tests do not touch the player's real saves.
func _init(dir: String = DEFAULT_DIR) -> void:
	_dir = dir


static func is_valid_name(save_name: String) -> bool:
	return not save_name.is_empty() and save_name.is_valid_filename() and not save_name.begins_with(".")


func path_for(save_name: String) -> String:
	return _dir.path_join(save_name + EXTENSION)


func exists(save_name: String) -> bool:
	return is_valid_name(save_name) and FileAccess.file_exists(path_for(save_name))


func save(save_name: String, session: GameSession, include_command_log: bool = false) -> Error:
	if not is_valid_name(save_name):
		return ERR_INVALID_PARAMETER
	var dir_error: Error = DirAccess.make_dir_recursive_absolute(_dir)
	if dir_error != OK:
		return dir_error

	var data: Dictionary = SaveCodec.encode(
		session,
		String(ProjectSettings.get_setting("application/config/version", "")),
		int(Time.get_unix_time_from_system()),
		include_command_log
	)
	var path: String = path_for(save_name)
	var temp_path: String = path + TEMP_SUFFIX
	var file: FileAccess = FileAccess.open_compressed(temp_path, FileAccess.WRITE, COMPRESSION)
	if file == null:
		return FileAccess.get_open_error()
	var written: bool = file.store_string(JSON.stringify(data))
	file.close()
	if not written:
		DirAccess.remove_absolute(temp_path)
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temp_path, path)


func load_save(save_name: String) -> SaveLoadResult:
	if not exists(save_name):
		return SaveLoadResult.failure(SaveLoadResult.Status.NOT_FOUND, "No save named '%s'." % save_name)
	var file: FileAccess = FileAccess.open_compressed(path_for(save_name), FileAccess.READ, COMPRESSION)
	if file == null:
		return SaveLoadResult.failure(SaveLoadResult.Status.CORRUPT, "Save '%s' cannot be opened." % save_name)
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if text.is_empty() or json.parse(text) != OK:
		return SaveLoadResult.failure(SaveLoadResult.Status.CORRUPT, "Save '%s' is not readable." % save_name)
	return SaveCodec.decode(json.data)


## Save names without extension, sorted alphabetically.
func list_saves() -> PackedStringArray:
	var names: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(_dir)
	if dir == null:
		return names
	for file_name: String in dir.get_files():
		if file_name.ends_with(EXTENSION):
			names.append(file_name.trim_suffix(EXTENSION))
	names.sort()
	return names


func delete(save_name: String) -> Error:
	if not exists(save_name):
		return ERR_FILE_NOT_FOUND
	return DirAccess.remove_absolute(path_for(save_name))


## What the menu shows about every save, newest first. Saves that cannot be read are listed
## too, so the player can delete them.
func summaries() -> Array[SaveSummary]:
	var result: Array[SaveSummary] = []
	for save_name: String in list_saves():
		result.append(SaveSummary.of_session(save_name, load_save(save_name)))
	result.sort_custom(func(a: SaveSummary, b: SaveSummary) -> bool:
		return a.saved_at_unix > b.saved_at_unix if a.saved_at_unix != b.saved_at_unix else a.save_name > b.save_name)
	return result


## Deletes the oldest saves until at most `keep` are left. Returns how many were deleted.
func prune(keep: int) -> int:
	var all: Array[SaveSummary] = summaries()
	var deleted: int = 0
	for i: int in range(maxi(keep, 0), all.size()):
		if delete(all[i].save_name) == OK:
			deleted += 1
	return deleted
