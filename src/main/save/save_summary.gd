class_name SaveSummary
extends RefCounted
## What the list of saved matches shows about one save, without loading the match.

var save_name: String = ""
## False if the file cannot be read as a match of this game version; it can still be deleted.
var is_readable: bool = false
var saved_at_unix: int = 0
var turn: int = 0
var map_radius: int = 0
var map_type_id: StringName = &""
var bot_count: int = 0
var game_mode: StringName = &""
var difficulty: StringName = &""
var is_over: bool = false
## True if the match is over and a human won it.
var is_won: bool = false


## Reads the summary out of a decoded match.
static func of_session(name: String, result: SaveLoadResult) -> SaveSummary:
	var summary: SaveSummary = SaveSummary.new()
	summary.save_name = name
	if not result.is_ok():
		return summary
	var state: GameState = result.session.state
	summary.is_readable = true
	summary.saved_at_unix = result.saved_at_unix
	summary.turn = state.turn
	summary.map_radius = state.map.radius
	summary.map_type_id = state.map_type_id
	summary.bot_count = state.players.filter(func(player: PlayerState) -> bool: return player.is_bot).size()
	summary.game_mode = state.game_mode
	summary.difficulty = state.difficulty
	summary.is_over = state.is_over
	var winner: PlayerState = state.find_player(state.winner_id)
	summary.is_won = winner != null and not winner.is_bot
	return summary
