class_name WorldInput
extends CameraGestures
## Input on the world map: the shared camera gestures, with taps and hovering turned into
## hexes. Everything else only sees the signals.

signal hex_tapped(hex: Vector2i)
signal hex_hovered(hex: Vector2i)

var _layout: HexLayout
var _map: HexMap
var _has_hovered: bool = false
var _last_hovered: Vector2i = Vector2i.ZERO


func setup(camera: WorldCamera, layout: HexLayout, map: HexMap) -> void:
	use_camera(camera)
	_layout = layout
	_map = map


## The hex under a screen position. Can lie off the map; check with HexMap.contains().
func hex_at(screen_point: Vector2) -> Vector2i:
	return _layout.from_world(_camera.ground_point_at(screen_point))


func _tapped(screen_point: Vector2) -> void:
	var hex: Vector2i = hex_at(screen_point)
	if _map.contains(hex):
		hex_tapped.emit(hex)


func _hovered(screen_point: Vector2) -> void:
	var hex: Vector2i = hex_at(screen_point)
	if not _map.contains(hex):
		return
	if not _has_hovered or hex != _last_hovered:
		_has_hovered = true
		_last_hovered = hex
		hex_hovered.emit(hex)
