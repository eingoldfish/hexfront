class_name CityPlacement
extends RefCounted
## Picks the tiles of the neutral cities (ADR 0018): on open land that is more than a rock
## in the sea, spread evenly between the capitals, never closer to another city than the rules allow. Same seed, same cities.


## `capitals` are the start tiles of the players; they count towards the number of cities.
## Cities stand within `settled_radius` of the map's centre (MapGenerator.settled_radius),
## not on the frayed land edge; a negative radius means anywhere.
## `landmass_size` is StartPositions.landmass_sizes(map) when the caller has it already.
static func pick_neutral(
	map: HexMap, capitals: Array[Vector2i], rng: GameRng, rules: CityRules, settled_radius: int = -1,
	landmass_size: Dictionary[Vector2i, int] = {}
) -> Array[Vector2i]:
	# Only passable land tiles have an entry, with the size of their landmass.
	if landmass_size.is_empty():
		landmass_size = StartPositions.landmass_sizes(map)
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
	return _spread(map, candidates, capitals, wanted, rules.min_city_distance)


## Greedy farthest-point placement: each next city takes the candidate farthest from every
## city so far, as long as that is at least `min_distance`. Candidates wait in buckets by that
## distance. A new city only brings candidates closer that lie nearer to it than the current
## best distance, so only those are looked at again. That keeps maps with thousands of cities
## fast (ADR 0025: radius up to 200); looking at every candidate for every city would take
## minutes there.
static func _spread(
	map: HexMap, candidates: Array[Vector2i], capitals: Array[Vector2i], wanted: int, min_distance: int
) -> Array[Vector2i]:
	var chosen: Array[Vector2i] = []
	if candidates.is_empty() or wanted <= 0:
		return chosen
	# Farther than any two tiles of the map can be apart.
	var far: int = 2 * map.radius + 1
	var slot_of_tile: PackedInt32Array = []
	slot_of_tile.resize(map.tile_count())
	slot_of_tile.fill(-1)
	for i: int in candidates.size():
		slot_of_tile[map.index_of(candidates[i])] = i
	var nearest: PackedInt32Array = []
	nearest.resize(candidates.size())
	nearest.fill(far)
	for capital: Vector2i in capitals:
		for i: int in candidates.size():
			nearest[i] = mini(nearest[i], HexMath.distance(candidates[i], capital))
	# Entries go stale when a candidate's distance shrinks; they are skipped when taken out.
	var buckets: Array[Array] = []
	for _distance: int in far + 1:
		buckets.append([])
	for i: int in candidates.size():
		(buckets[nearest[i]] as Array).append(i)
	var best_distance: int = far
	while chosen.size() < wanted:
		var best: int = _take_farthest(buckets, nearest, best_distance, min_distance)
		if best < 0:
			break
		best_distance = nearest[best]
		chosen.append(candidates[best])
		_bring_closer(map, candidates, slot_of_tile, nearest, buckets, candidates[best], best_distance, min_distance)
	return chosen


## The candidate with the largest distance to all cities, at most `from_distance` and at least
## `min_distance`, or -1. The last one put into a bucket comes first, so ties fall by the
## shuffled order and the same seed gives the same cities.
static func _take_farthest(
	buckets: Array[Array], nearest: PackedInt32Array, from_distance: int, min_distance: int
) -> int:
	for distance: int in range(from_distance, maxi(min_distance, 0) - 1, -1):
		var bucket: Array = buckets[distance]
		while not bucket.is_empty():
			var i: int = bucket.pop_back()
			if nearest[i] == distance:
				return i
	return -1


## Updates the distances after a city was placed on `city`. Only candidates closer to it than
## `reach` can change, and only those that can still get a city (`min_distance` or farther).
static func _bring_closer(
	map: HexMap, candidates: Array[Vector2i], slot_of_tile: PackedInt32Array, nearest: PackedInt32Array,
	buckets: Array[Array], city: Vector2i, reach: int, min_distance: int
) -> void:
	var span: int = reach - 1
	var area: int = 3 * span * (span + 1) + 1
	if area >= candidates.size():
		for i: int in candidates.size():
			_note(nearest, buckets, i, HexMath.distance(candidates[i], city), min_distance)
		return
	for dq: int in range(-span, span + 1):
		for dr: int in range(maxi(-span, -dq - span), mini(span, -dq + span) + 1):
			var tile: int = map.index_of(city + Vector2i(dq, dr))
			if tile >= 0 and slot_of_tile[tile] >= 0:
				_note(nearest, buckets, slot_of_tile[tile], HexMath.distance(Vector2i.ZERO, Vector2i(dq, dr)), min_distance)


static func _note(
	nearest: PackedInt32Array, buckets: Array[Array], i: int, distance: int, min_distance: int
) -> void:
	if distance >= nearest[i]:
		return
	nearest[i] = distance
	if distance >= min_distance:
		(buckets[distance] as Array).append(i)
