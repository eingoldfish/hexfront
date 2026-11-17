class_name FogOfWar
extends RefCounted
## Two-level fog of war (ADR 0007):
## - explored: permanent, part of the save (GameState.explored);
## - in sight: everything within sight of the player's own armies, computed from the current
##   positions, never stored. Cities join as sight sources in Phase 3, allies in Phase 4.
##
## Bots get their picture of the world through these functions too, so they cannot see more
## than a human in their place (ADR 0002).


## All map tiles currently in sight of `player_id`.
static func visible_hexes(state: GameState, player_id: int) -> Dictionary[Vector2i, bool]:
	var result: Dictionary[Vector2i, bool] = {}
	var catalog: UnitCatalog = state.rules.units
	for army: Army in state.armies_of(player_id):
		for hex: Vector2i in HexMath.within(army.hex, army.sight_radius(catalog)):
			if state.map.contains(hex):
				result[hex] = true
	return result


static func is_explored(state: GameState, player_id: int, hex: Vector2i) -> bool:
	var explored: ExploredTiles = state.explored.get(player_id)
	var index: int = state.map.index_of(hex)
	return explored != null and index >= 0 and explored.is_explored(index)


## Marks everything the player's armies currently see as explored.
static func reveal_visible(state: GameState, player_id: int) -> void:
	for hex: Vector2i in visible_hexes(state, player_id):
		_mark(state, player_id, hex)


## Marks the tiles within `radius` of `center` as explored for the player. Returns the tiles
## that were new to them.
static func reveal_around(state: GameState, player_id: int, center: Vector2i, radius: int) -> Array[Vector2i]:
	var new_hexes: Array[Vector2i] = []
	for hex: Vector2i in HexMath.within(center, radius):
		if state.map.contains(hex) and not is_explored(state, player_id, hex):
			_mark(state, player_id, hex)
			new_hexes.append(hex)
	return new_hexes


## Explores the whole map for one player. For tests and debugging, never part of the rules.
static func reveal_all(state: GameState, player_id: int) -> void:
	for hex: Vector2i in state.map.all_hexes():
		_mark(state, player_id, hex)


static func _mark(state: GameState, player_id: int, hex: Vector2i) -> void:
	if not state.explored.has(player_id):
		state.explored[player_id] = ExploredTiles.create(state.map.tile_count())
	state.explored[player_id].mark(state.map.index_of(hex))
