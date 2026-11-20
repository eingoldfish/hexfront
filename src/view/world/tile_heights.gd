class_name TileHeights
extends RefCounted
## How high each tile of the world map is drawn, so neighbouring tiles stand apart by a small
## step instead of a gap. Purely a matter of looks: the game knows nothing of these heights.
##
## Every tile gets a level: the sea below land, deep water below shallow, lakes just below
## the lowest tile on their shore, and on land a few
## broad regions a bit higher or lower, higher around hills and mountains. Within a level
## the tiles alternate between three sub-steps in a pattern in which no two neighbours share
## one. A level is three sub-steps high, so tiles of different levels never meet at the same
## height either.

## Sub-steps per level; a hex grid needs three so that no two neighbours are alike.
const SUB_STEPS: int = 3
const LEVEL_DEEP_WATER: int = -2
const LEVEL_SHALLOW_WATER: int = -1
## Tiles this far around a tile count towards how hilly its region is.
const REGION_RADIUS: int = 2


## Height of every tile of `map` in world units. `sub_step` is the height of the smallest
## step between two neighbours on land, `sea_sub_step` the same on the sea, where the steps
## can be subtler. `max_land_level` is the highest region level on land.
static func compute(
	map: HexMap, sub_step: float, sea_sub_step: float, max_land_level: int, region_size: float,
	relief_weight: float
) -> Dictionary[Vector2i, float]:
	var heights: Dictionary[Vector2i, float] = {}
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = _map_number(map)
	noise.frequency = 1.0 / maxf(region_size, 1.0)
	var levels: Dictionary[Vector2i, int] = {}
	for hex: Vector2i in map.all_hexes():
		levels[hex] = level_of(map, hex, noise, max_land_level, relief_weight)
	var sea: Dictionary[Vector2i, bool] = _sea_tiles(map)
	var inland: Array[Vector2i] = []
	for hex: Vector2i in levels:
		if sea.has(hex):
			# The highest sea tile lies one land step below the lowest land; from there the
			# sea goes down in its own, smaller steps.
			heights[hex] = -sub_step - _steps_below_top(levels[hex], hex) * sea_sub_step
		elif map.get_climate(hex).is_water:
			inland.append(hex)
		else:
			heights[hex] = (levels[hex] * SUB_STEPS + sub_step_of(hex)) * sub_step
	_place_lakes(map, inland, heights, sub_step, sea_sub_step)
	return heights


## How many small steps a water tile lies below the highest tile of its water.
static func _steps_below_top(level: int, hex: Vector2i) -> int:
	return (LEVEL_SHALLOW_WATER - level + 1) * SUB_STEPS - 1 - sub_step_of(hex)


## 0, 1 or 2; never the same for two neighbouring tiles.
static func sub_step_of(hex: Vector2i) -> int:
	return posmod(hex.x - hex.y, SUB_STEPS)


static func level_of(map: HexMap, hex: Vector2i, noise: FastNoiseLite, max_land_level: int, relief_weight: float) -> int:
	var climate: TerrainClimate = map.get_climate(hex)
	if climate.is_water:
		return LEVEL_SHALLOW_WATER if _touches_land(map, hex) or not _is_open_water(map, hex) else LEVEL_DEEP_WATER
	# Broad regions from smooth noise, lifted where the land around is hilly.
	var region: float = (noise.get_noise_2d(hex.x + hex.y * 0.5, hex.y * 0.866) + 1.0) * 0.5 * max_land_level
	return clampi(int(region + _hilliness(map, hex) * relief_weight), 0, max_land_level)


## Water that is not connected to the sea at the map's edge is a lake. It has nothing to do
## with sea level: it lies one land step below the lowest tile on its shore, so it is lower
## than everything around it without being a pit. Its own tiles stand apart by the small
## steps of the sea. `heights` holds the land already and gets the lakes.
static func _place_lakes(
	map: HexMap, inland: Array[Vector2i], heights: Dictionary[Vector2i, float], sub_step: float,
	sea_sub_step: float
) -> void:
	var done: Dictionary[Vector2i, bool] = {}
	for start: Vector2i in inland:
		if done.has(start):
			continue
		var lake: Array[Vector2i] = [start]
		done[start] = true
		var lowest_shore: float = INF
		var next: int = 0
		while next < lake.size():
			for other: Vector2i in HexMath.neighbors(lake[next]):
				if not map.contains(other):
					continue
				if not map.get_climate(other).is_water:
					lowest_shore = minf(lowest_shore, heights[other])
				elif not done.has(other):
					done[other] = true
					lake.append(other)
			next += 1
		if lowest_shore == INF:
			lowest_shore = 0.0
		for hex: Vector2i in lake:
			heights[hex] = lowest_shore - sub_step - (SUB_STEPS - 1 - sub_step_of(hex)) * sea_sub_step


## All water tiles that reach the edge of the map over water.
static func _sea_tiles(map: HexMap) -> Dictionary[Vector2i, bool]:
	var sea: Dictionary[Vector2i, bool] = {}
	var open: Array[Vector2i] = []
	for hex: Vector2i in HexMath.ring(HexMap.ORIGIN, map.radius):
		if map.get_climate(hex).is_water:
			sea[hex] = true
			open.append(hex)
	var next: int = 0
	while next < open.size():
		for other: Vector2i in HexMath.neighbors(open[next]):
			if map.contains(other) and map.get_climate(other).is_water and not sea.has(other):
				sea[other] = true
				open.append(other)
		next += 1
	return sea


## Mean elevation level of the land tiles around `hex`.
static func _hilliness(map: HexMap, hex: Vector2i) -> float:
	var sum: int = 0
	var count: int = 0
	for other: Vector2i in HexMath.within(hex, REGION_RADIUS):
		if map.contains(other) and not map.get_climate(other).is_water:
			sum += map.get_relief(other).elevation_level
			count += 1
	return float(sum) / maxi(count, 1)


static func _touches_land(map: HexMap, hex: Vector2i) -> bool:
	for other: Vector2i in HexMath.neighbors(hex):
		if map.contains(other) and not map.get_climate(other).is_water:
			return true
	return false


## Water of the deeper kind: the climate draws the line, not the view.
static func _is_open_water(map: HexMap, hex: Vector2i) -> bool:
	return map.get_climate(hex).id == map.get_climate(Vector2i(map.radius, 0)).id


## A number that differs from map to map, so every map gets its own regions. Not from
## GameRng: the heights are never part of the game.
static func _map_number(map: HexMap) -> int:
	var number: int = map.radius
	var step: int = maxi(map.tile_count() / 97, 1)
	for index: int in range(0, map.tile_count(), step):
		var hex: Vector2i = map.hex_at(index)
		number = (number * 31 + map.get_relief(hex).elevation_level * 7 + (1 if map.has_forest(hex) else 0)) % 1000003
	return number
