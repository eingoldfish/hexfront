class_name SaveLoadResult
extends RefCounted
## Outcome of loading a save. On failure `session` is null and `message` says why,
## so the UI can tell "file missing" from "file damaged" from "made by a newer version".

enum Status { OK, NOT_FOUND, CORRUPT, TOO_NEW }

var status: Status = Status.OK
var session: GameSession = null
var message: String = ""
var save_version: int = 0
var game_version: String = ""
var saved_at_unix: int = 0


static func success(loaded: GameSession) -> SaveLoadResult:
	var result: SaveLoadResult = SaveLoadResult.new()
	result.session = loaded
	return result


static func failure(failed_status: Status, reason: String) -> SaveLoadResult:
	var result: SaveLoadResult = SaveLoadResult.new()
	result.status = failed_status
	result.message = reason
	return result


func is_ok() -> bool:
	return status == Status.OK
