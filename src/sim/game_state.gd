class_name GameState
extends RefCounted
## The complete state of a match as plain data (ADR 0002).
##
## Changed only by Command.apply(), which GameSession calls. The view reads it and reacts to
## GameSession signals; it never writes here. Armies, cities and research join in later
## phases, each with its own to_dict()/from_dict() part.

const FIRST_TURN: int = 1

var turn: int = FIRST_TURN
var current_player_index: int = 0
var players: Array[PlayerState] = []
var rng: GameRng = GameRng.new()
var map: HexMap


## A new match: the map is generated from the seed, so the same seed always gives the same world.
static func new_game(seed_value: int, match_players: Array[PlayerState], map_radius: int) -> GameState:
	var state: GameState = GameState.new()
	state.players = match_players.duplicate()
	state.rng = GameRng.new(seed_value)
	state.map = MapGenerator.generate(
		state.rng, map_radius, TerrainCatalog.load_default(), MapGenSettings.load_default()
	)
	return state


func current_player() -> PlayerState:
	return players[current_player_index]


func find_player(player_id: int) -> PlayerState:
	for player: PlayerState in players:
		if player.id == player_id:
			return player
	return null


func to_dict() -> Dictionary:
	var player_dicts: Array[Dictionary] = []
	for player: PlayerState in players:
		player_dicts.append(player.to_dict())
	return {
		"turn": turn,
		"current_player_index": current_player_index,
		"players": player_dicts,
		"rng": rng.to_dict(),
		"map": map.to_dict(),
	}


static func is_valid_dict(data: Dictionary) -> bool:
	if not DictCheck.has_int(data, "turn", FIRST_TURN, DictCheck.MAX_SAFE_JSON_INT):
		return false
	if not DictCheck.has_type(data, "players", TYPE_ARRAY):
		return false
	var player_dicts: Array = data["players"]
	for player_data: Variant in player_dicts:
		if not player_data is Dictionary or not PlayerState.is_valid_dict(player_data):
			return false
	var max_index: int = maxi(player_dicts.size() - 1, 0)
	if not DictCheck.has_int(data, "current_player_index", 0, max_index):
		return false
	if not DictCheck.has_type(data, "rng", TYPE_DICTIONARY) or not GameRng.is_valid_dict(data["rng"]):
		return false
	return (
		DictCheck.has_type(data, "map", TYPE_DICTIONARY)
		and HexMap.is_valid_dict(data["map"], TerrainCatalog.load_default())
	)


## Expects data that passed is_valid_dict().
static func from_dict(data: Dictionary) -> GameState:
	var state: GameState = GameState.new()
	state.turn = int(data["turn"])
	state.current_player_index = int(data["current_player_index"])
	var player_dicts: Array = data["players"]
	for player_data: Dictionary in player_dicts:
		state.players.append(PlayerState.from_dict(player_data))
	state.rng = GameRng.from_dict(data["rng"])
	state.map = HexMap.from_dict(data["map"], TerrainCatalog.load_default())
	return state
