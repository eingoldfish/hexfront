class_name CityPlacement
extends RefCounted
## Picks the tiles of the neutral cities (ADR 0018): on open land that is more than a rock
## in the sea, spread evenly between the capitals, never closer to another city than the rules allow. Same seed, same cities.


## `capitals` are the start tiles of the players; they count towards the number of cities.
## Cities stand within `settled_radius` of the map's centre (MapGenerator.settled_radius),
## not on the frayed land edge; a negative radius means anywhere.
static func pick_neutral(
	map: HexMap, capitals: Array[Vector2i], rng: GameRng, rules: CityRules, settled_radius: int = -1
) -> Array[Vector2i]:
	# Only passable land tiles have an entry, with the size of their landmass.
	var landmass_size: Dictionary[Vector2i, int] = StartPositions.landmass_sizes(map)
	var candidates: Array[Vector2i] = []
	for hex: Vector2i in map.all_hexes():
		if settled_radius >= 0 and HexMath.distance(HexMap.ORIGIN, hex) > settled_radius:
			continue
		if landmass_size.get(hex, 0) >= maxi(rules.min_landmass_tiles, 1):
			candidates.append(hex)
	var wanted: int = 0
	if rules.land_tiles_per_city > 0:
		wanted = landmass_size.size() / rules.land_tiles_per_city - capitals.size()
	rng.shuffle(candidates)
	# Distance of every candidate to the closest city so far, kept up to date as cities are
	# added, so the whole placement is one pass per city.
	var nearest: PackedInt32Array = []
	nearest.resize(candidates.size())
	nearest.fill(2147483647)
	for capital: Vector2i in capitals:
		_note_city(candidates, nearest, capital)
	var chosen: Array[Vector2i] = []
	while chosen.size() < wanted:
		var best: int = -1
		for i: int in candidates.size():
			if nearest[i] >= rules.min_city_distance and (best < 0 or nearest[i] > nearest[best]):
				best = i
		if best < 0:
			break
		chosen.append(candidates[best])
		_note_city(candidates, nearest, candidates[best])
	return chosen


static func _note_city(candidates: Array[Vector2i], nearest: PackedInt32Array, city: Vector2i) -> void:
	for i: int in candidates.size():
		nearest[i] = mini(nearest[i], HexMath.distance(candidates[i], city))
