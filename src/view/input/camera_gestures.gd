class_name CameraGestures
extends Node
## Turns touch, mouse and trackpad input into camera moves and taps, the same way on the
## world map and in a battle (ADR 0013): one finger drags the view, two fingers zoom, a
## short touch that hardly moves is a tap.
##
## Touch gestures (drag, pinch, tap) cannot be InputMap actions, so this is the one place
## that reads raw touch events. Mouse and keyboard go through the abstract actions (select,
## camera_pan, camera_zoom_in/out; CLAUDE.md rule 7). What a tap means is up to the
## subclass: it overrides _tapped() and, if it cares, _hovered().

## A touch or click that moves less than this (in pixels) counts as a tap, not a drag.
const TAP_MAX_TRAVEL_PX: float = 24.0
const WHEEL_ZOOM_FACTOR: float = 0.85
const TRACKPAD_PAN_SPEED: float = 8.0

var _camera: WorldCamera
var _touches: Dictionary[int, Vector2] = {}
var _touch_travel: float = 0.0
var _mouse_travel: float = 0.0


func use_camera(camera: WorldCamera) -> void:
	_camera = camera


## A tap at a screen position. For subclasses.
func _tapped(_screen_point: Vector2) -> void:
	pass


## The mouse rests over a screen position without a button held. For subclasses.
func _hovered(_screen_point: Vector2) -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if _camera == null:
		return
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_touch_drag(event)
	elif event is InputEventMagnifyGesture:
		var magnify: InputEventMagnifyGesture = event
		_camera.zoom_at(1.0 / magnify.factor, magnify.position)
	elif event is InputEventPanGesture:
		var pan: InputEventPanGesture = event
		_camera.pan_pixels(-pan.delta * TRACKPAD_PAN_SPEED)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		# Touch also produces emulated mouse events; those are already handled above.
		_on_mouse(event)


func _on_touch(touch: InputEventScreenTouch) -> void:
	if touch.pressed:
		if _touches.is_empty():
			_touch_travel = 0.0
		_touches[touch.index] = touch.position
		return
	var was_single: bool = _touches.size() == 1
	_touches.erase(touch.index)
	if was_single and _touch_travel < TAP_MAX_TRAVEL_PX:
		_tapped(touch.position)


func _on_touch_drag(drag: InputEventScreenDrag) -> void:
	if not _touches.has(drag.index):
		return
	_touch_travel += drag.relative.length()
	if _touches.size() == 1:
		_camera.pan_pixels(drag.relative)
	elif _touches.size() == 2:
		var other: Vector2 = _other_touch(drag.index)
		var before: float = _touches[drag.index].distance_to(other)
		var after: float = drag.position.distance_to(other)
		if before > 0.0 and after > 0.0:
			_camera.zoom_at(before / after, (drag.position + other) * 0.5)
		_camera.pan_pixels(drag.relative * 0.5)
	_touches[drag.index] = drag.position


func _other_touch(index: int) -> Vector2:
	for key: int in _touches:
		if key != index:
			return _touches[key]
	return _touches[index]


func _on_mouse(event: InputEventMouse) -> void:
	if event.is_action_pressed(&"camera_zoom_in"):
		_camera.zoom_at(WHEEL_ZOOM_FACTOR, event.position)
	elif event.is_action_pressed(&"camera_zoom_out"):
		_camera.zoom_at(1.0 / WHEEL_ZOOM_FACTOR, event.position)
	elif event.is_action_pressed(&"select"):
		_mouse_travel = 0.0
	elif event.is_action_released(&"select") and _mouse_travel < TAP_MAX_TRAVEL_PX:
		_tapped(event.position)
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if Input.is_action_pressed(&"select") or Input.is_action_pressed(&"camera_pan"):
			_mouse_travel += motion.relative.length()
			_camera.pan_pixels(motion.relative)
		else:
			_hovered(motion.position)
