class_name StartPositions
extends RefCounted
## Picks one start tile per player, spread as far apart as possible (farthest-point sampling).
##
## Good starts are flat or hilly land on a landmass big enough to expand on, with enough
## passable neighbours, away from the polar cold. If a (tiny test) map has too few of those, the rules relax step by
## step, so this never fails; real map sizes always have enough good tiles (tested).


static func pick(map: HexMap, count: int, rng: GameRng, settings: MapGenSettings) -> Array[Vector2i]:
	var landmass_size: Dictionary[Vector2i, int] = landmass_sizes(map)
	# Capitals stand inside the frayed land edge, like every city.
	var settled: int = MapGenerator.settled_radius(map.radius, settings)
	var tiers: Array[Array] = [
		_filter(map, func(hex: Vector2i) -> bool:
			return (
				landmass_size.get(hex, 0) >= settings.start_min_landmass_tiles
				and _passable_land_neighbors(map, hex) >= settings.start_min_land_neighbors
				and HexMath.distance(HexMap.ORIGIN, hex) <= settled
				and MapGenerator.latitude_percent(hex, map.radius, settings) <= settings.start_max_latitude_percent
			)),
		_filter(map, func(hex: Vector2i) -> bool: return landmass_size.has(hex)),
		map.all_hexes(),
	]
	for candidates: Array in tiers:
		if candidates.size() >= count:
			return _spread(candidates, count, rng)
	return _spread(map.all_hexes(), mini(count, map.tile_count()), rng)


## Greedy farthest-point sampling: each next start maximises its distance to the closest
## start chosen so far. Candidates are shuffled first, so ties fall randomly but reproducibly.
static func _spread(candidates: Array, count: int, rng: GameRng) -> Array[Vector2i]:
	var pool: Array = candidates.duplicate()
	rng.shuffle(pool)
	var chosen: Array[Vector2i] = []
	if count <= 0:
		return chosen
	chosen.append(pool[0])
	while chosen.size() < count:
		var best: Vector2i = pool[0]
		var best_distance: int = -1
		for hex: Vector2i in pool:
			var nearest: int = 2147483647
			for start: Vector2i in chosen:
				nearest = mini(nearest, HexMath.distance(hex, start))
			if nearest > best_distance:
				best_distance = nearest
				best = hex
		chosen.append(best)
	return chosen


## Size of the connected area of passable land each passable land tile belongs to.
static func landmass_sizes(map: HexMap) -> Dictionary[Vector2i, int]:
	var sizes: Dictionary[Vector2i, int] = {}
	for start: Vector2i in map.all_hexes():
		if sizes.has(start) or not is_open_land(map, start):
			continue
		var members: Array[Vector2i] = [start]
		var seen: Dictionary[Vector2i, bool] = {start: true}
		var head: int = 0
		while head < members.size():
			for n: Vector2i in HexMath.neighbors(members[head]):
				if not seen.has(n) and map.contains(n) and is_open_land(map, n):
					seen[n] = true
					members.append(n)
			head += 1
		for hex: Vector2i in members:
			sizes[hex] = members.size()
	return sizes


## Land an ordinary army can stand on: not water, no (high) mountains.
static func is_open_land(map: HexMap, hex: Vector2i) -> bool:
	var relief: TerrainRelief = map.get_relief(hex)
	return not map.get_climate(hex).is_water and not relief.impassable and not relief.requires_mountain_ability


static func _passable_land_neighbors(map: HexMap, hex: Vector2i) -> int:
	return HexMath.neighbors(hex).filter(
		func(n: Vector2i) -> bool: return map.contains(n) and is_open_land(map, n)
	).size()


static func _filter(map: HexMap, accept: Callable) -> Array:
	return map.all_hexes().filter(
		func(hex: Vector2i) -> bool: return is_open_land(map, hex) and accept.call(hex)
	)
