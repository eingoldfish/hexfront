class_name BotRegions
extends RefCounted
## Which tiles hang together as one player knows the world: land a land army walks over
## without a ship (no mountains, they need the ability), and water. A bot asks this to tell
## whether a target lies beyond the sea. Only explored tiles count; what lies under the fog
## belongs to no region.
##
## Regions are found when first asked for, by one flood fill each. They are worked out from
## what the player had explored when this was made: a bot makes one when its turn begins, so
## every answer of a turn follows from the state the turn began with, and land explored
## during the turn does not split a region into two.

const NONE: int = -1

var _state: GameState
var _explored: ExploredTiles
## Tile -> region id, for every tile looked at (NONE for tiles of no region of that kind).
var _land: Dictionary[Vector2i, int] = {}
var _water: Dictionary[Vector2i, int] = {}
## Region id -> true if one of its tiles borders a tile the player has not explored.
var _land_frontier: Array[bool] = []
var _water_frontier: Array[bool] = []
## Water region id -> the land regions on its shores.
var _shores: Array[Dictionary] = []


func _init(state: GameState, player_id: int) -> void:
	_state = state
	var explored: ExploredTiles = state.explored.get(player_id)
	_explored = explored.copy() if explored != null else null


## The land region of this tile, or NONE if it is no explored land an army can stand on.
func land_of(hex: Vector2i) -> int:
	if not _land.has(hex):
		if not _is_land(hex):
			_land[hex] = NONE
		else:
			_land_frontier.append(_fill(hex, _land, _land_frontier.size(), _is_land))
	return _land[hex]


## The water region of this tile, or NONE if it is no explored water.
func water_of(hex: Vector2i) -> int:
	if not _water.has(hex):
		if not _is_water(hex):
			_water[hex] = NONE
		else:
			var id: int = _water_frontier.size()
			_shores.append({})
			_water_frontier.append(_fill(hex, _water, id, _is_water))
	return _water[hex]


## True if the land region borders unexplored tiles: there is something left to find on foot.
func land_has_frontier(region: int) -> bool:
	return region != NONE and _land_frontier[region]


## True if a ship on this water region gets somewhere: it borders unexplored tiles or land
## other than `home` (a land region).
func water_leads_away_from(region: int, home: int) -> bool:
	if region == NONE:
		return false
	if _water_frontier[region]:
		return true
	for land: int in _shores[region]:
		if land != home:
			return true
	return false


## Flood fill from `start` over tiles `belongs` accepts; marks them with `id` in `regions`.
## Returns whether the region borders unexplored tiles.
func _fill(start: Vector2i, regions: Dictionary[Vector2i, int], id: int, belongs: Callable) -> bool:
	var frontier: bool = false
	var is_water: bool = regions == _water
	var queue: Array[Vector2i] = [start]
	regions[start] = id
	var head: int = 0
	while head < queue.size():
		var hex: Vector2i = queue[head]
		head += 1
		for n: Vector2i in HexMath.neighbors(hex):
			if not _state.map.contains(n) or regions.has(n) and regions[n] != NONE:
				continue
			if not _is_explored(n):
				frontier = true
			elif belongs.call(n):
				regions[n] = id
				queue.append(n)
			elif is_water:
				var shore: int = land_of(n)
				if shore != NONE:
					_shores[id][shore] = true
	return frontier


func _is_explored(hex: Vector2i) -> bool:
	var index: int = _state.map.index_of(hex)
	return _explored != null and index >= 0 and _explored.is_explored(index)


func _is_land(hex: Vector2i) -> bool:
	return _is_explored(hex) and _state.map.can_land_army_stand_on(hex, false)


func _is_water(hex: Vector2i) -> bool:
	return _is_explored(hex) and SeaTravel.is_water(_state, hex)
