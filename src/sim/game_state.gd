class_name GameState
extends RefCounted
## The complete state of a match as plain data (ADR 0002).
##
## Changed only by Command.apply(), which GameSession calls. The view reads it and reacts to
## GameSession signals; it never writes here. Research and stockpiles join later in Phase 3,
## each with its own to_dict()/from_dict() part.

const FIRST_TURN: int = 1

var turn: int = FIRST_TURN
var current_player_index: int = 0
## How the match is won: one of the GameMode ids (ADR 0023).
var game_mode: StringName = GameMode.CLASSIC
## How strong the bots play: one of the Difficulty ids.
var difficulty: StringName = Difficulty.NORMAL
## What kind of map the match was generated with: a MapType id (ADR 0025), empty for maps
## from before the map types. The map itself is in `map`; this only names it.
var map_type_id: StringName = &""
## The match is decided or the last human is out. Nothing can be ordered any more.
var is_over: bool = false
## Who won, or Victory.NO_WINNER.
var winner_id: int = Victory.NO_WINNER
## Lookup of `cities` by id and by tile, see _refresh_city_index().
var _city_by_id: Dictionary[int, City] = {}
var _city_by_hex: Dictionary[Vector2i, City] = {}
var _city_index_key: Array = []
## Territory.city_by_hex of this state and what it was worked out for; not saved.
var territory_cache: Dictionary[Vector2i, int] = {}
var territory_cache_key: Array = []
var players: Array[PlayerState] = []
var rng: GameRng = GameRng.new()
## The content data this match is played with. Held here so it is loaded once, not on every
## use; never saved (see GameRules).
var rules: GameRules
var map: HexMap
var armies: Array[Army] = []
var next_army_id: int = 1
## In order of their ids (Territory relies on it).
var cities: Array[City] = []
var next_city_id: int = 1
## What stands on a tile: building id per tile (ADR 0019). At most one per tile.
var buildings: Dictionary[Vector2i, StringName] = {}
## Levels of the buildings above level 1 (ADR 0021, addendum). Use building_level().
var building_levels: Dictionary[Vector2i, int] = {}
## Tiles something was built or done on in the current player's turn. A tile takes one
## building or action per turn: clearing and planting the same tile takes two turns.
var worked_tiles: Dictionary[Vector2i, bool] = {}
## Stockpile per player id. Use stockpile_of().
var stockpiles: Dictionary[int, Stockpile] = {}
## Research per player id (ADR 0021). Use research_of().
var research: Dictionary[int, PlayerResearch] = {}
## The battle waiting for its result, or null. While set, only BattleResolvedCommand is
## legal (ADR 0012).
var pending_battle: PendingBattle
var next_battle_number: int = 1
## Explored tiles per player id (ADR 0007). What is in sight right now is computed by FogOfWar.
var explored: Dictionary[int, ExploredTiles] = {}


## `match_rules` null means the game's own data under data/.
func _init(match_rules: GameRules = null) -> void:
	rules = match_rules if match_rules != null else GameRules.load_default()


## A new match: map, start positions and cities come from the seed, so the same seed always
## gives the same world. Every player starts with a capital and one army standing in it.
static func new_game(
	seed_value: int, match_players: Array[PlayerState], map_radius: int, match_rules: GameRules = null,
	mode: StringName = GameMode.CLASSIC, bot_difficulty: StringName = Difficulty.NORMAL,
	map_type: StringName = &""
) -> GameState:
	var state: GameState = GameState.new(match_rules)
	state.game_mode = mode
	state.difficulty = bot_difficulty
	state.players = match_players.duplicate()
	state.rng = GameRng.new(seed_value)
	var settings: MapGenSettings = state.rules.map_gen
	var shape: MapType = settings.map_type(map_type)
	state.map_type_id = shape.id
	state.map = MapGenerator.generate(state.rng, map_radius, state.rules.terrain, settings, shape)
	# Start positions and neutral cities both need the landmasses; on big maps they are dear.
	var landmass_size: Dictionary[Vector2i, int] = StartPositions.landmass_sizes(state.map)
	var starts: Array[Vector2i] = StartPositions.pick(
		state.map, state.players.size(), state.rng.derive("start"), settings, landmass_size,
		MapGenerator.start_min_distance(map_radius, settings, shape)
	)
	for i: int in starts.size():
		state.add_city(starts[i], state.players[i].id, true)
		state.add_army(state.players[i].id, starts[i], state.rules.army.starting_units)
	var settled: int = MapGenerator.settled_radius(map_radius, settings)
	for hex: Vector2i in CityPlacement.pick_neutral(state.map, starts, state.rng.derive("cities"), state.rules.city, settled, landmass_size):
		state.add_city(hex, City.NO_OWNER, false)
	for player: PlayerState in state.players:
		state.stockpiles[player.id] = Stockpile.create(state.rules.economy.starting_stockpile)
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


## Takes an army off the map. Commands call this; the view never does.
func remove_army(army_id: int) -> void:
	armies = armies.filter(func(army: Army) -> bool: return army.id != army_id)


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


## Puts a city on the map. Only new_game() and commands call this; the view never does.
func add_city(hex: Vector2i, owner_id: int, is_capital: bool) -> City:
	var city: City = City.create(next_city_id, hex, owner_id, is_capital)
	next_city_id += 1
	cities.append(city)
	return city


func find_city(city_id: int) -> City:
	_refresh_city_index()
	return _city_by_id.get(city_id)


## The city standing on `hex`, or null.
func city_at(hex: Vector2i) -> City:
	_refresh_city_index()
	return _city_by_hex.get(hex)


## Big maps have thousands of cities (ADR 0025), and bots look cities up for every tile of
## every territory: searching the list each time took seconds per bot turn. The lookup is
## rebuilt when a city is added or removed or a city changes its id or tile.
func _refresh_city_index() -> void:
	var key: Array = city_layout_key()
	if _city_index_key == key:
		return
	_city_by_id.clear()
	_city_by_hex.clear()
	for city: City in cities:
		_city_by_id[city.id] = city
		_city_by_hex[city.hex] = city
	_city_index_key = key


## Changes whenever the cities change in a way lookups worked out from them depend on: a city
## added or removed, an id, tile or level changed, or another map.
func city_layout_key() -> Array:
	return [cities.size(), City.layout_changes, map.get_instance_id() if map != null else 0]


func cities_of(player_id: int) -> Array[City]:
	return cities.filter(func(city: City) -> bool: return city.owner_id == player_id)


## The building standing on `hex`, or null.
func building_at(hex: Vector2i) -> BuildingType:
	return rules.buildings.find(buildings[hex]) if buildings.has(hex) else null


## The research of a player; none done if they have none yet.
func research_of(player_id: int) -> PlayerResearch:
	if not research.has(player_id):
		research[player_id] = PlayerResearch.new()
	return research[player_id]


## The level of the building on `hex`: 1 unless it was upgraded. 0 if nothing stands there.
func building_level(hex: Vector2i) -> int:
	if not buildings.has(hex):
		return 0
	return building_levels.get(hex, 1)


## The stockpile of a player; an empty one if they have none yet.
func stockpile_of(player_id: int) -> Stockpile:
	if not stockpiles.has(player_id):
		stockpiles[player_id] = Stockpile.new()
	return stockpiles[player_id]


func to_dict() -> Dictionary:
	var player_dicts: Array[Dictionary] = []
	for player: PlayerState in players:
		player_dicts.append(player.to_dict())
	var army_dicts: Array[Dictionary] = []
	for army: Army in armies:
		army_dicts.append(army.to_dict())
	var city_dicts: Array[Dictionary] = []
	for city: City in cities:
		city_dicts.append(city.to_dict())
	return {
		"turn": turn,
		"current_player_index": current_player_index,
		"game_mode": String(game_mode),
		"difficulty": String(difficulty),
		"map_type": String(map_type_id),
		"is_over": is_over,
		"winner_id": winner_id,
		"players": player_dicts,
		"rng": rng.to_dict(),
		"map": map.to_dict(),
		"armies": army_dicts,
		"next_army_id": next_army_id,
		"cities": city_dicts,
		"next_city_id": next_city_id,
		"buildings": _buildings_to_array(),
		"worked_tiles": _worked_tiles_to_array(),
		"stockpiles": _stockpiles_to_dict(),
		"research": _research_to_dict(),
		"pending_battle": pending_battle.to_dict() if pending_battle != null else null,
		"next_battle_number": next_battle_number,
		"explored": _explored_to_dict(),
	}


## Buildings in the order of the map's tiles, so the same state always saves the same text.
func _buildings_to_array() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for hex: Vector2i in map.all_hexes():
		if buildings.has(hex):
			result.append({"hex": [hex.x, hex.y], "id": String(buildings[hex]), "level": building_level(hex)})
	return result


## In the order of the map's tiles, like the buildings.
func _worked_tiles_to_array() -> Array:
	var result: Array = []
	for hex: Vector2i in map.all_hexes():
		if worked_tiles.has(hex):
			result.append([hex.x, hex.y])
	return result


func _research_to_dict() -> Dictionary:
	var result: Dictionary = {}
	for player: PlayerState in players:
		result[str(player.id)] = research_of(player.id).to_dict()
	return result


func _stockpiles_to_dict() -> Dictionary:
	var result: Dictionary = {}
	for player: PlayerState in players:
		result[str(player.id)] = stockpile_of(player.id).to_dict()
	return result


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
	if not _match_is_valid(data):
		return false
	# Saves from before the map types (ADR 0025) have none or an empty one.
	if data.has("map_type") and not _map_type_is_valid(data["map_type"], checked):
		return false
	if not DictCheck.has_type(data, "rng", TYPE_DICTIONARY) or not GameRng.is_valid_dict(data["rng"]):
		return false
	if not DictCheck.has_type(data, "map", TYPE_DICTIONARY) or not HexMap.is_valid_dict(data["map"], checked.terrain):
		return false
	return (
		_armies_are_valid(data, checked) and _cities_are_valid(data, checked)
		and _buildings_are_valid(data, checked) and _stockpiles_are_valid(data, checked)
		and _research_is_valid(data, checked)
		and _explored_is_valid(data) and _battle_is_valid(data)
	)


static func _map_type_is_valid(value: Variant, checked: GameRules) -> bool:
	return value is String and (String(value).is_empty() or checked.map_gen.has_map_type(StringName(String(value))))


## Every building is a known kind (not an action) on its own tile of the map.
static func _buildings_are_valid(data: Dictionary, checked: GameRules) -> bool:
	if not DictCheck.has_type(data, "buildings", TYPE_ARRAY):
		return false
	var map_radius: int = int((data["map"] as Dictionary)["radius"])
	var tiles: Dictionary[Vector2i, bool] = {}
	for entry: Variant in data["buildings"]:
		if not entry is Dictionary:
			return false
		var building_data: Dictionary = entry
		if not DictCheck.has_int_array(building_data, "hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS):
			return false
		if not DictCheck.has_type(building_data, "id", TYPE_STRING):
			return false
		var position: Array = building_data["hex"]
		var hex: Vector2i = Vector2i(int(position[0]), int(position[1]))
		var type: BuildingType = checked.buildings.find(StringName(String(building_data["id"])))
		if type == null or type.is_action or tiles.has(hex) or HexMath.distance(HexMap.ORIGIN, hex) > map_radius:
			return false
		# No building is higher than the tree has levels for its kind.
		var top_level: int = 1 + Research.building_upgrade_techs(checked, type).size()
		if not DictCheck.has_int(building_data, "level", 1, top_level):
			return false
		tiles[hex] = true
	return _worked_tiles_are_valid(data, map_radius)


## Tiles of the map, each at most once.
static func _worked_tiles_are_valid(data: Dictionary, map_radius: int) -> bool:
	if not DictCheck.has_type(data, "worked_tiles", TYPE_ARRAY):
		return false
	var seen: Dictionary[Vector2i, bool] = {}
	for entry: Variant in data["worked_tiles"]:
		var holder: Dictionary = {"hex": entry}
		if not DictCheck.has_int_array(holder, "hex", 2, -HexMap.MAX_RADIUS, HexMap.MAX_RADIUS):
			return false
		var position: Array = entry
		var hex: Vector2i = Vector2i(int(position[0]), int(position[1]))
		if seen.has(hex) or HexMath.distance(HexMap.ORIGIN, hex) > map_radius:
			return false
		seen[hex] = true
	return true


## One research record per player, of known technologies.
static func _research_is_valid(data: Dictionary, checked: GameRules) -> bool:
	if not DictCheck.has_type(data, "research", TYPE_DICTIONARY):
		return false
	var entries: Dictionary = data["research"]
	var player_dicts: Array = data["players"]
	if entries.size() != player_dicts.size():
		return false
	for player_data: Dictionary in player_dicts:
		var key: String = str(int(player_data["id"]))
		if not DictCheck.has_type(entries, key, TYPE_DICTIONARY) or not PlayerResearch.is_valid_dict(entries[key], checked.techs):
			return false
	return true


## One stockpile per player, of known resources.
static func _stockpiles_are_valid(data: Dictionary, checked: GameRules) -> bool:
	if not DictCheck.has_type(data, "stockpiles", TYPE_DICTIONARY):
		return false
	var entries: Dictionary = data["stockpiles"]
	var player_dicts: Array = data["players"]
	if entries.size() != player_dicts.size():
		return false
	for player_data: Dictionary in player_dicts:
		var key: String = str(int(player_data["id"]))
		if not DictCheck.has_type(entries, key, TYPE_DICTIONARY) or not Stockpile.is_valid_dict(entries[key], checked.resources):
			return false
	return true


## Every city must be well-formed, stand on the map on its own tile, belong to a player or
## to nobody, and have an id below next_city_id. Ids rise in the order of the list. Level and
## improvements must be ones the rules know.
static func _cities_are_valid(data: Dictionary, checked: GameRules) -> bool:
	if not DictCheck.has_type(data, "cities", TYPE_ARRAY):
		return false
	if not DictCheck.has_int(data, "next_city_id", 1, DictCheck.MAX_SAFE_JSON_INT):
		return false
	var player_ids: Dictionary[int, bool] = {City.NO_OWNER: true}
	for player_data: Dictionary in data["players"]:
		player_ids[int(player_data["id"])] = true
	var map_radius: int = int((data["map"] as Dictionary)["radius"])
	var tiles: Dictionary[Vector2i, bool] = {}
	var last_id: int = -1
	for city_data: Variant in data["cities"]:
		if not city_data is Dictionary or not City.is_valid_dict(city_data):
			return false
		var city: City = City.from_dict(city_data)
		if city.id <= last_id or city.id >= int(data["next_city_id"]):
			return false
		if tiles.has(city.hex) or not player_ids.has(city.owner_id):
			return false
		if not _improvements_are_valid(city, checked.city) or not _training_is_valid(city, checked.units):
			return false
		if HexMath.distance(HexMap.ORIGIN, city.hex) > map_radius:
			return false
		last_id = city.id
		tiles[city.hex] = true
	return true


## The mode is known, a winner is one of the players, and a won match is over. Players that
## are out have no city, and the cities' capital owners are players of the match.
static func _match_is_valid(data: Dictionary) -> bool:
	if not DictCheck.has_type(data, "game_mode", TYPE_STRING) or not GameMode.is_known(StringName(String(data["game_mode"]))):
		return false
	if not DictCheck.has_type(data, "difficulty", TYPE_STRING) or not Difficulty.is_known(StringName(String(data["difficulty"]))):
		return false
	if not DictCheck.has_type(data, "is_over", TYPE_BOOL):
		return false
	if not DictCheck.has_int(data, "winner_id", Victory.NO_WINNER, DictCheck.MAX_SAFE_JSON_INT):
		return false
	var player_ids: Dictionary[int, bool] = {}
	for player_data: Dictionary in data["players"]:
		player_ids[int(player_data["id"])] = bool(player_data["is_eliminated"])
	var winner: int = int(data["winner_id"])
	if winner != Victory.NO_WINNER:
		# Whoever won is a player, still in, and the match is over.
		if not player_ids.has(winner) or player_ids[winner] or not bool(data["is_over"]):
			return false
	if not DictCheck.has_type(data, "cities", TYPE_ARRAY):
		return false
	for city_data: Variant in data["cities"]:
		if not city_data is Dictionary or not City.is_valid_dict(city_data):
			return false
		var city: City = City.from_dict(city_data)
		if city.capital_of != City.NO_OWNER and (not player_ids.has(city.capital_of) or not city.is_capital):
			return false
		if player_ids.get(city.owner_id, false):
			return false
	return true


## The open battle, if any, must be well-formed and fit the armies; from_dict() checks the
## latter by PendingBattle.matches() once the armies exist, so here only the shape.
static func _battle_is_valid(data: Dictionary) -> bool:
	if not DictCheck.has_int(data, "next_battle_number", 1, DictCheck.MAX_SAFE_JSON_INT):
		return false
	if not data.has("pending_battle"):
		return false
	var battle_data: Variant = data["pending_battle"]
	if battle_data == null:
		return true
	if not battle_data is Dictionary or not PendingBattle.is_valid_dict(battle_data):
		return false
	var battle: PendingBattle = PendingBattle.from_dict(battle_data)
	if battle.number >= int(data["next_battle_number"]):
		return false
	# Checked against the armies of the save itself.
	var attacker: Variant = _army_data(data, battle.attacker_army_id)
	var defender: Variant = _army_data(data, battle.defender_army_id)
	if attacker == null or defender == null:
		return false
	var attacker_army: Army = Army.from_dict(attacker)
	var defender_army: Army = Army.from_dict(defender)
	return (
		attacker_army.owner_id != defender_army.owner_id
		and attacker_army.hex == battle.origin_hex
		and defender_army.hex == battle.hex
		and HexMath.distance(battle.origin_hex, battle.hex) == 1
	)


## The saved army with this id, or null. Expects armies that passed _armies_are_valid().
static func _army_data(data: Dictionary, army_id: int) -> Variant:
	for army_data: Dictionary in data["armies"]:
		if int(army_data["id"]) == army_id:
			return army_data
	return null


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
## and an id below next_army_id. A militia exists only as the defender of the open battle,
## on the tile of a city of its owner, who may be nobody.
static func _armies_are_valid(data: Dictionary, checked: GameRules) -> bool:
	if not DictCheck.has_type(data, "armies", TYPE_ARRAY):
		return false
	if not DictCheck.has_int(data, "next_army_id", 1, DictCheck.MAX_SAFE_JSON_INT):
		return false
	var catalog: UnitCatalog = checked.units
	# The most any player can ever reach; whether this army's owner may is not checked here.
	var max_units: int = checked.army.max_units_per_army + checked.techs.total_army_size_bonus()
	var player_ids: Dictionary[int, bool] = {}
	for player_data: Dictionary in data["players"]:
		player_ids[int(player_data["id"])] = true
	var map_radius: int = int((data["map"] as Dictionary)["radius"])
	var ids: Dictionary[int, bool] = {}
	var tiles: Dictionary[Vector2i, bool] = {}
	var battle_data: Variant = data.get("pending_battle")
	var defender_id: int = -1
	if battle_data is Dictionary and PendingBattle.is_valid_dict(battle_data):
		defender_id = int((battle_data as Dictionary)["defender_army_id"])
	for army_data: Variant in data["armies"]:
		if not army_data is Dictionary or not Army.is_valid_dict(army_data, catalog, max_units):
			return false
		var army: Army = Army.from_dict(army_data)
		if ids.has(army.id) or tiles.has(army.hex):
			return false
		if army.is_militia:
			if army.id != defender_id or not _is_city_of(data, army.hex, army.owner_id):
				return false
		elif not player_ids.has(army.owner_id):
			return false
		if army.id >= int(data["next_army_id"]) or HexMath.distance(HexMap.ORIGIN, army.hex) > map_radius:
			return false
		ids[army.id] = true
		tiles[army.hex] = true
	return true


## A city trains nothing, or a troop that can be trained, for its owner.
static func _training_is_valid(city: City, units: UnitCatalog) -> bool:
	if not city.is_training():
		return city.training_turns_left == 0 and not city.repeat_training
	var type: UnitType = units.find(city.training_unit_id)
	return type != null and type.is_trainable and not city.is_neutral()


## A city has known improvements, each once. Chosen and still open ones together are no more
## than its upgrades gave it, and no more than there are.
static func _improvements_are_valid(city: City, rules: CityRules) -> bool:
	var granted: int = city.improvements.size() + city.open_choices
	if granted > city.level - City.FIRST_LEVEL or granted > rules.improvements.size():
		return false
	var seen: Dictionary[StringName, bool] = {}
	for improvement_id: StringName in city.improvements:
		if seen.has(improvement_id) or rules.find_improvement(improvement_id) == null:
			return false
		seen[improvement_id] = true
	return true


## True if the save has a city of `owner_id` on `hex`. Tolerates broken city data, which
## _cities_are_valid() rejects on its own.
static func _is_city_of(data: Dictionary, hex: Vector2i, owner_id: int) -> bool:
	if not DictCheck.has_type(data, "cities", TYPE_ARRAY):
		return false
	for city_data: Variant in data["cities"]:
		if city_data is Dictionary and City.is_valid_dict(city_data):
			var city: City = City.from_dict(city_data)
			if city.hex == hex and city.owner_id == owner_id:
				return true
	return false


## Expects data that passed is_valid_dict() with the same rules.
static func from_dict(data: Dictionary, match_rules: GameRules = null) -> GameState:
	var state: GameState = GameState.new(match_rules)
	state.turn = int(data["turn"])
	state.current_player_index = int(data["current_player_index"])
	state.game_mode = StringName(String(data["game_mode"]))
	state.difficulty = StringName(String(data["difficulty"]))
	state.map_type_id = StringName(String(data.get("map_type", "")))
	state.is_over = bool(data["is_over"])
	state.winner_id = int(data["winner_id"])
	var player_dicts: Array = data["players"]
	for player_data: Dictionary in player_dicts:
		state.players.append(PlayerState.from_dict(player_data))
	state.rng = GameRng.from_dict(data["rng"])
	state.map = HexMap.from_dict(data["map"], state.rules.terrain)
	var army_dicts: Array = data["armies"]
	for army_data: Dictionary in army_dicts:
		state.armies.append(Army.from_dict(army_data))
	state.next_army_id = int(data["next_army_id"])
	var city_dicts: Array = data["cities"]
	for city_data: Dictionary in city_dicts:
		state.cities.append(City.from_dict(city_data))
	state.next_city_id = int(data["next_city_id"])
	for building_data: Dictionary in data["buildings"]:
		var position: Array = building_data["hex"]
		var building_hex: Vector2i = Vector2i(int(position[0]), int(position[1]))
		state.buildings[building_hex] = StringName(String(building_data["id"]))
		if int(building_data["level"]) > 1:
			state.building_levels[building_hex] = int(building_data["level"])
	for position: Array in data["worked_tiles"]:
		state.worked_tiles[Vector2i(int(position[0]), int(position[1]))] = true
	var research_dicts: Dictionary = data["research"]
	for key: String in research_dicts:
		state.research[key.to_int()] = PlayerResearch.from_dict(research_dicts[key])
	var stockpile_dicts: Dictionary = data["stockpiles"]
	for key: String in stockpile_dicts:
		state.stockpiles[key.to_int()] = Stockpile.from_dict(stockpile_dicts[key])
	if data["pending_battle"] != null:
		state.pending_battle = PendingBattle.from_dict(data["pending_battle"])
	state.next_battle_number = int(data["next_battle_number"])
	var entries: Dictionary = data["explored"]
	for key: String in entries:
		state.explored[key.to_int()] = ExploredTiles.from_base64(entries[key], state.map.tile_count())
	return state
