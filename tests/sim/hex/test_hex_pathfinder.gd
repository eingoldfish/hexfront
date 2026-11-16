extends GutTest
## Pathfinding on a hexagonal test map of radius MAP_RADIUS around the origin.

const ORIGIN: Vector2i = Vector2i.ZERO
const MAP_RADIUS: int = 6

var _blocked: Dictionary[Vector2i, bool] = {}
var _entry_cost: Dictionary[Vector2i, int] = {}


func before_each() -> void:
	_blocked.clear()
	_entry_cost.clear()


## Cost to enter `to`: 1 by default, overridable per hex; blocked or off-map is impassable.
func _step_cost(_from: Vector2i, to: Vector2i) -> int:
	if HexMath.distance(ORIGIN, to) > MAP_RADIUS or _blocked.has(to):
		return HexPathfinder.IMPASSABLE
	return _entry_cost.get(to, 1)


func _path(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	return HexPathfinder.find_path(start, goal, _step_cost)


func _assert_connected(path: Array[Vector2i]) -> void:
	for i: int in range(1, path.size()):
		assert_eq(HexMath.distance(path[i - 1], path[i]), 1, "gap before index %d" % i)


func test_path_to_self_is_just_the_start() -> void:
	assert_eq(_path(Vector2i(1, 1), Vector2i(1, 1)), [Vector2i(1, 1)] as Array[Vector2i])


func test_open_map_path_is_shortest_and_connected() -> void:
	var start: Vector2i = Vector2i(-3, 0)
	var goal: Vector2i = Vector2i(3, -2)
	var path: Array[Vector2i] = _path(start, goal)
	assert_eq(path.size(), HexMath.distance(start, goal) + 1)
	assert_eq(path.front(), start)
	assert_eq(path.back(), goal)
	_assert_connected(path)


func test_path_goes_around_a_wall_through_its_gap() -> void:
	# Wall along q = 0 with a single gap at the top edge.
	for r: int in range(-MAP_RADIUS + 1, MAP_RADIUS + 1):
		_blocked[Vector2i(0, r)] = true
	var gap: Vector2i = Vector2i(0, -MAP_RADIUS)
	var path: Array[Vector2i] = _path(Vector2i(-2, 1), Vector2i(2, -1))
	assert_true(path.has(gap), "path must use the gap")
	for hex: Vector2i in path:
		assert_false(_blocked.has(hex), "path crosses wall at %s" % hex)
	_assert_connected(path)


func test_path_prefers_cheaper_detour_over_expensive_direct_route() -> void:
	# The only two-step route runs through (1, 0); make it expensive.
	_entry_cost[Vector2i(1, 0)] = 10
	var path: Array[Vector2i] = _path(ORIGIN, Vector2i(2, 0))
	assert_false(path.has(Vector2i(1, 0)))
	assert_eq(path.size(), 4)
	_assert_connected(path)


func test_takes_expensive_hex_when_detour_costs_more() -> void:
	_entry_cost[Vector2i(1, 0)] = 2
	var path: Array[Vector2i] = _path(ORIGIN, Vector2i(2, 0))
	# Direct: 2 + 1 = 3, detour: 1 + 1 + 1 = 3. Equal cost, either is fine, but cost must be 3.
	var cost: int = 0
	for i: int in range(1, path.size()):
		cost += _step_cost(path[i - 1], path[i])
	assert_eq(cost, 3)


func test_enclosed_goal_is_unreachable() -> void:
	var goal: Vector2i = Vector2i(3, -1)
	for hex: Vector2i in HexMath.ring(goal, 1):
		_blocked[hex] = true
	assert_eq(_path(ORIGIN, goal).size(), 0)


func test_goal_outside_map_is_unreachable() -> void:
	assert_eq(_path(ORIGIN, Vector2i(MAP_RADIUS + 1, 0)).size(), 0)


func test_blocked_goal_is_unreachable() -> void:
	_blocked[Vector2i(2, 2)] = true
	assert_eq(_path(ORIGIN, Vector2i(2, 2)).size(), 0)


func test_same_input_gives_same_path() -> void:
	# Many equally short routes exist here, so this checks deterministic tie-breaking.
	var first: Array[Vector2i] = _path(Vector2i(-4, 2), Vector2i(4, -2))
	for _i: int in 5:
		assert_eq(_path(Vector2i(-4, 2), Vector2i(4, -2)), first)


func test_path_cost_matches_dijkstra_on_uneven_terrain() -> void:
	# Fixed pseudo-random costs 1..4 and some blocked hexes (no RNG needed, fully reproducible).
	for hex: Vector2i in HexMath.within(ORIGIN, MAP_RADIUS):
		var h: int = absi(hex.x * 7919 + hex.y * 104729) % 11
		if h == 0 and hex != ORIGIN:
			_blocked[hex] = true
		else:
			_entry_cost[hex] = 1 + h % 4
	var best: Dictionary[Vector2i, int] = HexPathfinder.reachable(ORIGIN, 1000, _step_cost)
	for goal: Vector2i in HexMath.within(ORIGIN, MAP_RADIUS):
		var path: Array[Vector2i] = _path(ORIGIN, goal)
		if not best.has(goal):
			assert_eq(path.size(), 0, "found path to unreachable %s" % goal)
			continue
		var cost: int = 0
		for i: int in range(1, path.size()):
			cost += _step_cost(path[i - 1], path[i])
		assert_eq(cost, best[goal], "A* not optimal to %s" % goal)


func test_reachable_with_zero_budget_is_only_start() -> void:
	var result: Dictionary[Vector2i, int] = HexPathfinder.reachable(ORIGIN, 0, _step_cost)
	assert_eq(result.size(), 1)
	assert_eq(result[ORIGIN], 0)


func test_reachable_on_open_map_matches_distance() -> void:
	var result: Dictionary[Vector2i, int] = HexPathfinder.reachable(ORIGIN, 2, _step_cost)
	assert_eq(result.size(), HexMath.within(ORIGIN, 2).size())
	for hex: Vector2i in result:
		assert_eq(result[hex], HexMath.distance(ORIGIN, hex), "cost of %s" % hex)


func test_reachable_respects_costs_and_blocked_hexes() -> void:
	_blocked[Vector2i(1, 0)] = true
	_entry_cost[Vector2i(0, 1)] = 3
	var result: Dictionary[Vector2i, int] = HexPathfinder.reachable(ORIGIN, 2, _step_cost)
	assert_false(result.has(Vector2i(1, 0)), "blocked hex reached")
	assert_false(result.has(Vector2i(0, 1)), "hex costing 3 reached with budget 2")
	assert_eq(result[Vector2i(1, -1)], 1)
	# (2, -1) lies behind the blocked hex but is reachable around it in two steps.
	assert_eq(result[Vector2i(2, -1)], 2)


func test_reachable_stops_at_map_edge() -> void:
	var edge: Vector2i = Vector2i(MAP_RADIUS, 0)
	var result: Dictionary[Vector2i, int] = HexPathfinder.reachable(edge, 3, _step_cost)
	for hex: Vector2i in result:
		assert_true(HexMath.distance(ORIGIN, hex) <= MAP_RADIUS, "left the map at %s" % hex)
