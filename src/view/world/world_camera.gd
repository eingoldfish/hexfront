class_name WorldCamera
extends Camera3D
## Map camera, oblique from above like Polytopia (ADR 0006): orthographic, with a fixed pitch
## and no turn in the game. It pans over the ground, zooms around the point under the finger
## and keeps its focus over the map.
##
## A debug aid can change the pitch and turn the view around the vertical axis
## (set_angles) to try out perspectives; panning and zooming follow whatever is set.

## The focus, the zoom or the angles changed.
signal view_changed

@export var pitch_degrees: float = 40.0
## Turn of the view around the vertical axis. 0 in the game; only the debug aid changes it.
@export var yaw_degrees: float = 0.0
## How far back along the view direction the camera sits; only needs to clear the terrain.
@export var distance: float = 120.0
## Smallest orthographic height (most zoomed in), in world units. About four hex rows.
@export var min_view_size: float = 6.0
## Largest orthographic height relative to the map's world radius (most zoomed out).
@export var max_view_size_factor: float = 1.6

## Nothing closer to the camera than this far in front of the nearest ground in the picture
## is drawn. Enough for the tallest things standing there.
const NEAR_CLEARANCE: float = 14.0

## The flattest pitch set_angles allows.
const MIN_PITCH_DEGREES: float = 15.0

## Ground point the camera looks at.
var focus: Vector3 = Vector3.ZERO
var _bounds_radius: float = 10.0
var _max_view_size: float = 30.0


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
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


## Sets the tilt and the turn of the view; the focus stays where it is. The pitch is kept
## away from the horizon, where the ground would run off to infinity.
func set_angles(new_pitch_degrees: float, new_yaw_degrees: float) -> void:
	pitch_degrees = clampf(new_pitch_degrees, MIN_PITCH_DEGREES, 90.0)
	yaw_degrees = new_yaw_degrees
	_apply()


## Moves the view so the ground follows a finger that moved by `delta` screen pixels.
func pan_pixels(delta: Vector2) -> void:
	var units_per_pixel: float = size / _viewport_height()
	# Vertical screen movement covers more ground because the camera looks down at an angle.
	var ground_factor: float = 1.0 / sin(deg_to_rad(pitch_degrees))
	# On the ground, "right" and "towards the viewer" turn with the view.
	var yaw: float = deg_to_rad(yaw_degrees)
	var right: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	var towards: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	focus -= right * (delta.x * units_per_pixel) + towards * (delta.y * units_per_pixel * ground_factor)
	_apply()


## Zooms by `factor` (< 1 zooms in) while keeping the ground point under `screen_point` in place.
func zoom_at(factor: float, screen_point: Vector2) -> void:
	var before: Vector3 = ground_point_at(screen_point)
	size = clampf(size * factor, min_view_size, _max_view_size)
	_apply()
	focus += before - ground_point_at(screen_point)
	_apply()


## The point under a screen position on the ground plane, or on a plane `height` above it.
func ground_point_at(screen_point: Vector2, height: float = 0.0) -> Vector3:
	var origin: Vector3 = project_ray_origin(screen_point)
	var direction: Vector3 = project_ray_normal(screen_point)
	if is_zero_approx(direction.y):
		return focus
	return origin + direction * ((height - origin.y) / direction.y)


func _apply() -> void:
	var flat: Vector2 = Vector2(focus.x, focus.z).limit_length(_bounds_radius)
	focus = Vector3(flat.x, 0.0, flat.y)
	rotation = Vector3(deg_to_rad(-pitch_degrees), deg_to_rad(yaw_degrees), 0.0)
	# The camera looks along its -Z axis, so it sits behind the focus along +Z.
	position = focus + global_transform.basis.z * distance
	# Close to the terrain rather than at the lens: shadows are spread over the depth seen,
	# and an empty stretch in front of the camera would only blur them.
	near = maxf(0.05, distance - ground_depth_reach() - NEAR_CLEARANCE)
	view_changed.emit()


## How far before and behind the focus, measured along the view, the ground in the picture
## reaches: half the picture's height seen at the camera's tilt.
func ground_depth_reach() -> float:
	return size * 0.5 / tan(deg_to_rad(pitch_degrees))


func _viewport_height() -> float:
	return maxf(1.0, get_viewport().get_visible_rect().size.y)
