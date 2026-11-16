extends GutTest

var _layout: HexLayout = HexLayout.new(1.0)


func test_world_position_roundtrip() -> void:
	for hex: Vector2i in HexMath.within(Vector2i.ZERO, 8):
		assert_eq(_layout.from_world(_layout.to_world(hex)), hex)


func test_points_inside_a_hex_map_to_that_hex() -> void:
	for hex: Vector2i in HexMath.within(Vector2i(3, -2), 2):
		var center: Vector3 = _layout.to_world(hex)
		for i: int in 6:
			# 80 % of the way to each corner is still inside the hex.
			assert_eq(_layout.from_world(center + _layout.corner_offset(i) * 0.8), hex, "%s corner %d" % [hex, i])


func test_neighbours_are_one_hex_width_apart() -> void:
	var center: Vector3 = _layout.to_world(Vector2i.ZERO)
	for direction: int in HexMath.DIRECTION_COUNT:
		var other: Vector3 = _layout.to_world(HexMath.neighbor(Vector2i.ZERO, direction))
		assert_almost_eq(center.distance_to(other), _layout.hex_width(), 0.0001)


func test_r_grows_towards_positive_z() -> void:
	assert_gt(_layout.to_world(Vector2i(0, 1)).z, 0.0)
	assert_eq(_layout.to_world(Vector2i(1, 0)).z, 0.0)


func test_size_scales_positions() -> void:
	var big: HexLayout = HexLayout.new(2.0)
	assert_almost_eq(big.to_world(Vector2i(3, 1)), _layout.to_world(Vector2i(3, 1)) * 2.0, Vector3.ONE * 0.0001)
