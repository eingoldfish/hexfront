class_name HexMath
extends RefCounted
## Grid math for axial hex coordinates (CLAUDE.md rule 8).
##
## A hex is a Vector2i(q, r). A value type instead of a HexCoord class: no allocation per hex,
## hashable by value, so it works directly as a Dictionary key for maps, fog and path costs.
## The third cube coordinate s = -q - r is derived where needed, never stored.

## Neighbour offsets, counter-clockwise starting east. The index is the direction id;
## direction d and (d + 3) % 6 are opposite.
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]
const DIRECTION_COUNT: int = 6


static func neighbor(hex: Vector2i, direction: int) -> Vector2i:
	return hex + DIRECTIONS[direction]


static func opposite_direction(direction: int) -> int:
	return (direction + 3) % DIRECTION_COUNT


## Direction id from `from` to its neighbour `to`, or -1 if they are not adjacent.
static func direction_to(from: Vector2i, to: Vector2i) -> int:
	return DIRECTIONS.find(to - from)


## The six neighbours in direction order, so iteration is deterministic.
static func neighbors(hex: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for offset: Vector2i in DIRECTIONS:
		result.append(hex + offset)
	return result


## Number of steps between two hexes.
static func distance(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = a - b
	# The cube coordinate sum is always even, so the division is exact.
	@warning_ignore("integer_division")
	return (absi(d.x) + absi(d.y) + absi(d.x + d.y)) / 2


## All hexes at exactly `radius` steps, in a fixed order. Radius 0 is the centre itself.
static func ring(center: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if radius < 0:
		return result
	if radius == 0:
		result.append(center)
		return result
	# Start south-west of the centre and walk the six sides; each side has `radius` hexes.
	var hex: Vector2i = center + DIRECTIONS[4] * radius
	for side: int in DIRECTION_COUNT:
		for _step: int in radius:
			result.append(hex)
			hex = neighbor(hex, side)
	return result


## All hexes within `radius` steps (including the centre), in a fixed order.
static func within(center: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dq: int in range(-radius, radius + 1):
		for dr: int in range(maxi(-radius, -dq - radius), mini(radius, -dq + radius) + 1):
			result.append(center + Vector2i(dq, dr))
	return result
