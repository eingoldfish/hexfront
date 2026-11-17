class_name GameState
extends RefCounted
## The complete state of a match as plain data (ADR 0002).
##
## Changed only by Command.apply(), which GameSession calls. The view reads it and reacts to
## GameSession signals; it never writes here. Cities and research join in later phases, each
## with its own to_dict()/from_dict() part.

const FIRST_TURN: int = 1

var turn: int = FIRST_TURN
var current_player_index: int = 0
var players: Array[PlayerState] = []
var rng: GameRng = GameRng.new()
## The content data this match is played with. Held here so it is loaded once, not on every
## use; never saved (see GameRules).
var rules: GameRules
var map: HexMap
var armies: Array[Army] = []
var next_army_id: int = 1
## Explored tiles per player id (ADR 0007). What is in sight right now is computed by FogOfWar.
var explored: Dictionary[int, ExploredTiles] = {}
## The battle waiting for its result, or null (ADR 0009).
var pending_battle: PendingBattle = null
var next_battle_id: int = 1


## `match_rules` null means the game's own data under data/.
func _init(match_rules: GameRules = null) -> void:
	rules = match_rules if match_rules != null else GameRules.load_default()


## A new match: map and start positions come from the seed, so the same seed always gives the
## same world. Every player starts with one army.
static func new_game(
	seed_value: int, match_players: Array[PlayerState], map_radius: int, match_rules: GameRules = null
) -> GameState:
	var state: GameState = GameState.new(match_rules)
	state.players = match_players.duplicate()
	state.rng = GameRng.new(seed_value)
	var settings: MapGenSettings = state.rules.map_gen
	state.map = MapGenerator.generate(state.rng, map_radius, state.rules.terrain, settings)
	var starts: Array[Vector2i] = StartPositions.pick(
		state.map, state.players.size(), state.rng.derive("start"), settings
	)
	for i: int in starts.size():
		state.add_army(state.players[i].id, starts[i], state.rules.army.starting_units)
	for player: PlayerState in state.players:
		state.explored[player.id] = ExploredTiles.create(state.map.tile_count())
		FogOfWar.reveal_visible(state, player.id)
	return state


func current_player() -> PlayerState:
	return players[current_player_index]


func find_player(player_id: int) -> PlayerState:
	for player: PlayerState in players:
		if player.id == player_id:
			return player
	return null


## Creates an army with full movement. Commands call this; the view never does.
func add_army(owner_id: int, hex: Vector2i, unit_type_ids: Array[StringName]) -> Army:
	var army: Army = Army.create(next_army_id, owner_id, hex, unit_type_ids, rules.units)
	army.movement_left = army.movement_points(rules.units)
	next_army_id += 1
	armies.append(army)
	return army


## Takes an army off the map, e.g. after it was destroyed in a battle.
func remove_army(army_id: int) -> void:
	for i: int in armies.size():
		if armies[i].id == army_id:
			armies.remove_at(i)
			return


func find_army(army_id: int) -> Army:
	for army: Army in armies:
		if army.id == army_id:
			return army
	return null


## The army standing on `hex`, or null. At most one army per tile (concept decision 2).
func army_at(hex: Vector2i) -> Army:
	for army: Army in armies:
		if army.hex == hex:
			return army
	return null


func armies_of(player_id: int) -> Array[Army]:
	return armies.filter(func(army: Army) -> bool: return army.owner_id == player_id)


func to_dict() -> Dictionary:
	var player_dicts: Array[Dictionary] = []
	for player: PlayerState in players:
		player_dicts.append(player.to_dict())
	var army_dicts: Array[Dictionary] = []
	for army: Army in armies:
		army_dicts.append(army.to_dict())
	return {
		"turn": turn,
		"current_player_index": current_player_index,
		"players": player_dicts,
		"rng": rng.to_dict(),
		"map": map.to_dict(),
		"armies": army_dicts,
		"next_army_id": next_army_id,
		"explored": _explored_to_dict(),
		"pending_battle": pending_battle.to_dict() if pending_battle != null else null,
		"next_battle_id": next_battle_id,
	}


func _explored_to_dict() -> Dictionary:
	var result: Dictionary = {}
	for player_id: int in explored:
		result[str(player_id)] = explored[player_id].to_base64()
	return result


## Checks `data` against the rules it will be loaded with (null: the game's own data).
static func is_valid_dict(data: Dictionary, match_rules: GameRules = null) -> bool:
	var checked: GameRules = match_rules if match_rules != null else GameRules.load_default()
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
	if not DictCheck.has_type(data, "map", TYPE_DICTIONARY) or not HexMap.is_valid_dict(data["map"], checked.terrain):
		return false
	return _armies_are_valid(data, checked) and _explored_is_valid(data) and _battle_is_valid(data)


## The open battle, if any, must be between two existing armies of different players that
## stand next to each other, the attacker belonging to the player whose turn it is.
static func _battle_is_valid(data: Dictionary) -> bool:
	if not DictCheck.has_int(data, "next_battle_id", 1, DictCheck.MAX_SAFE_JSON_INT) or not data.has("pending_battle"):
		return false
	if data["pending_battle"] == null:
		return true
	if not data["pending_battle"] is Dictionary or not PendingBattle.is_valid_dict(data["pending_battle"]):
		return false
	var battle: PendingBattle = PendingBattle.from_dict(data["pending_battle"])
	if battle.id >= int(data["next_battle_id"]):
		return false
	var attacker: Dictionary = {}
	var defender: Dictionary = {}
	for army_data: Dictionary in data["armies"]:
		if int(army_data["id"]) == battle.attacker_army_id:
			attacker = army_data
		elif int(army_data["id"]) == battle.defender_army_id:
			defender = army_data
	if attacker.is_empty() or defender.is_empty() or int(attacker["owner_id"]) == int(defender["owner_id"]):
		return false
	var current: Dictionary = (data["players"] as Array)[int(data["current_player_index"])]
	if int(attacker["owner_id"]) != int(current["id"]):
		return false
	var from: Array = attacker["hex"]
	var to: Array = defender["hex"]
	return HexMath.distance(Vector2i(int(from[0]), int(from[1])), Vector2i(int(to[0]), int(to[1]))) == 1


## One explored bitmap per player, each as long as the map.
static func _explored_is_valid(data: Dictionary) -> bool:
	if not DictCheck.has_type(data, "explored", TYPE_DICTIONARY):
		return false
	var entries: Dictionary = data["explored"]
	var radius: int = int((data["map"] as Dictionary)["radius"])
	var tile_count: int = 3 * radius * (radius + 1) + 1
	var player_dicts: Array = data["players"]
	if entries.size() != player_dicts.size():
		return false
	for player_data: Dictionary in player_dicts:
		var key: String = str(int(player_data["id"]))
		if not DictCheck.has_type(entries, key, TYPE_STRING) or not ExploredTiles.is_valid_base64(entries[key], tile_count):
			return false
	return true


## Every army must be well-formed, belong to a player, stand on the map, have its own tile
## and an id below next_army_id.
static func _armies_are_valid(data: Dictionary, checked: GameRules) -> bool:
	if not DictCheck.has_type(data, "armies", TYPE_ARRAY):
		return false
	if not DictCheck.has_int(data, "next_army_id", 1, DictCheck.MAX_SAFE_JSON_INT):
		return false
	var catalog: UnitCatalog = checked.units
	var max_units: int = checked.army.max_units_per_army
	var player_ids: Dictionary[int, bool] = {}
	for player_data: Dictionary in data["players"]:
		player_ids[int(player_data["id"])] = true
	var map_radius: int = int((data["map"] as Dictionary)["radius"])
	var ids: Dictionary[int, bool] = {}
	var tiles: Dictionary[Vector2i, bool] = {}
	for army_data: Variant in data["armies"]:
		if not army_data is Dictionary or not Army.is_valid_dict(army_data, catalog, max_units):
			return false
		var army: Army = Army.from_dict(army_data)
		if ids.has(army.id) or tiles.has(army.hex) or not player_ids.has(army.owner_id):
			return false
		if army.id >= int(data["next_army_id"]) or HexMath.distance(HexMap.ORIGIN, army.hex) > map_radius:
			return false
		ids[army.id] = true
		tiles[army.hex] = true
	return true


## Expects data that passed is_valid_dict() with the same rules.
static func from_dict(data: Dictionary, match_rules: GameRules = null) -> GameState:
	var state: GameState = GameState.new(match_rules)
	state.turn = int(data["turn"])
	state.current_player_index = int(data["current_player_index"])
	var player_dicts: Array = data["players"]
	for player_data: Dictionary in player_dicts:
		state.players.append(PlayerState.from_dict(player_data))
	state.rng = GameRng.from_dict(data["rng"])
	state.map = HexMap.from_dict(data["map"], state.rules.terrain)
	var army_dicts: Array = data["armies"]
	for army_data: Dictionary in army_dicts:
		state.armies.append(Army.from_dict(army_data))
	state.next_army_id = int(data["next_army_id"])
	var entries: Dictionary = data["explored"]
	for key: String in entries:
		state.explored[key.to_int()] = ExploredTiles.from_base64(entries[key], state.map.tile_count())
	if data["pending_battle"] != null:
		state.pending_battle = PendingBattle.from_dict(data["pending_battle"])
	state.next_battle_id = int(data["next_battle_id"])
	return state
