class_name RiverTracer
extends RefCounted
## Lays rivers along tile edges (ADR 0005).
##
## A river runs over the corners of the hex grid. Every corner touches three mutually adjacent
## tiles; stepping to a neighbouring corner follows the edge between the two tiles both corners
## share. A river starts at a corner next to hills or mountains and always steps to the lowest
## neighbouring corner until it reaches the sea, a lake or another river. A river that gets
## stuck in a hollow is dropped, so every river visibly ends in water or joins another one.

const WATER_LEVEL: int = -1

var _map: HexMap
var _rng: GameRng
var _level: PackedInt32Array
var _coast_distance: PackedInt32Array
var _settings: MapGenSettings
## Edges that already carry a river, keyed by the sorted pair of tile indices.
var _river_edges: Dictionary[Vector2i, bool] = {}


func _init(
	map: HexMap, rng: GameRng, level: PackedInt32Array, coast_distance: PackedInt32Array, settings: MapGenSettings
) -> void:
	_map = map
	_rng = rng
	_level = level
	_coast_distance = coast_distance
	_settings = settings


func trace_all(land_count: int) -> void:
	@warning_ignore("integer_division")
	var target: int = land_count * _settings.rivers_per_100_land_tiles / 100
	var sources: Array[Vector3i] = _source_corners()
	_rng.shuffle(sources)
	var made: int = 0
	for corner: Vector3i in sources:
		if made >= target:
			return
		var edges: Array[Vector2i] = _trace(corner)
		if edges.size() >= _settings.river_min_edges:
			for edge: Vector2i in edges:
				_map.set_river(_map.hex_at(edge.x), _map.hex_at(edge.y), true)
				_river_edges[edge] = true
			made += 1


## Corners whose three tiles are all land and at least one is hills or higher.
func _source_corners() -> Array[Vector3i]:
	var seen: Dictionary[Vector3i, bool] = {}
	var result: Array[Vector3i] = []
	for i: int in _map.tile_count():
		if _level[i] < 1:
			continue
		var hex: Vector2i = _map.hex_at(i)
		for k: int in HexMath.DIRECTION_COUNT:
			var b: int = _map.index_of(HexMath.neighbor(hex, k))
			var c: int = _map.index_of(HexMath.neighbor(hex, (k + 1) % HexMath.DIRECTION_COUNT))
			if b < 0 or c < 0 or not _is_land(b) or not _is_land(c):
				continue
			var corner: Vector3i = _corner(i, b, c)
			if not seen.has(corner):
				seen[corner] = true
				result.append(corner)
	return result


## Edges of one river from `start`, or empty if it gets stuck before reaching water.
func _trace(start: Vector3i) -> Array[Vector2i]:
	var edges: Array[Vector2i] = []
	var visited: Dictionary[Vector3i, bool] = {}
	var current: Vector3i = start
	for _step: int in _map.tile_count():
		visited[current] = true
		var best: Vector3i = current
		var best_edge: Vector2i = Vector2i(-1, -1)
		var best_height: int = _height(current)
		var tiles: Array[int] = [current.x, current.y, current.z]
		for k: int in 3:
			var a: int = tiles[k]
			var b: int = tiles[(k + 1) % 3]
			var d: int = _other_common_neighbor(a, b, tiles[(k + 2) % 3])
			if d < 0:
				continue
			var edge: Vector2i = Vector2i(mini(a, b), maxi(a, b))
			if not _is_land(d) or _river_edges.has(edge):
				edges.append(edge)
				return edges
			var next: Vector3i = _corner(a, b, d)
			if visited.has(next):
				continue
			var height: int = _height(next)
			if height <= best_height and (best_edge.x < 0 or height < _height(best)):
				best = next
				best_edge = edge
				best_height = height
		if best_edge.x < 0:
			return [] as Array[Vector2i]
		edges.append(best_edge)
		current = best
	return [] as Array[Vector2i]


## The tile adjacent to both a and b other than `exclude`, or -1 if it lies outside the map.
func _other_common_neighbor(a: int, b: int, exclude: int) -> int:
	var hex_b: Vector2i = _map.hex_at(b)
	var hex_exclude: Vector2i = _map.hex_at(exclude)
	for n: Vector2i in HexMath.neighbors(_map.hex_at(a)):
		if n != hex_exclude and HexMath.distance(n, hex_b) == 1:
			return _map.index_of(n)
	return -1


## Lower near the coast and in flat land; mountains weigh more than distance alone.
func _height(corner: Vector3i) -> int:
	var total: int = 0
	for i: int in [corner.x, corner.y, corner.z]:
		total += maxi(_level[i], 0) * _settings.river_relief_weight + _coast_distance[i]
	return total


func _is_land(index: int) -> bool:
	return _level[index] != WATER_LEVEL


static func _corner(a: int, b: int, c: int) -> Vector3i:
	var sorted: Array[int] = [a, b, c]
	sorted.sort()
	return Vector3i(sorted[0], sorted[1], sorted[2])
