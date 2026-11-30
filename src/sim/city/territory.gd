class_name Territory
extends RefCounted
## Which tiles belong to which city (ADR 0018): everything within the city's radius. Where two
## territories overlap, a tile belongs to the nearer city, on a tie to the older one.
##
## Computed from the cities, never saved: a territory changes whenever a city grows. The
## result is kept in the state until the cities change (GameState.city_layout_key), since
## bots and commands ask for it many times a turn and big maps have thousands of cities
## (ADR 0025).


## City id per tile, for every tile that belongs to a city. Read-only: it is shared.
static func city_by_hex(state: GameState) -> Dictionary[Vector2i, int]:
	var key: Array = state.city_layout_key()
	if state.territory_cache_key == key:
		return state.territory_cache
	var result: Dictionary[Vector2i, int] = _compute(state)
	result.make_read_only()
	state.territory_cache = result
	state.territory_cache_key = key
	return result


static func _compute(state: GameState) -> Dictionary[Vector2i, int]:
	var result: Dictionary[Vector2i, int] = {}
	var claim_distance: Dictionary[Vector2i, int] = {}
	# Cities are kept in order of their ids, so on a tie the first claim stands.
	for city: City in state.cities:
		var radius: int = state.rules.city.territory_radius(city.level)
		for hex: Vector2i in HexMath.within(city.hex, radius):
			if not state.map.contains(hex):
				continue
			var distance: int = HexMath.distance(city.hex, hex)
			if not claim_distance.has(hex) or distance < claim_distance[hex]:
				claim_distance[hex] = distance
				result[hex] = city.id
	return result


## The tiles of one city, its own tile included.
static func tiles_of(state: GameState, city_id: int) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var owners: Dictionary[Vector2i, int] = city_by_hex(state)
	for hex: Vector2i in owners:
		if owners[hex] == city_id:
			tiles.append(hex)
	return tiles
