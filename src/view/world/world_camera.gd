class_name WorldCamera
extends Camera3D
## Map camera, oblique from above like Polytopia (ADR 0006): orthographic, fixed pitch, never
## rotates. It pans over the ground, zooms around the point under the finger and keeps its
## focus over the map.

@export var pitch_degrees: float = 50.0
## How far back along the view direction the camera sits; only needs to clear the terrain.
@export var distance: float = 120.0
## Smallest orthographic height (most zoomed in), in world units. About four hex rows.
@export var min_view_size: float = 6.0
## Largest orthographic height relative to the map's world radius (most zoomed out).
@export var max_view_size_factor: float = 1.6

## Ground point the camera looks at.
var focus: Vector3 = Vector3.ZERO
var _bounds_radius: float = 10.0
var _max_view_size: float = 30.0


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	rotation = Vector3(deg_to_rad(-pitch_degrees), 0.0, 0.0)
	near = 0.05
	far = distance * 3.0
	_apply()


## Fits the camera to a map of the given world radius and centres it.
func configure(world_radius: float) -> void:
	_bounds_radius = world_radius
	_max_view_size = maxf(min_view_size, world_radius * max_view_size_factor)
	focus = Vector3.ZERO
	size = clampf(world_radius * 0.9, min_view_size, _max_view_size)
	_apply()


## Centres the view on a ground point (kept inside the map).
func focus_on(point: Vector3) -> void:
	focus = Vector3(point.x, 0.0, point.z)
	_apply()


## Sets the zoom directly: the orthographic height in world units, kept within the limits.
func set_view_size(view_size: float) -> void:
	size = clampf(view_size, min_view_size, _max_view_size)
	_apply()


func max_view_size() -> float:
	return _max_view_size


## Moves the view so the ground follows a finger that moved by `delta` screen pixels.
func pan_pixels(delta: Vector2) -> void:
	var units_per_pixel: float = size / _viewport_height()
	# Vertical screen movement covers more ground because the camera looks down at an angle.
	var ground_factor: float = 1.0 / sin(deg_to_rad(pitch_degrees))
	focus -= Vector3(delta.x * units_per_pixel, 0.0, delta.y * units_per_pixel * ground_factor)
	_apply()


## Zooms by `factor` (< 1 zooms in) while keeping the ground point under `screen_point` in place.
func zoom_at(factor: float, screen_point: Vector2) -> void:
	var before: Vector3 = ground_point_at(screen_point)
	size = clampf(size * factor, min_view_size, _max_view_size)
	_apply()
	focus += before - ground_point_at(screen_point)
	_apply()


## The point on the ground plane (y = 0) under a screen position.
func ground_point_at(screen_point: Vector2) -> Vector3:
	var origin: Vector3 = project_ray_origin(screen_point)
	var direction: Vector3 = project_ray_normal(screen_point)
	if is_zero_approx(direction.y):
		return focus
	return origin + direction * (-origin.y / direction.y)


func _apply() -> void:
	var flat: Vector2 = Vector2(focus.x, focus.z).limit_length(_bounds_radius)
	focus = Vector3(flat.x, 0.0, flat.y)
	var pitch: float = deg_to_rad(pitch_degrees)
	position = focus + Vector3(0.0, sin(pitch), cos(pitch)) * distance


func _viewport_height() -> float:
	return maxf(1.0, get_viewport().get_visible_rect().size.y)
