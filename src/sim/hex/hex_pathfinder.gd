class_name HexPathfinder
extends RefCounted
## Path search on the axial hex grid: A* for a single route and a bounded Dijkstra for
## "where can this army go with its movement points".
##
## Movement rules (terrain, roads, borders, map bounds) are not known here. Callers pass
## `step_cost: Callable(from: Vector2i, to: Vector2i) -> int`, so armies, bots and later road
## planning share one search. It must return IMPASSABLE for hexes outside the map, otherwise
## the search for an unreachable goal only stops at MAX_EXPANSIONS.
##
## Ties are broken by discovery order, so equal inputs always give the same result.
## Bots and replays depend on that (ADR 0002).

const IMPASSABLE: int = -1
## Safety stop for a cost function that forgets the map bounds. Far above any planned map size.
const MAX_EXPANSIONS: int = 1_000_000


## Cheapest route from start to goal, both included. Empty if the goal cannot be reached.
## `min_step_cost` must not exceed the cheapest step `step_cost` can return, or the
## heuristic overestimates and the route may not be the cheapest.
static func find_path(
	start: Vector2i, goal: Vector2i, step_cost: Callable, min_step_cost: int = 1
) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if start == goal:
		path.append(start)
		return path

	var open: _MinQueue = _MinQueue.new()
	var came_from: Dictionary[Vector2i, Vector2i] = {}
	var cost_so_far: Dictionary[Vector2i, int] = {start: 0}
	var closed: Dictionary[Vector2i, bool] = {}
	open.push(start, HexMath.distance(start, goal) * min_step_cost)

	while not open.is_empty() and closed.size() < MAX_EXPANSIONS:
		var current: Vector2i = open.pop()
		if current == goal:
			return _reconstruct(came_from, start, goal)
		if closed.has(current):
			continue
		closed[current] = true
		var current_cost: int = cost_so_far[current]
		for next: Vector2i in HexMath.neighbors(current):
			if closed.has(next):
				continue
			var step: int = step_cost.call(current, next)
			if step < 0:
				continue
			var new_cost: int = current_cost + step
			if not cost_so_far.has(next) or new_cost < cost_so_far[next]:
				cost_so_far[next] = new_cost
				came_from[next] = current
				open.push(next, new_cost + HexMath.distance(next, goal) * min_step_cost)

	if closed.size() >= MAX_EXPANSIONS:
		push_error("HexPathfinder: search limit reached; does step_cost respect the map bounds?")
	return path


## Every hex reachable from start with at most `budget` total cost, mapped to its cost.
## Contains start with cost 0. Insertion order is deterministic.
static func reachable(start: Vector2i, budget: int, step_cost: Callable) -> Dictionary[Vector2i, int]:
	var costs: Dictionary[Vector2i, int] = {start: 0}
	var closed: Dictionary[Vector2i, bool] = {}
	var open: _MinQueue = _MinQueue.new()
	open.push(start, 0)

	while not open.is_empty():
		var current: Vector2i = open.pop()
		if closed.has(current):
			continue
		closed[current] = true
		var current_cost: int = costs[current]
		for next: Vector2i in HexMath.neighbors(current):
			if closed.has(next):
				continue
			var step: int = step_cost.call(current, next)
			if step < 0:
				continue
			var new_cost: int = current_cost + step
			if new_cost > budget:
				continue
			if not costs.has(next) or new_cost < costs[next]:
				costs[next] = new_cost
				open.push(next, new_cost)
	return costs


static func _reconstruct(
	came_from: Dictionary[Vector2i, Vector2i], start: Vector2i, goal: Vector2i
) -> Array[Vector2i]:
	var path: Array[Vector2i] = [goal]
	var hex: Vector2i = goal
	while hex != start:
		hex = came_from[hex]
		path.append(hex)
	path.reverse()
	return path


## Binary min-heap of hexes. Equal priorities pop in push order, which keeps searches
## deterministic without depending on hash order.
class _MinQueue:
	extends RefCounted

	var _hexes: Array[Vector2i] = []
	var _priorities: Array[int] = []
	var _order: Array[int] = []
	var _next_order: int = 0

	func is_empty() -> bool:
		return _hexes.is_empty()

	func push(hex: Vector2i, priority: int) -> void:
		_hexes.append(hex)
		_priorities.append(priority)
		_order.append(_next_order)
		_next_order += 1
		_sift_up(_hexes.size() - 1)

	func pop() -> Vector2i:
		var top: Vector2i = _hexes[0]
		_swap(0, _hexes.size() - 1)
		_hexes.pop_back()
		_priorities.pop_back()
		_order.pop_back()
		if not _hexes.is_empty():
			_sift_down(0)
		return top

	func _less(a: int, b: int) -> bool:
		if _priorities[a] != _priorities[b]:
			return _priorities[a] < _priorities[b]
		return _order[a] < _order[b]

	func _swap(a: int, b: int) -> void:
		var hex: Vector2i = _hexes[a]
		_hexes[a] = _hexes[b]
		_hexes[b] = hex
		var priority: int = _priorities[a]
		_priorities[a] = _priorities[b]
		_priorities[b] = priority
		var order: int = _order[a]
		_order[a] = _order[b]
		_order[b] = order

	func _sift_up(index: int) -> void:
		var i: int = index
		while i > 0:
			var parent: int = (i - 1) >> 1
			if not _less(i, parent):
				return
			_swap(i, parent)
			i = parent

	func _sift_down(index: int) -> void:
		var i: int = index
		var count: int = _hexes.size()
		while true:
			var smallest: int = i
			var left: int = 2 * i + 1
			var right: int = left + 1
			if left < count and _less(left, smallest):
				smallest = left
			if right < count and _less(right, smallest):
				smallest = right
			if smallest == i:
				return
			_swap(i, smallest)
			i = smallest
