extends GutTest
## Whole-number geometry and what the ground does to a fight.


func test_isqrt_is_the_floor_of_the_root() -> void:
	for value: int in [0, 1, 2, 3, 4, 15, 16, 17, 99, 100, 36_000_000, 36_000_001, 1_000_000_007]:
		var root: int = BattleMath.isqrt(value)
		assert_true(root * root <= value and (root + 1) * (root + 1) > value, "isqrt(%d) = %d" % [value, root])
	assert_eq(BattleMath.isqrt(-5), 0)


func test_move_towards_goes_the_step_and_never_past_the_target() -> void:
	assert_eq(BattleMath.move_towards(Vector2i.ZERO, Vector2i(1000, 0), 30), Vector2i(30, 0))
	assert_eq(BattleMath.move_towards(Vector2i.ZERO, Vector2i(20, 0), 30), Vector2i(20, 0))
	assert_eq(BattleMath.move_towards(Vector2i(5, 5), Vector2i(5, 5), 30), Vector2i(5, 5))
	var diagonal: Vector2i = BattleMath.move_towards(Vector2i.ZERO, Vector2i(3000, 4000), 50)
	assert_eq(diagonal, Vector2i(30, 40))


func test_segment_and_circle() -> void:
	var center: Vector2i = Vector2i(500, 0)
	assert_true(BattleMath.segment_touches_circle(Vector2i.ZERO, Vector2i(1000, 0), center, 100), "straight through")
	assert_true(BattleMath.segment_touches_circle(Vector2i(0, 100), Vector2i(1000, 100), center, 100), "grazes the edge")
	assert_false(BattleMath.segment_touches_circle(Vector2i(0, 101), Vector2i(1000, 101), center, 100), "passes by")
	assert_false(BattleMath.segment_touches_circle(Vector2i.ZERO, Vector2i(300, 0), center, 100), "ends before it")
	assert_false(BattleMath.segment_touches_circle(Vector2i(700, 0), Vector2i(900, 0), center, 100), "starts behind it")


func test_arena_zones() -> void:
	var arena: BattleArena = BattleArena.create(6000, 3400)
	arena.forests.append(Vector3i(1000, 1000, 300))
	arena.hills.append(Vector3i(3000, 1000, 400))
	arena.rivers.append(Rect2i(4000, 0, 200, 3400))
	assert_true(arena.is_in_forest(Vector2i(1200, 1000)))
	assert_false(arena.is_in_forest(Vector2i(1400, 1000)))
	assert_true(arena.is_on_hill(Vector2i(3000, 1300)))
	assert_false(arena.is_on_hill(Vector2i(1000, 1000)))
	assert_true(arena.is_in_river(Vector2i(4100, 2000)))
	assert_false(arena.is_in_river(Vector2i(4300, 2000)))
	assert_eq(arena.clamp_point(Vector2i(-50, 9999)), Vector2i(0, 3400))


func test_forest_hides_what_is_behind_it_but_not_who_is_in_it() -> void:
	var arena: BattleArena = BattleArena.create(6000, 3400)
	arena.forests.append(Vector3i(1000, 1000, 300))
	var west: Vector2i = Vector2i(200, 1000)
	var east: Vector2i = Vector2i(1800, 1000)
	assert_false(arena.has_line_of_sight(west, east), "the forest stands between them")
	assert_true(arena.has_line_of_sight(west, Vector2i(1000, 1000)), "a squad in the forest can be seen")
	assert_true(arena.has_line_of_sight(Vector2i(1000, 1000), east), "and it can look out")
	assert_true(arena.has_line_of_sight(west, Vector2i(200, 3000)), "nothing in the way")
