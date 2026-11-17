class_name BattleArena
extends RefCounted
## The ground a battle is fought on: a rectangle with forests, hills and river stretches
## (ADR 0009). What grows where follows from the world map tile; this class only answers
## what a place does to the fight (ADR 0010).
##
## Forests and hills are circles (x, y, radius), rivers are rectangles, all in centimetres.

var width: int = 0
var height: int = 0
var forests: Array[Vector3i] = []
var hills: Array[Vector3i] = []
var rivers: Array[Rect2i] = []


static func create(arena_width: int, arena_height: int) -> BattleArena:
	var arena: BattleArena = BattleArena.new()
	arena.width = arena_width
	arena.height = arena_height
	return arena


## The closest point inside the arena.
func clamp_point(point: Vector2i) -> Vector2i:
	return Vector2i(clampi(point.x, 0, width), clampi(point.y, 0, height))


func is_in_forest(point: Vector2i) -> bool:
	return _in_any_circle(forests, point)


func is_on_hill(point: Vector2i) -> bool:
	return _in_any_circle(hills, point)


func is_in_river(point: Vector2i) -> bool:
	for river: Rect2i in rivers:
		if river.has_point(point):
			return true
	return false


## True if nothing stands between the two points. A forest hides what lies behind it, but
## not a squad standing in it, and it does not blind a squad looking out of it.
func has_line_of_sight(from: Vector2i, to: Vector2i) -> bool:
	for forest: Vector3i in forests:
		var center: Vector2i = Vector2i(forest.x, forest.y)
		var radius_squared: int = forest.z * forest.z
		var inside: bool = (
			BattleMath.distance_squared(from, center) <= radius_squared
			or BattleMath.distance_squared(to, center) <= radius_squared
		)
		if not inside and BattleMath.segment_touches_circle(from, to, center, forest.z):
			return false
	return true


static func _in_any_circle(circles: Array[Vector3i], point: Vector2i) -> bool:
	for circle: Vector3i in circles:
		if BattleMath.distance_squared(point, Vector2i(circle.x, circle.y)) <= circle.z * circle.z:
			return true
	return false
