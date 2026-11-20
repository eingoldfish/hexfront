class_name RiverFlow
extends RefCounted
## Which way the rivers of a map flow. The map only knows on which edges a river lies; for
## the look of running water the view works out the direction: along the rivers towards
## the nearest water. Looks only.
##
## A river edge runs between two corners of the hex grid. A corner is named by the sum of
## the coordinates of the three tiles that meet there, which no other corner shares.


## The corner at the end of the edge (hex, direction) that lies towards direction + `turn`
## (+1 or -1).
static func corner(hex: Vector2i, direction: int, turn: int) -> Vector2i:
	var beside: int = posmod(direction + turn, HexMath.DIRECTION_COUNT)
	return hex + HexMath.neighbor(hex, direction) + HexMath.neighbor(hex, beside)


## For every river edge, keyed (q, r, direction) by the tile that owns the edge: +1 if the
## river flows towards the corner at direction + 1, -1 if towards the one at direction - 1.
## A river without a way to water flows towards +1.
static func directions(map: HexMap) -> Dictionary[Vector3i, int]:
	var edges: Array[Vector3i] = []
	var at_corner: Dictionary[Vector2i, Array] = {}
	var distance: Dictionary[Vector2i, int] = {}
	var open: Array[Vector2i] = []
	for hex: Vector2i in map.all_hexes():
		for direction: int in HexMap.OWNED_EDGE_DIRECTIONS:
			var other: Vector2i = HexMath.neighbor(hex, direction)
			if not map.contains(other) or not map.has_river(hex, other):
				continue
			var edge: Vector3i = Vector3i(hex.x, hex.y, direction)
			edges.append(edge)
			for turn: int in [1, -1]:
				var end: Vector2i = corner(hex, direction, turn)
				if not at_corner.has(end):
					at_corner[end] = [] as Array[Vector3i]
				at_corner[end].append(edge)
				# A corner that touches water is a mouth: the river ends there.
				var third: Vector2i = HexMath.neighbor(hex, posmod(direction + turn, HexMath.DIRECTION_COUNT))
				if not distance.has(end) and _is_water(map, third):
					distance[end] = 0
					open.append(end)
	# Upstream from the mouths, corner by corner.
	var next: int = 0
	while next < open.size():
		var here: Vector2i = open[next]
		next += 1
		for edge: Vector3i in at_corner[here]:
			for turn: int in [1, -1]:
				var end: Vector2i = corner(Vector2i(edge.x, edge.y), edge.z, turn)
				if not distance.has(end):
					distance[end] = distance[here] + 1
					open.append(end)
	var flows: Dictionary[Vector3i, int] = {}
	for edge: Vector3i in edges:
		var plus: int = distance.get(corner(Vector2i(edge.x, edge.y), edge.z, 1), 1 << 30)
		var minus: int = distance.get(corner(Vector2i(edge.x, edge.y), edge.z, -1), 1 << 30)
		flows[edge] = -1 if minus < plus else 1
	return flows


static func _is_water(map: HexMap, hex: Vector2i) -> bool:
	return map.contains(hex) and map.get_climate(hex).is_water
