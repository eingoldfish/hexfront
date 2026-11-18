class_name FogOfWar
extends RefCounted
## Two-level fog of war (ADR 0007):
## - explored: permanent, part of the save (GameState.explored);
## - in sight: everything within sight of the player's own armies and cities, computed from
##   the current positions, never stored. Allies join as sight sources in Phase 4.
##
## Bots get their picture of the world through these functions too, so they cannot see more
## than a human in their place (ADR 0002).


## All map tiles currently in sight of `player_id`.
static func visible_hexes(state: GameState, player_id: int) -> Dictionary[Vector2i, bool]:
	var result: Dictionary[Vector2i, bool] = {}
	for army: Army in state.armies_of(player_id):
		for hex: Vector2i in HexMath.within(army.hex, army_sight_radius(state, army, army.hex)):
			if state.map.contains(hex):
				result[hex] = true
	# A city sees its territory and a bit beyond (ADR 0018). The circle ignores that a
	# neighbouring city may own part of it: a city still looks across its own border.
	for city: City in state.cities_of(player_id):
		for hex: Vector2i in HexMath.within(city.hex, state.rules.city.sight_radius_of(city)):
			if state.map.contains(hex):
				result[hex] = true
	return result


## How far `army` sees when it stands on `hex`: as far as its farthest-seeing troop, and
## farther from a height (the relief's sight bonus). Everything that reveals land for an army
## asks here, so sight is the same while standing and while walking.
static func army_sight_radius(state: GameState, army: Army, hex: Vector2i) -> int:
	var bonus: int = state.map.get_relief(hex).sight_bonus if state.map.contains(hex) else 0
	return army.sight_radius(state.rules.units) + bonus


static func is_explored(state: GameState, player_id: int, hex: Vector2i) -> bool:
	var explored: ExploredTiles = state.explored.get(player_id)
	var index: int = state.map.index_of(hex)
	return explored != null and index >= 0 and explored.is_explored(index)


## Marks everything the player's armies and cities currently see as explored.
static func reveal_visible(state: GameState, player_id: int) -> void:
	for hex: Vector2i in visible_hexes(state, player_id):
		_mark(state, player_id, hex)


## Marks the tiles within `radius` of `center` as explored for the player.
static func reveal_around(state: GameState, player_id: int, center: Vector2i, radius: int) -> void:
	for hex: Vector2i in HexMath.within(center, radius):
		if state.map.contains(hex):
			_mark(state, player_id, hex)


## Explores the whole map for one player. For tests and debugging, never part of the rules.
static func reveal_all(state: GameState, player_id: int) -> void:
	for hex: Vector2i in state.map.all_hexes():
		_mark(state, player_id, hex)


static func _mark(state: GameState, player_id: int, hex: Vector2i) -> void:
	if not state.explored.has(player_id):
		state.explored[player_id] = ExploredTiles.create(state.map.tile_count())
	state.explored[player_id].mark(state.map.index_of(hex))
