extends GutTest

const ORIGIN: Vector2i = Vector2i.ZERO


func test_six_unique_directions_each_one_step_away() -> void:
	assert_eq(HexMath.DIRECTIONS.size(), 6)
	var seen: Dictionary[Vector2i, bool] = {}
	for offset: Vector2i in HexMath.DIRECTIONS:
		assert_eq(HexMath.distance(ORIGIN, offset), 1, "offset %s" % offset)
		seen[offset] = true
	assert_eq(seen.size(), 6)


func test_opposite_directions_cancel_out() -> void:
	for direction: int in HexMath.DIRECTION_COUNT:
		var there: Vector2i = HexMath.neighbor(ORIGIN, direction)
		var back: Vector2i = HexMath.neighbor(there, HexMath.opposite_direction(direction))
		assert_eq(back, ORIGIN, "direction %d" % direction)


func test_direction_to_neighbours_and_non_neighbours() -> void:
	var center: Vector2i = Vector2i(2, -1)
	for direction: int in HexMath.DIRECTION_COUNT:
		assert_eq(HexMath.direction_to(center, HexMath.neighbor(center, direction)), direction)
	assert_eq(HexMath.direction_to(center, center), -1)
	assert_eq(HexMath.direction_to(center, center + Vector2i(2, 0)), -1)


func test_neighbors_are_adjacent_and_in_direction_order() -> void:
	var center: Vector2i = Vector2i(3, -2)
	var result: Array[Vector2i] = HexMath.neighbors(center)
	assert_eq(result.size(), 6)
	for direction: int in HexMath.DIRECTION_COUNT:
		assert_eq(result[direction], HexMath.neighbor(center, direction))
		assert_eq(HexMath.distance(center, result[direction]), 1)


func test_distance_known_values() -> void:
	assert_eq(HexMath.distance(ORIGIN, ORIGIN), 0)
	assert_eq(HexMath.distance(ORIGIN, Vector2i(3, -1)), 3)
	assert_eq(HexMath.distance(ORIGIN, Vector2i(-2, 3)), 3)
	assert_eq(HexMath.distance(Vector2i(1, 2), Vector2i(4, -3)), 5)
	assert_eq(HexMath.distance(ORIGIN, Vector2i(5, 0)), 5)
	assert_eq(HexMath.distance(ORIGIN, Vector2i(2, 2)), 4)


func test_distance_is_symmetric_and_satisfies_triangle_inequality() -> void:
	var hexes: Array[Vector2i] = HexMath.within(Vector2i(1, -1), 3)
	for a: Vector2i in hexes:
		for b: Vector2i in hexes:
			assert_eq(HexMath.distance(a, b), HexMath.distance(b, a))
			assert_true(HexMath.distance(a, b) <= HexMath.distance(a, ORIGIN) + HexMath.distance(ORIGIN, b))


func test_ring_zero_is_center_and_negative_is_empty() -> void:
	assert_eq(HexMath.ring(Vector2i(2, 5), 0), [Vector2i(2, 5)] as Array[Vector2i])
	assert_eq(HexMath.ring(ORIGIN, -1).size(), 0)


func test_ring_has_six_times_radius_unique_hexes_at_radius() -> void:
	var center: Vector2i = Vector2i(-4, 7)
	for radius: int in range(1, 6):
		var result: Array[Vector2i] = HexMath.ring(center, radius)
		assert_eq(result.size(), 6 * radius, "radius %d" % radius)
		var seen: Dictionary[Vector2i, bool] = {}
		for hex: Vector2i in result:
			assert_eq(HexMath.distance(center, hex), radius)
			seen[hex] = true
		assert_eq(seen.size(), result.size(), "duplicates at radius %d" % radius)


func test_ring_walks_continuously() -> void:
	var result: Array[Vector2i] = HexMath.ring(ORIGIN, 3)
	for i: int in result.size():
		var next: Vector2i = result[(i + 1) % result.size()]
		assert_eq(HexMath.distance(result[i], next), 1, "gap after index %d" % i)


func test_within_contains_exactly_the_hexes_up_to_radius() -> void:
	var center: Vector2i = Vector2i(2, -3)
	for radius: int in range(0, 6):
		var result: Array[Vector2i] = HexMath.within(center, radius)
		assert_eq(result.size(), 3 * radius * (radius + 1) + 1, "radius %d" % radius)
		var seen: Dictionary[Vector2i, bool] = {}
		for hex: Vector2i in result:
			assert_true(HexMath.distance(center, hex) <= radius)
			seen[hex] = true
		assert_eq(seen.size(), result.size())


func test_within_matches_union_of_rings() -> void:
	var from_rings: Dictionary[Vector2i, bool] = {}
	for radius: int in range(0, 4):
		for hex: Vector2i in HexMath.ring(ORIGIN, radius):
			from_rings[hex] = true
	for hex: Vector2i in HexMath.within(ORIGIN, 3):
		assert_true(from_rings.has(hex), "missing %s" % hex)
	assert_eq(from_rings.size(), HexMath.within(ORIGIN, 3).size())
