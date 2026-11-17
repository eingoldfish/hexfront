class_name BattleInput
extends Node
## Turns touches and clicks in a battle into taps. The camera is fixed, so there is no
## panning or zooming: every tap is meant for the battle (ADR 0009).

signal tapped(screen_point: Vector2)

## A touch or click that moves less than this (in pixels) counts as a tap.
const TAP_MAX_TRAVEL_PX: float = 32.0

var _press_point: Vector2 = Vector2.ZERO
var _pressed: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		_press_or_release(touch.pressed, touch.position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		# Touch also produces emulated mouse events; those were handled above.
		var mouse: InputEventMouse = event
		if mouse.is_action_pressed(&"select"):
			_press_or_release(true, mouse.position)
		elif mouse.is_action_released(&"select"):
			_press_or_release(false, mouse.position)


func _press_or_release(pressed: bool, point: Vector2) -> void:
	if pressed:
		_pressed = true
		_press_point = point
	elif _pressed:
		_pressed = false
		if point.distance_to(_press_point) <= TAP_MAX_TRAVEL_PX:
			tapped.emit(point)
