class_name HexLayout
extends RefCounted
## Converts axial hex coordinates to positions on the ground plane (XZ, y = 0) and back.
## Pointy-top hexes (ADR 0005); r grows towards +Z, i.e. towards the bottom of the screen.
##
## Floating-point layout math belongs to the view. The simulation only knows axial
## coordinates and never sees world positions.

const SQRT3: float = 1.7320508075688772

## Distance from a hex centre to one of its corners, in world units.
var size: float = 1.0


func _init(hex_size: float = 1.0) -> void:
	size = hex_size


func to_world(hex: Vector2i) -> Vector3:
	return Vector3(size * SQRT3 * (hex.x + hex.y * 0.5), 0.0, size * 1.5 * hex.y)


func from_world(point: Vector3) -> Vector2i:
	var q: float = (SQRT3 / 3.0 * point.x - point.z / 3.0) / size
	var r: float = (2.0 / 3.0 * point.z) / size
	return cube_round(q, r)


## Width of one hex from flat side to flat side.
func hex_width() -> float:
	return size * SQRT3


## Corner i (0..5) of a hex, starting north-east and going clockwise when seen from above.
func corner_offset(i: int) -> Vector3:
	var angle: float = deg_to_rad(60.0 * i - 90.0 + 30.0)
	return Vector3(size * cos(angle), 0.0, size * sin(angle))


## Rounds fractional axial coordinates to the hex that contains them.
static func cube_round(q: float, r: float) -> Vector2i:
	var s: float = -q - r
	var rq: int = roundi(q)
	var rr: int = roundi(r)
	var rs: int = roundi(s)
	var dq: float = absf(rq - q)
	var dr: float = absf(rr - r)
	var ds: float = absf(rs - s)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(rq, rr)
