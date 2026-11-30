class_name StartPositions
extends RefCounted
## Picks one start tile per player, spread as far apart as possible (farthest-point sampling).
##
## Good starts are flat or hilly land on a landmass big enough to expand on, with enough
## passable neighbours, out of the cold zones. If a (tiny test) map has too few of those, the
## rules relax step by step, so this never fails; real map sizes always have enough good
## tiles (tested).


## `landmass_size` is landmass_sizes(map) when the caller has it already, else empty. Good
## starts lie at least `min_distance` from the centre (MapGenerator.start_min_distance).
static func pick(
	map: HexMap, count: int, rng: GameRng, settings: MapGenSettings, landmass_size: Dictionary[Vector2i, int] = {},
	min_distance: int = 0
) -> Array[Vector2i]:
	if landmass_size.is_empty():
		landmass_size = landmass_sizes(map)
	# Capitals stand inside the frayed land edge, like every city.
	var settled: int = MapGenerator.settled_radius(map.radius, settings)
	# Every tile of open land lies on a landmass, so `landmass_size` lists exactly those.
	var good: Array = []
	var on_land: Array = []
	for hex: Vector2i in map.all_hexes():
		if not landmass_size.has(hex):
			continue
		on_land.append(hex)
		var zone: TerrainZone = map.get_zone(hex)
		if (
			landmass_size[hex] >= settings.start_min_landmass_tiles
			and HexMath.distance(HexMap.ORIGIN, hex) <= settled
			and HexMath.distance(HexMap.ORIGIN, hex) >= min_distance
			and (zone == null or zone.allows_start)
			and _passable_land_neighbors(map, hex, landmass_size) >= settings.start_min_land_neighbors
		):
			good.append(hex)
	for candidates: Array in [good, on_land]:
		if candidates.size() >= count:
			return _spread(candidates, count, rng)
	return _spread(map.all_hexes(), mini(count, map.tile_count()), rng)


## Greedy farthest-point sampling: each next start maximises its distance to the closest
## start chosen so far. Candidates are shuffled first, so ties fall randomly but reproducibly.
## The distance to the closest start is kept per candidate and only compared with the newest
## start, so big maps (ADR 0025) need one pass per start.
static func _spread(candidates: Array, count: int, rng: GameRng) -> Array[Vector2i]:
	var pool: Array = candidates.duplicate()
	rng.shuffle(pool)
	var chosen: Array[Vector2i] = []
	if count <= 0:
		return chosen
	chosen.append(pool[0])
	var nearest: PackedInt32Array = []
	nearest.resize(pool.size())
	nearest.fill(2147483647)
	while chosen.size() < count:
		var newest: Vector2i = chosen.back()
		var best: int = 0
		var best_distance: int = -1
		for i: int in pool.size():
			nearest[i] = mini(nearest[i], HexMath.distance(pool[i], newest))
			if nearest[i] > best_distance:
				best_distance = nearest[i]
				best = i
		chosen.append(pool[best])
	return chosen


## Size of the connected area of passable land each passable land tile belongs to.
## Worked out on tile indices: maps reach 128,000 tiles (ADR 0025).
static func landmass_sizes(map: HexMap) -> Dictionary[Vector2i, int]:
	var count: int = map.tile_count()
	var open: PackedByteArray = []
	open.resize(count)
	for i: int in count:
		open[i] = 1 if is_open_land(map, map.hex_at(i)) else 0
	var mass_of: PackedInt32Array = []
	mass_of.resize(count)
	mass_of.fill(-1)
	var mass_sizes: PackedInt32Array = []
	var queue: PackedInt32Array = []
	for start: int in count:
		if open[start] == 0 or mass_of[start] >= 0:
			continue
		var mass: int = mass_sizes.size()
		queue.resize(0)
		queue.append(start)
		mass_of[start] = mass
		var head: int = 0
		while head < queue.size():
			var hex: Vector2i = map.hex_at(queue[head])
			head += 1
			for k: int in HexMath.DIRECTION_COUNT:
				var n: int = map.index_of(HexMath.neighbor(hex, k))
				if n >= 0 and open[n] == 1 and mass_of[n] < 0:
					mass_of[n] = mass
					queue.append(n)
		mass_sizes.append(queue.size())
	var sizes: Dictionary[Vector2i, int] = {}
	for i: int in count:
		if mass_of[i] >= 0:
			sizes[map.hex_at(i)] = mass_sizes[mass_of[i]]
	return sizes


## Land an ordinary army can stand on: not water, no (high) mountains.
static func is_open_land(map: HexMap, hex: Vector2i) -> bool:
	var relief: TerrainRelief = map.get_relief(hex)
	return not map.get_climate(hex).is_water and not relief.impassable and not relief.requires_mountain_ability


## Neighbours of `hex` that are open land: those with a landmass.
static func _passable_land_neighbors(map: HexMap, hex: Vector2i, landmass_size: Dictionary[Vector2i, int]) -> int:
	var passable: int = 0
	for k: int in HexMath.DIRECTION_COUNT:
		if landmass_size.has(HexMath.neighbor(hex, k)):
			passable += 1
	return passable
