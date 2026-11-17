class_name BattleMath
extends RefCounted
## Whole-number geometry for battles. No floats, so a battle runs the same on every device
## (ADR 0010).


## Largest whole number whose square is not above `value`.
static func isqrt(value: int) -> int:
	if value <= 0:
		return 0
	var x: int = value
	var y: int = (x + 1) >> 1
	while y < x:
		x = y
		@warning_ignore("integer_division")
		y = (x + value / x) >> 1
	return x


static func distance_squared(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = a - b
	return d.x * d.x + d.y * d.y


static func distance(a: Vector2i, b: Vector2i) -> int:
	return isqrt(distance_squared(a, b))


## The point `step` centimetres from `from` towards `to`, or `to` itself if it is closer.
static func move_towards(from: Vector2i, to: Vector2i, step: int) -> Vector2i:
	var gap: int = distance(from, to)
	if gap <= step or gap == 0:
		return to
	var d: Vector2i = to - from
	@warning_ignore("integer_division")
	return from + Vector2i(d.x * step / gap, d.y * step / gap)


## True if the straight line from `a` to `b` touches the circle.
static func segment_touches_circle(a: Vector2i, b: Vector2i, center: Vector2i, radius: int) -> bool:
	var ab: Vector2i = b - a
	var ac: Vector2i = center - a
	var length_squared: int = ab.x * ab.x + ab.y * ab.y
	if length_squared == 0:
		return distance_squared(a, center) <= radius * radius
	var along: int = ac.x * ab.x + ac.y * ab.y
	if along <= 0:
		return distance_squared(a, center) <= radius * radius
	if along >= length_squared:
		return distance_squared(b, center) <= radius * radius
	# Distance from the centre to the line, compared without dividing.
	var cross: int = ac.x * ab.y - ac.y * ab.x
	return cross * cross <= radius * radius * length_squared
