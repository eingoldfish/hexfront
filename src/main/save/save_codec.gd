class_name SaveCodec
extends RefCounted
## Save-file content without any file access (ADR 0003): header, version check, migrations
## and the GameState snapshot. SaveStore handles reading and writing the files.

## Raise on every incompatible format change and add a SaveMigrations step.
const CURRENT_SAVE_VERSION: int = 1


## Builds the save data. `game_version` and `saved_at_unix` come from the caller so this stays
## free of engine and clock access and is fully testable.
## The command log is optional and only for debugging and bug reports; loading never needs it.
static func encode(
	session: GameSession, game_version: String, saved_at_unix: int, include_command_log: bool = false
) -> Dictionary:
	var data: Dictionary = {
		"save_version": CURRENT_SAVE_VERSION,
		"game_version": game_version,
		"saved_at": saved_at_unix,
		# String: a 64-bit seed loses digits as a JSON number.
		"seed": str(session.state.rng.get_seed()),
		"state": session.state.to_dict(),
	}
	if include_command_log:
		data["initial_state"] = session.get_initial_state()
		data["commands"] = CommandCodec.to_dicts(session.get_history())
	return data


## Checks, migrates and loads save data (as parsed from JSON). Never returns a half-loaded game.
static func decode(
	data: Variant,
	target_version: int = CURRENT_SAVE_VERSION,
	migration_steps: Dictionary[int, Callable] = SaveMigrations.steps()
) -> SaveLoadResult:
	if not data is Dictionary:
		return SaveLoadResult.failure(SaveLoadResult.Status.CORRUPT, "Save data is not a JSON object.")
	var raw: Dictionary = data
	if not DictCheck.has_int(raw, "save_version", 1, DictCheck.MAX_SAFE_JSON_INT):
		return SaveLoadResult.failure(SaveLoadResult.Status.CORRUPT, "Save version is missing.")

	var version: int = int(raw["save_version"])
	if version > target_version:
		return SaveLoadResult.failure(
			SaveLoadResult.Status.TOO_NEW,
			"Save version %d was made by a newer game version (this one reads up to %d)." % [version, target_version]
		)

	var migrated: Dictionary = SaveMigrations.migrate(raw, target_version, migration_steps)
	if migrated.is_empty():
		return SaveLoadResult.failure(
			SaveLoadResult.Status.CORRUPT, "Save version %d could not be upgraded." % version
		)
	# One set of rules for checking and loading, held by the loaded state from then on.
	var rules: GameRules = GameRules.load_default()
	if not DictCheck.has_type(migrated, "state", TYPE_DICTIONARY) or not GameState.is_valid_dict(migrated["state"], rules):
		return SaveLoadResult.failure(SaveLoadResult.Status.CORRUPT, "Game state in the save is damaged.")

	var result: SaveLoadResult = SaveLoadResult.success(
		GameSession.from_state(GameState.from_dict(migrated["state"], rules))
	)
	result.save_version = version
	# Header fields are informational only; a damaged value must not block loading the game.
	if DictCheck.has_type(migrated, "game_version", TYPE_STRING):
		result.game_version = migrated["game_version"]
	if DictCheck.has_int(migrated, "saved_at", 0, DictCheck.MAX_SAFE_JSON_INT):
		result.saved_at_unix = int(migrated["saved_at"])
	return result
