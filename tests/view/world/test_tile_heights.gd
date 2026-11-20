extends GutTest
## The drawn heights of the tiles: neighbours never share a height, water lies below land,
## and hilly regions lie higher. Looks only; the game never reads them.

const SEED: int = 20261120
const RADIUS: int = 16
const SUB_STEP: float = 0.06
const MAX_LEVEL: int = 2

var _map: HexMap
var _heights: Dictionary[Vector2i, float]


func before_all() -> void:
	_map = GameSession.start(SEED, [PlayerState.create(1, "A", false), PlayerState.create(2, "B", true)] as Array[PlayerState], RADIUS).state.map
	_heights = TileHeights.compute(_map, SUB_STEP, MAX_LEVEL, 12.0, 1.5)


func test_every_tile_has_a_height() -> void:
	assert_eq(_heights.size(), _map.tile_count())


func test_no_two_neighbours_share_a_height() -> void:
	var alike: int = 0
	var smallest: float = 100.0
	for hex: Vector2i in _map.all_hexes():
		for other: Vector2i in HexMath.neighbors(hex):
			if not _map.contains(other):
				continue
			var step: float = absf(_heights[hex] - _heights[other])
			smallest = minf(smallest, step)
			if step < SUB_STEP * 0.5:
				alike += 1
	assert_eq(alike, 0, "every tile stands apart from all its neighbours")
	assert_almost_eq(smallest, SUB_STEP, 0.0001, "by at least the smallest step")


func test_water_lies_below_all_land() -> void:
	var highest_water: float = -100.0
	var lowest_land: float = 100.0
	for hex: Vector2i in _map.all_hexes():
		if _map.get_climate(hex).is_water:
			highest_water = maxf(highest_water, _heights[hex])
		else:
			lowest_land = minf(lowest_land, _heights[hex])
	assert_lt(highest_water, lowest_land - SUB_STEP * 0.5)
	assert_almost_eq(lowest_land, 0.0, 0.0001, "the lowest land lies on the ground level")


func test_open_sea_lies_below_the_water_at_the_coast() -> void:
	var coast_sum: float = 0.0
	var coast_count: int = 0
	var open_sum: float = 0.0
	var open_count: int = 0
	for hex: Vector2i in _map.all_hexes():
		if not _map.get_climate(hex).is_water:
			continue
		var at_coast: bool = false
		for other: Vector2i in HexMath.neighbors(hex):
			at_coast = at_coast or (_map.contains(other) and not _map.get_climate(other).is_water)
		if at_coast:
			coast_sum += _heights[hex]
			coast_count += 1
		elif HexMath.distance(hex, HexMap.ORIGIN) == _map.radius:
			open_sum += _heights[hex]
			open_count += 1
	assert_gt(coast_count, 0)
	assert_gt(open_count, 0)
	assert_lt(open_sum / open_count, coast_sum / coast_count - SUB_STEP)


func test_land_has_higher_and_lower_regions_and_mountains_lie_high() -> void:
	var levels: Dictionary[int, int] = {}
	var mountain_sum: float = 0.0
	var mountain_count: int = 0
	var flat_sum: float = 0.0
	var flat_count: int = 0
	for hex: Vector2i in _map.all_hexes():
		if _map.get_climate(hex).is_water:
			continue
		var level: int = floori(_heights[hex] / (SUB_STEP * TileHeights.SUB_STEPS) + 0.001)
		levels[level] = levels.get(level, 0) + 1
		if _map.get_relief(hex).elevation_level >= 2:
			mountain_sum += _heights[hex]
			mountain_count += 1
		elif _map.get_relief(hex).elevation_level == 0:
			flat_sum += _heights[hex]
			flat_count += 1
	assert_gt(levels.size(), 1, "more than one level of land")
	assert_lte(levels.keys().max(), MAX_LEVEL)
	assert_gt(mountain_count, 0)
	assert_gt(mountain_sum / mountain_count, flat_sum / flat_count + SUB_STEP, "mountains lie higher than flat land on average")


func test_regions_are_broad_not_speckled() -> void:
	# Most land tiles lie on the same level as most of their land neighbours.
	var same: int = 0
	var pairs: int = 0
	for hex: Vector2i in _map.all_hexes():
		if _map.get_climate(hex).is_water:
			continue
		for other: Vector2i in HexMath.neighbors(hex):
			if _map.contains(other) and not _map.get_climate(other).is_water:
				pairs += 1
				if absf(_heights[hex] - _heights[other]) < SUB_STEP * TileHeights.SUB_STEPS:
					same += 1
	assert_gt(same * 100 / pairs, 70, "regions, not a checkerboard of levels")


func test_the_same_map_gets_the_same_heights() -> void:
	assert_eq(TileHeights.compute(_map, SUB_STEP, MAX_LEVEL, 12.0, 1.5), _heights)


func test_everything_on_a_tile_stands_on_its_height() -> void:
	var layout: HexLayout = HexLayout.new()
	var hex: Vector2i = Vector2i(2, -1)
	var flat: Vector3 = layout.to_world(hex)
	assert_eq(flat.y, 0.0)
	layout.heights = {hex: 0.3}
	assert_eq(layout.to_world(hex), flat + Vector3(0, 0.3, 0))
	assert_eq(layout.to_world(Vector2i(5, 5)).y, 0.0, "tiles without a height lie on the ground")
	assert_eq(layout.from_world(layout.to_world(hex)), hex)
	assert_eq(layout.height_range(), Vector2(0.0, 0.3))
