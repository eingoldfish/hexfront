class_name BattleCamera
extends Camera3D
## Fixed camera over the whole arena (ADR 0009): it never moves, so every touch in a battle
## is an order. Orthographic and tilted like the world map camera, sized so the arena always
## fits the screen, whatever its shape.

@export var pitch_degrees: float = 55.0
@export var distance: float = 150.0
## Free ground left and right of the arena, in metres.
@export var margin: float = 2.0
## Free ground above and below it, so the battle buttons do not cover the fight.
@export var button_margin: float = 6.0

var _arena_size: Vector2 = Vector2(60.0, 34.0)


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	rotation = Vector3(deg_to_rad(-pitch_degrees), 0.0, 0.0)
	near = 0.05
	far = distance * 3.0
	get_viewport().size_changed.connect(_fit)
	_fit()


## Looks at an arena of this size (metres) whose corner lies at the origin.
func frame_arena(arena_size: Vector2) -> void:
	_arena_size = arena_size
	_fit()


## The point on the ground (y = 0) under a screen position.
func ground_point_at(screen_point: Vector2) -> Vector3:
	var origin: Vector3 = project_ray_origin(screen_point)
	var direction: Vector3 = project_ray_normal(screen_point)
	if is_zero_approx(direction.y):
		return Vector3.ZERO
	return origin + direction * (-origin.y / direction.y)


## The orthographic height that shows an arena of `arena_size` on a screen of this aspect
## (width / height). Depth on the ground looks shorter by sin(pitch) because of the tilt.
static func view_size_for(
	arena_size: Vector2, aspect: float, pitch: float, side_margin: float, depth_margin: float
) -> float:
	var width: float = arena_size.x + 2.0 * side_margin
	var depth: float = (arena_size.y + 2.0 * depth_margin) * sin(pitch)
	return maxf(width / maxf(aspect, 0.01), depth)


func _fit() -> void:
	if not is_inside_tree():
		return
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var pitch: float = deg_to_rad(pitch_degrees)
	size = view_size_for(_arena_size, screen.x / maxf(screen.y, 1.0), pitch, margin, button_margin)
	var focus: Vector3 = Vector3(_arena_size.x * 0.5, 0.0, _arena_size.y * 0.5)
	position = focus + Vector3(0.0, sin(pitch), cos(pitch)) * distance
