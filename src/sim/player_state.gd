class_name PlayerState
extends RefCounted
## One participant of a match, human or bot. Bots and humans share this type because they
## act through the same commands (CLAUDE.md rule 3).

var id: int = 0
var display_name: String = ""
var is_bot: bool = false
## Out of the match: they lost their last city (ADR 0023).
var is_eliminated: bool = false


static func create(player_id: int, name: String, bot: bool) -> PlayerState:
	var player: PlayerState = PlayerState.new()
	player.id = player_id
	player.display_name = name
	player.is_bot = bot
	return player


func to_dict() -> Dictionary:
	return {"id": id, "display_name": display_name, "is_bot": is_bot, "is_eliminated": is_eliminated}


static func is_valid_dict(data: Dictionary) -> bool:
	return (
		DictCheck.has_int(data, "id", 0, DictCheck.MAX_SAFE_JSON_INT)
		and DictCheck.has_type(data, "display_name", TYPE_STRING)
		and DictCheck.has_type(data, "is_bot", TYPE_BOOL)
		and DictCheck.has_type(data, "is_eliminated", TYPE_BOOL)
	)


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> PlayerState:
	# int() because JSON hands every number back as float (ADR 0003).
	var player: PlayerState = create(int(data["id"]), String(data["display_name"]), bool(data["is_bot"]))
	player.is_eliminated = bool(data["is_eliminated"])
	return player
